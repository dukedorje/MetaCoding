import Runner

namespace Lab.Diagnostic
open Transform Reflect Lean
abbrev Code := Reflect.Term

-- This is the boundary of the experiment. The proposer cannot edit the
-- checker, meaning, observation, training workload or price function.
def training : List (List Op) :=
  [[], [.add 7,.sub 5,.sub 9,.add 1], [.sub 3,.add 8],
   (List.replicate 8 [Op.sub 1,.add 1]).flatten]

private def engines := [("original",guestText),
  ("probe",include_str "condense-probe.hom"), ("fused",include_str "condense-fused.hom")]

private def limit := 5000000

-- Only actual code subterms count. Quoted literals inside the synthesizer
-- are data. The guest implements an independent traversal over reified data.
private def sites : Code → Nat
  | .var _ | .lit _ => 0
  | t@(.lam b) => if Data.same (reify t) (reify interp) then 1 else sites b
  | .succ a => sites a
  | t@(.app a b) => if Data.same (reify t) (reify interp) then 1 else sites a + sites b
  | .prim a b | .cons a b => sites a + sites b
  | .dcase a b c d e => sites a + sites b + sites c + sites d + sites e

private def produce (synth : Code) (ops : List Op) : Except String (Data × Nat) := do
  let input := reify (program ops)
  let (result,cost) ← call synth (.arr [input]) limit
  let some out := checkReceipt input result | throw "refused invalid synthesis receipt"
  unless certify ops (reify (program out)) == some out do throw "failed independent certificate"
  return (result,cost)

private structure Trial where
  name : String
  engine : Code
  price : Nat

private def train (driver : Code) (entry : String × String) : Except String Trial := do
  let engine ← parseGuestFrom entry.2
  let runs ← training.mapM (produce (.app driver engine))
  return ⟨entry.1,engine,(runs.map Prod.snd).sum⟩

private def priceRow (t : Trial) := Data.arr [.nat t.price,reify t.engine]

private def propose (driver : Code) (base : Trial) (others : List Trial) :
    Except String (Code × Trial × Nat × Nat) := do
  let current := Reflect.Term.app driver base.engine
  let request := Data.arr [reify current, reify interp, .arr ((base :: others).map priceRow)]
  let (.arr [.nat count,.nat cost,tree],price) ← call current request limit
    | throw "invalid self-inspection response"
  unless count == sites base.engine do throw "incorrect interpreter count"
  let winner := if count == 0 then base else others.foldl
    (fun old t => if t.price < old.price then t else old) base
  let some proposed := unreifyWalk tree | throw "invalid successor code"
  unless cost == winner.price && Data.same tree (reify (.app driver winner.engine)) &&
      Data.same tree (reify proposed) do throw "unauthorized successor"
  return (proposed, winner, count, price)

private def costRow (t : Trial) := Json.mkObj [("engine",toJson t.name),
  ("trainingFuel",toJson t.price), ("interpreterSubterms",toJson (sites t.engine))]

private def plans : Except String (Code × List Trial) := do
  let driver ← Surface.readString (include_str "self.hom")
  return (driver, ← engines.mapM (train driver))

-- Saved code is untrusted. Require an exact driver and known engine.
-- This makes no claim about optimality. Check each result independently.
def reuse (quoted : Data) (ops : List Op) : Except String Json := do
  let driver ← Surface.readString (include_str "self.hom")
  for (name,src) in engines do
    let approved := Reflect.Term.app driver (← parseGuestFrom src)
    if Data.same (reify approved) quoted then
      let (r,fuel) ← produce approved ops
      let some out := checkReceipt (reify (program ops)) r | throw "invalid result"
      return Json.mkObj [("engine",toJson name), ("fuel",toJson fuel),
        ("replacement",toJson (spelling out)), ("receipt",codeJson r)]
  throw "unknown synthesizer quote"

def diagnose (emit : Bool) : Except String Json := do
  let (driver,base :: others) ← plans | throw "empty training set"
  let (successor, winner, count, selection) ← propose driver base others
  if emit then return codeJson (reify successor)
  -- Check the actual emitted program on the training set and repeat
  -- diagnosis with the successor as its own subject.
  let rerun ← training.mapM (produce successor)
  let replay := (rerun.map Prod.snd).sum
  unless replay == winner.price do throw "successor replay cost mismatch"
  let (again,_,nextCount,checkCost) ← propose driver winner [base]
  unless Data.same (reify successor) (reify again) do throw "unstable successor"
  let all := base :: others
  let search := (all.map Trial.price).sum
  let saved := base.price - winner.price
  let overhead := search + selection + replay + checkCost
  return Json.mkObj [
    ("observation","exact balance receipt"), ("objective","training fuel"),
    ("training",toJson (training.map spelling)), ("candidates",toJson (all.map costRow)),
    ("beforeSites",toJson count), ("afterSites",toJson nextCount),
    ("winner",toJson winner.name), ("secondPassStable",toJson true),
    ("searchFuel",toJson search), ("proposalFuel",toJson selection),
    ("replayFuel",toJson replay), ("secondPassFuel",toJson checkCost),
    ("totalFuel",toJson overhead), ("savedPerBatch",toJson saved),
    ("paybackBatches",if saved == 0 then Json.null else toJson ((overhead+saved-1)/saved))]

-- Apply a proposed successor only on this invocation. Always recheck its
-- exact output. Nothing replaces an installed optimizer or its validator.
def compare (ops : List Op) : Except String Json := do
  let (driver,base :: others) ← plans | throw "empty training set"
  let (successor,winner,_,_) ← propose driver base others
  let (a,old) ← produce (.app driver base.engine) ops
  let (b,used) ← produce successor ops
  unless Data.same a b do throw "changed report"
  let some out := checkReceipt (reify (program ops)) b | throw "invalid receipt"
  let argument := Data.arr [reify (program ops)]
  let threshold := min old used
  let finished := fun (t : Code) (budget : Nat) => (call t argument budget).isOk
  let original := Reflect.Term.app driver base.engine
  unless finished original old && !finished original (old-1) &&
      finished successor used && !finished successor (used-1) do
    throw "reported fuel did not match completion threshold"
  return Json.mkObj [("source",toJson (spelling ops)), ("replacement",toJson (spelling out)),
    ("budget", toJson threshold), ("originalFinished", toJson (finished original threshold)),
    ("successorFinished", toJson (finished successor threshold)),
    ("engine", toJson winner.name), ("originalFuel",toJson old), ("successorFuel",toJson used),
    ("receipt",codeJson b)]

-- A retrospective fourth design never competes in the frozen selection.
def stress (ops : List Op) : Except String Json := do
  let driver ← Surface.readString (include_str "self.hom")
  let all := engines ++ [("reuse",include_str "condense-reuse.hom")]
  let entries ← all.mapM fun (name,src) => do
    let (_,cost) ← produce (.app driver (← parseGuestFrom src)) ops
    return (name,toJson cost)
  return Json.mkObj entries

end Lab.Diagnostic
