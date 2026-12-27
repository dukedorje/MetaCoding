import Diagnostic

namespace Lab.Generate
open Transform Reflect Lean
abbrev Code := Reflect.Term

-- The grammar has no complete engines. Each field changes independently
-- on each opcode. In a tie, keep the first complete successful trial.
private inductive Update where
  | keep | add | sub

private structure Branch where
  high : Update
  lower : Update
  upper : Update

private structure Rule where
  deposit : Branch
  withdrawal : Branch
  share : Bool

private def grammar : List Rule :=
  let updates := [Update.keep, .add, .sub]
  let branches := updates.flatMap fun h => updates.flatMap fun l =>
    updates.map fun u => Branch.mk h l u
  branches.flatMap fun a => branches.flatMap fun b =>
    [false, true].map fun share => Rule.mk a b share

private def Branch.label (b : Branch) : String :=
  String.intercalate "," ([b.high,b.lower,b.upper].map fun
    | .keep => "keep" | .add => "add" | .sub => "sub")

private def Rule.label (r : Rule) : String :=
  s!"deposit({r.deposit.label}) withdrawal({r.withdrawal.label}) " ++
    (if r.share then "share-at-zero" else "direct")

private def update (u : Update) (x n : Code) : Code :=
  let op k := Reflect.Term.prim (.lit (.nat k)) (.cons x (.cons n (.lit (.arr []))))
  match u with
  | .keep => x
  | .add => op 0
  | .sub => op 1

private def triple (h l u : Code) : Code :=
  .cons h (.cons l (.cons u (.lit (.arr []))))

private def wrong := Surface.Read.wrongTerm

-- Each list cell binds its tail at index 0 and its head at index 1.
private def unpack (v : Code) (body : Code) : Nat → Code
  | 0 => .dcase v wrong wrong body wrong
  | n+1 => .dcase v wrong wrong wrong (unpack (.var 0) body n)

-- The nearest cell binds n, following the cells for high, lower, upper.
-- A successor arm also binds the predecessor. Sharing introduces a let
-- for the lower update and replaces the upper update only if high was 0.
private def transition (b : Branch) (extra : Nat) (share : Bool) : Code :=
  let high := Reflect.Term.var (7 + extra)
  let n := Reflect.Term.var (1 + extra)
  let h := update b.high high n
  let l := update b.lower (.var (5 + extra)) n
  let u := update b.upper (.var (3 + extra)) n
  if !share then triple h l u else
    let choice := Reflect.Term.dcase (Surface.Read.shift 1 high) (.var 0)
      (Surface.Read.shift 2 u) wrong wrong
    .app (.lam (triple (Surface.Read.shift 1 h) (.var 0) choice)) l

-- Zip the two recursive definitions from the quote down their common
-- cases on body and args. Keep the bound walk's destructors and recursive
-- call. At the old recursive let, consume a triple instead of one number.
private def fuse (r : Rule) : Code → Code → Except String Code
  | .dcase s z sc nil c, .dcase _ _ _ nil' c' => do
      if Data.same (reify nil) (reify wrong) then
        return .dcase s z sc nil (← fuse r c c')
      return .dcase s z sc (← fuse r nil nil') c
  | .app (.lam _) recCall@(.app (.var 13) (.var 3)),
    .app (.lam _) (.app (.app (.var 14) (.var 3)) (.var 12)) => do
      -- Two three-cell patterns [_,op,args], [_,prev,amount] bind
      -- twelve slots above body, recursion and second. Unpack three
      -- more cells for the recursive result and one for the amount.
      let second (depth i : Nat) := Reflect.Term.app (.var (14 + depth)) (.var (i + depth))
      let step := Reflect.Term.dcase (second 8 9) (transition r.deposit 0 r.share)
        (transition r.withdrawal 1 false) wrong wrong
      return unpack recCall (unpack (second 6 1) step 1) 3
  | _,_ => throw "unrecognized recursive scans"

private structure Source where
  second : Code
  emit : Code
  infer : Code
  finish : Code
  bound : Code
  probe : Code

private def extract (quoted : Data) (expected : Code) : Except String Source := do
  let some (.app builder infer) := unreifyWalk quoted | throw "invalid probe quote"
  unless Data.same (reify infer) (reify expected) do throw "changed infer"
  let .app (.lam a) second := builder | throw "missing second"
  let .app (.lam b) bound := a | throw "missing bound"
  let .app (.lam c) probe := b | throw "missing probe"
  let .app (.lam (.lam (.lam body))) emit := c | throw "missing emitter"
  let .app (.lam (.app (.lam (.app (.lam (.app (.lam finish) _)) _)) _)) _ := body
    | throw "missing probe bindings"
  -- Transplant the original continuation with its new stack layout.
  -- Old free variables [upper,lower,high,body,code,infer,emit,...].
  -- New layout [tail,upper,tail,lower,tail,high,code,infer,emit,...].
  unless (Surface.Read.frees 0 finish []).all ([0,1,2,5,6].contains ·) &&
      (Surface.Read.frees 0 emit []).isEmpty do throw "unexpected capture"
  let finish' := Surface.Read.mapFree (fun d j =>
    .var (d + (if j < 3 then 2*j+1 else j+2))) 0 finish
  return ⟨second,emit,infer,finish',bound,probe⟩

private def generate (s : Source) (r : Rule) : Except String Code := do
  let .app fix (.lam (.lam (.dcase (.var 0) (.lit (.nat 0)) sc nil c))) := s.bound
    | throw "missing bound loop"
  let .app _ (.lam (.lam (.lam (.dcase (.var 1) (.var 0) _ _ other)))) := s.probe
    | throw "missing probe loop"
  let zero := Reflect.Term.lit (.nat 0)
  let scan := Reflect.Term.app fix (.lam (.lam
    (.dcase (.var 0) (triple zero zero zero) sc nil (← fuse r c other))))
  -- code, infer, emit, scan, second
  let run := unpack (.app (.var 3) (.app (.var 4) (.var 0))) s.finish 3
  let bind (v body : Code) := Reflect.Term.app (.lam body) v
  let builder := bind s.second (bind scan (bind s.emit (.lam (.lam run))))
  return .app builder s.infer

private def wrap (driver engine : Code) : Code :=
  let template := Reflect.Term.app driver engine
  .app template (.lit (reify template))

private def checkInfer (expected engine : Code) : Except String Unit := do
  let .app _ actual := engine | throw "unapplied engine"
  unless Data.same (reify expected) (reify actual) do throw "changed infer"

private def checkEvidence (ops : List Op) (report : Data) : Except String Unit := do
  let some out := checkReceipt (reify (program ops)) report | throw "invalid receipt"
  unless certify ops (reify (program out)) == some out do throw "invalid certificate"

-- Unlike Lab.call, preserve the actual meter reading on every outcome.
private def measure (t : Code) (ops : List Op) : Nat × Except String Data :=
  let input := Data.arr [reify (program ops)]
  let (out,cost) := metered 5000000 (load (Reflect.compile (.app t (.lit input))))
  (cost, match out with
    | .halted (.value (.data d)) => (checkEvidence ops d).map (fun _ => d)
    | .running .. => .error "fuel limit"
    | .halted _ => .error "expected data"
    | .fault => .error "machine fault")

private structure Trial where
  fuel : Nat
  runs : Nat
  last : Except String Data

private def train (driver infer engine : Code) (batch : List (List Op)) :
    Except String Trial := do
  checkInfer infer engine
  let t := wrap driver engine
  let mut fuel := 0
  let mut runs := 0
  let mut last := Except.error "empty training batch"
  for ops in batch do
    let (cost,result) := measure t ops
    fuel := fuel + cost
    runs := runs + 1
    last := result
    if !result.isOk then break
  return ⟨fuel,runs,last⟩

private structure Winner where
  rule : Rule
  engine : Code
  price : Nat

private structure Stats where
  failed : Nat := 0
  failedRuns : Nat := 0
  failedFuel : Nat := 0
  passed : List (String × Nat) := []
  passedFuel : Nat := 0

private structure Result where
  driver : Code
  source : Source
  winner : Winner
  stats : Stats

private def probeText := include_str "condense-probe.hom"

-- All candidates originate at this quote. The supplied fused and reuse
-- engines are read only by the separate comparisons below.
private def search (seed : Code) : Except String Result := do
  let driver ← Surface.readString (include_str "self.hom")
  let .app _ infer ← parseGuest | throw "missing original infer"
  let s ← extract (reify seed) infer
  let mut stats : Stats := {}
  let mut best : Option Winner := none
  for r in grammar do
    let engine ← generate s r
    let t ← train driver infer engine Diagnostic.training
    if !t.last.isOk then
      stats := { stats with
        failed := stats.failed + 1
        failedRuns := stats.failedRuns + t.runs
        failedFuel := stats.failedFuel + t.fuel }
    else
      stats := { stats with
        passed := (r.label,t.fuel) :: stats.passed
        passedFuel := stats.passedFuel + t.fuel }
      if best.all (t.fuel < ·.price) then best := some ⟨r,engine,t.fuel⟩
  let some winner := best | throw "no successful trial"
  return ⟨driver,s,winner,stats⟩

private structure Comparison where
  prices : Json
  baseline : Nat
  selected : Nat
  receipt : Data

private def compareAll (result : Result) (batch : List (List Op)) : Except String Comparison := do
  let supplied := [("original",guestText), ("probe",probeText),
    ("fused",include_str "condense-fused.hom"), ("reuse",include_str "condense-reuse.hom")]
  let mut costs := []
  let mut total := 0
  for (name,text) in supplied do
    let t ← train result.driver result.source.infer (← parseGuestFrom text) batch
    if let .error e := t.last then throw s!"{name}: {e}"
    total := total + t.fuel
    costs := (name,toJson t.fuel) :: costs
  let t ← train result.driver result.source.infer result.winner.engine batch
  let evidence ← t.last
  return ⟨Json.mkObj (("selected",toJson t.fuel) :: costs),total,t.fuel,evidence⟩

-- A beta-equivalent infer still violates exact preservation. A quote of
-- the correct replacement alone still omits the three observations.
private def controls (result : Result) : Except String Nat := do
  let .app builder infer := result.winner.engine | throw "missing infer"
  let bad := Reflect.Term.app builder (.app (.lam (.var 0)) infer)
  let .error "changed infer" := train result.driver result.source.infer bad Diagnostic.training
    | throw "infer control failed"
  let some ops := Diagnostic.training.head? | throw "empty training"
  let .arr [proposal,_,_,_] := receipt ops | throw "missing evidence fields"
  let incomplete := Reflect.Term.app (.lam (.lam (.lit (.arr [proposal])))) infer
  let t ← train result.driver result.source.infer incomplete [ops]
  let .error "invalid receipt" := t.last | throw "evidence control failed"
  return t.fuel

private def replay (result : Result) : Except String Nat := do
  let t ← train result.driver result.source.infer result.winner.engine Diagnostic.training
  unless t.last.isOk && t.fuel == result.winner.price do throw "replay failed"
  return t.fuel

-- Hold the training search until a generation command is invoked. Multiple
-- evaluations in one process reuse the winner without using test inputs.
private def trained : Thunk (Except String Result) :=
  ⟨fun _ => do search (← parseGuestFrom probeText)⟩

def report (_ : Unit := ()) : Except String Json := do
  let r ← trained.get
  let c ← compareAll r Diagnostic.training
  let price := c.selected
  unless price == r.winner.price do throw "inconsistent replay cost"
  let s := r.stats
  let spent := s.failedFuel + s.passedFuel
  return Json.mkObj [
    ("rule",toJson r.winner.rule.label), ("training",toJson (Diagnostic.training.map spelling)),
    ("generated",toJson grammar.length), ("failed",toJson s.failed),
    ("failedRuns",toJson s.failedRuns), ("failedFuel",toJson s.failedFuel),
    ("passed",toJson s.passed.length), ("passedFuel",toJson s.passedFuel),
    ("passedRules",Json.mkObj (s.passed.map fun (name,cost) => (name,toJson cost))),
    ("searchFuel",toJson spent), ("replayFuel",toJson price),
    ("baselineFuel",toJson c.baseline), ("totalFuel",toJson (spent+price+c.baseline)),
    ("trainingFuel",c.prices), ("separateControlFuel",toJson (← controls r)),
    ("rejected",toJson ["changed infer","missing evidence"])]

def generateCode (_ : Unit := ()) : Except String Json := do
  let r ← trained.get
  let _ ← replay r
  return codeJson (reify (wrap r.driver r.winner.engine))

def probe (ops : List Op) : Except String Json := do
  let r ← trained.get
  let c ← compareAll r [ops]
  let j := c.prices.setObjVal! "rule" (toJson r.winner.rule.label)
  let j := j.setObjVal! "source" (toJson (spelling ops))
  let j := j.setObjVal! "replacement" (toJson (spelling (compress ops)))
  return j.setObjVal! "receipt" (codeJson c.receipt)

def winningEngine (_ : Unit := ()) : Except String Reflect.Term :=
  trained.get.map (·.winner.engine)

-- A post-selection comparison. Perturb only the sharing decision and
-- never feed the challenge price into selection. Preserve failed costs.
def alternative (ops : List Op) : Except String Json := do
  let r ← trained.get
  let other := {r.winner.rule with share := !r.winner.rule.share}
  let candidate ← generate r.source other
  let t ← train r.driver r.source.infer candidate [ops]
  match t.last with
  | .error err => return Json.mkObj [("error",toJson err),("fuel",toJson t.fuel)]
  | .ok d => return Json.mkObj [("rule",toJson other.label), ("fuel",toJson t.fuel),
      ("receipt",codeJson d)]

end Lab.Generate
