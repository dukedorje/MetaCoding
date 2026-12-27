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

-- The same closed term appears as code and as the literal it receives.
private def wrap (driver engine : Code) : Code :=
  let template := Reflect.Term.app driver engine
  .app template (.lit (reify template))

private def train (driver : Code) (entry : String × String) : Except String Trial := do
  let engine ← parseGuestFrom entry.2
  let runs ← training.mapM (produce (wrap driver engine))
  return ⟨entry.1,engine,(runs.map Prod.snd).sum⟩

-- An offer supplies only a builder, never a complete replacement.
private def offer (t : Trial) : Except String Data := do
  let .app builder _ := t.engine | throw "expected builder applied to inference rule"
  return .arr [.nat t.price,reify builder]

private def validate (driver : Code) (base : Trial) (others : List Trial) (reply : Data) :
    Except String (Code × Trial × Nat) := do
  let .arr [.nat count,.nat cost,tree] := reply | throw "invalid self-inspection response"
  unless count == sites base.engine do throw "incorrect interpreter count"
  let some proposed := unreifyWalk tree | throw "invalid successor code"
  unless Data.same tree (reify proposed) do throw "invalid successor encoding"
  -- Verify the candidate against every paid offer, including earlier ties.
  -- No host fallback if Reflect chooses a slower or unknown implementation.
  let mut matched := none
  for t in base :: others do
    if t.price < cost then throw "cheaper offer ignored"
    if t.price == cost && matched.isNone then
      unless Data.same tree (reify (wrap driver t.engine)) do throw "unauthorized successor"
      matched := some t
  let some winner := matched | throw "unmeasured price"
  return (proposed,winner,count)

private def propose (driver : Code) (base : Trial) (others : List Trial) :
    Except String (Code × Trial × Nat × Nat) := do
  let current := wrap driver base.engine
  let request := Data.arr [reify interp, .arr (.nat base.price :: (← others.mapM offer))]
  let (reply,price) ← call current request limit
  let (proposed,winner,count) ← validate driver base others reply
  return (proposed,winner,count,price)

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
    let approved := wrap driver (← parseGuestFrom src)
    if Data.same (reify approved) quoted then
      let (r,fuel) ← produce approved ops
      let some out := checkReceipt (reify (program ops)) r | throw "invalid result"
      return Json.mkObj [("engine",toJson name), ("fuel",toJson fuel),
        ("replacement",toJson (spelling out)), ("receipt",codeJson r)]
  throw "unknown synthesizer quote"

def diagnose (emit : Bool) : Except String Json := do
  let (driver,base :: others) ← plans | throw "empty training set"
  let (successor, winner, count, selection) ← propose driver base others
  -- Check the actual emitted program before exporting it.
  let rerun ← training.mapM (produce successor)
  let replay := (rerun.map Prod.snd).sum
  unless replay == winner.price do throw "successor replay cost mismatch"
  if emit then return codeJson (reify successor)
  let nextCount := sites winner.engine
  let all := base :: others
  let search := (all.map Trial.price).sum
  let saved := base.price - winner.price
  let overhead := search + selection + replay
  return Json.mkObj [
    ("observation","exact balance receipt"), ("objective","training fuel"),
    ("training",toJson (training.map spelling)), ("candidates",toJson (all.map costRow)),
    ("beforeSites",toJson count), ("afterSites",toJson nextCount),
    ("winner",toJson winner.name), ("paybackBasis","repeated training batches, guest fuel only"),
    ("searchFuel",toJson search), ("proposalFuel",toJson selection),
    ("replayFuel",toJson replay),
    ("totalFuel",toJson overhead), ("savedPerBatch",toJson saved),
    ("paybackBatches",if saved == 0 then Json.null else toJson ((overhead+saved-1)/saved))]

-- Adversarial controls are separate from the cost of producing a successor.
def controls : Except String Json := do
  let (driver,[base,probe,fused]) ← plans | throw "changed experiment"
  let (_,better,count,price) ← propose driver probe [base,fused]
  unless count == 0 && better.name == "fused" do throw "missed site-free improvement"
  let quote := reify (wrap driver fused.engine)
  let verify := fun n p t => validate driver base [probe,fused] (.arr [.nat n,.nat p,t])
  let reject := fun (r : Except String (Code × Trial × Nat)) =>
    match r with | .error msg => msg | .ok _ => "accepted"
  let failures := [
    reject (verify 0 fused.price quote),
    reject (verify 1 (fused.price-1) quote),
    reject (verify 1 base.price (reify (wrap driver base.engine))),
    reject (verify 1 fused.price (reify (wrap driver probe.engine)))]
  unless failures == ["incorrect interpreter count","unmeasured price",
    "cheaper offer ignored","unauthorized successor"] do throw "accepted a corrupt reply"
  let tie := {fused with price := probe.price}
  let (_,kept,_,_) ← propose driver probe [tie]
  unless kept.name == probe.name do throw "ignored earlier tie"
  return Json.mkObj [("fromProbe",toJson better.name), ("sites",toJson count),
    ("inspectionFuel",toJson price), ("failures",toJson failures), ("tie",toJson kept.name)]

-- Apply a proposed successor only on this invocation. Always recheck its
-- exact output. Nothing replaces an installed optimizer or its validator.
def compare (ops : List Op) : Except String Json := do
  let (driver,base :: others) ← plans | throw "empty training set"
  let (successor,winner,_,_) ← propose driver base others
  let (a,old) ← produce (wrap driver base.engine) ops
  let (b,used) ← produce successor ops
  unless Data.same a b do throw "changed report"
  let some out := checkReceipt (reify (program ops)) b | throw "invalid receipt"
  let argument := Data.arr [reify (program ops)]
  let threshold := min old used
  let finished := fun (t : Code) (budget : Nat) => (call t argument budget).isOk
  let original := wrap driver base.engine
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
    let (_,cost) ← produce (wrap driver (← parseGuestFrom src)) ops
    return (name,toJson cost)
  return Json.mkObj entries

end Lab.Diagnostic
