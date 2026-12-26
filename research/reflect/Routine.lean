import Runner

namespace Lab.Routine
open Reflect Lean

/- The surface reader expands built-in arithmetic into curried lambdas,
   and a case into a binding and a data eliminator. Match that *exact*
   representation. The parser itself is outside this proof. -/
private def lit (n : Nat) : Reflect.Term := .lit (.nat n)

private def binary (op : Nat) (a b : Reflect.Term) : Reflect.Term :=
  let args := Reflect.Term.cons (.var 1) (.cons (.var 0) (.lit (.arr [])))
  .app (.app (.lam (.lam (.prim (lit op) args))) a) b

private def guardZero (condition yes : Reflect.Term) : Reflect.Term :=
  .app (.lam (.dcase (.var 0) yes (lit 0) (lit 0) (lit 0))) condition

def original : Reflect.Term :=
  .lam (guardZero (binary 6 (.var 0) (lit 48))
    (binary 6 (.var 1) (binary 0 (lit 57) (lit 1))))

def lowerFirst : Reflect.Term :=
  .lam (guardZero (binary 6 (.var 0) (lit 48)) (binary 6 (.var 1) (lit 58)))

def upperFirst : Reflect.Term :=
  .lam (guardZero (binary 6 (lit 57) (.var 0)) (binary 6 (lit 47) (.var 1)))

def digit (c : Nat) : Nat := if 48 ≤ c ∧ c ≤ 57 then 1 else 0

private abbrev val (n : Nat) := Outcome.value (.data (.nat n))

private theorem binary_direct {env : Env} {a b : Reflect.Term} {x y : Nat} (op : Nat)
    (ha : Direct env a (val x)) (hb : Direct env b (val y)) :
    Direct env (binary op a b) (.value (.data (arith op (.arr [.nat x, .nat y])))) := by
  exact .appValue (.appValue .lam ha .lam) hb
    (.primData (k := op) (d := .arr [.nat x, .nat y]) .lit
      (.consArr (.varBound rfl) (.consArr (.varBound rfl) .lit)))

private theorem less_direct {env : Env} {a b : Reflect.Term} {x y : Nat}
    (ha : Direct env a (val x)) (hb : Direct env b (val y)) :
    Direct env (binary 6 a b) (val (if x < y then 1 else 0)) := by
  exact binary_direct 6 ha hb

private theorem accept {env : Env} {test branch : Reflect.Term} {out : Nat}
    (h : Direct env test (val 0))
    (hb : Direct (.data (.nat 0) :: env) branch (val out)) :
    Direct env (guardZero test branch) (val out) :=
  .appValue .lam h (.caseZero (.varBound rfl) hb)

private theorem refuse {env : Env} {test branch : Reflect.Term}
    (h : Direct env test (val 1)) :
    Direct env (guardZero test branch) (val 0) :=
  .appValue .lam h (.caseSucc (k := 0) (.varBound rfl) .lit)

private theorem lower_digit (c : Nat) (b : Reflect.Term) (limit : Nat)
    (h : Direct [.data (.nat 0), .data (.nat c)] b (val limit))
    (ok : c < limit ↔ c ≤ 57) :
    Direct [] (.app (.lam (guardZero (binary 6 (.var 0) (lit 48))
      (binary 6 (.var 1) b))) (lit c)) (val (digit c)) := by
  apply Direct.appValue .lam (Direct.lit (d := .nat c))
  have ht := less_direct (env := [.data (.nat c)]) (x := c) (y := 48)
    (a := .var 0) (b := lit 48) (.varBound rfl) .lit
  by_cases hc : c < 48
  · rw [ite_eq_left hc] at ht
    rw [digit, ite_eq_right (by omega)]
    exact refuse ht
  · rw [ite_eq_right hc] at ht
    apply accept ht
    rw [show digit c = (if c < limit then 1 else 0) from by unfold digit; split <;> split <;> omega]
    exact less_direct (x := c) (y := limit) (.varBound rfl) h

theorem source_digit (c : Nat) :
    Direct [] (.app original (lit c)) (val (digit c)) :=
  lower_digit c _ 58 (binary_direct (x := 57) (y := 1) 0 .lit .lit) (by omega)

-- A narrower domain rehabilitates one rejected proposal. The caller
-- would have to establish this precondition at every call.
def allowsColon : Reflect.Term :=
  .lam (guardZero (binary 6 (.var 0) (lit 48)) (binary 6 (.var 1) (lit 59)))

theorem except_colon (c : Nat) (hc : c ≠ 58) :
    Direct [] (.app allowsColon (lit c)) (val (digit c)) :=
  lower_digit c _ 59 .lit (by omega)

private theorem upper_digit (c : Nat) :
    Direct [] (.app upperFirst (lit c)) (val (digit c)) := by
  apply Direct.appValue .lam (Direct.lit (d := .nat c))
  have ht := less_direct (env := [.data (.nat c)]) (x := 57) (y := c)
    (a := lit 57) (b := .var 0) .lit (.varBound rfl)
  by_cases hc : 57 < c
  · rw [ite_eq_left hc] at ht
    rw [digit, ite_eq_right (by omega)]
    exact refuse ht
  · rw [ite_eq_right hc] at ht
    apply accept ht
    rw [show digit c = (if 47 < c then 1 else 0) from by unfold digit; split <;> split <;> omega]
    exact less_direct (x := 47) (y := c) .lit (.varBound rfl)

def certify (src dst : Reflect.Term) : Bool :=
  Data.same (reify src) (reify original) &&
  (Data.same (reify dst) (reify lowerFirst) || Data.same (reify dst) (reify upperFirst))

private theorem reify_eq {s t : Reflect.Term} : reify s = reify t ↔ s = t := by
  constructor
  · intro h
    have h' := congrArg unreify h
    simpa only [unreify_reify, Option.some.injEq] using h'
  · exact congrArg reify

/-- The independent gate recognizes two proven code trees. Unrecognized
    terms are outside its scope, even when they are correct. -/
theorem certify_sound {src dst : Reflect.Term} (h : certify src dst)
    (c : Nat) (o : Outcome) :
    Direct [] (.app src (.lit (.nat c))) o ↔ Direct [] (.app dst (.lit (.nat c))) o := by
  simp only [certify, Bool.and_eq_true, Bool.or_eq_true, Data.same_iff, reify_eq] at h
  rcases h with ⟨rfl, h⟩
  have hv : Direct [] (.app dst (lit c)) (val (digit c)) := by
    rcases h with rfl | rfl
    · exact lower_digit c _ 58 .lit (by omega)
    · exact upper_digit c
  constructor
  · intro h1; exact (direct_deterministic (source_digit c) h1) ▸ hv
  · intro h1; exact (direct_deterministic hv h1) ▸ source_digit c


private def pinned := include_str "routine-source.hom"
private def start := "def isDigit c = "

private structure Slice where
  pre : String
  body : String
  post : String

private def extract (s : String) : Except String Slice := do
  let [pre, rest] := s.splitOn start | throw "expected one isDigit definition"
  let body :: more := rest.splitOn "\n\n" | throw "missing isDigit body"
  if more.isEmpty then throw "expected further calculator definitions"
  return ⟨pre ++ start, body, "\n\n" ++ String.intercalate "\n\n" more⟩

private def parse (body : String) : Except String Reflect.Term :=
  Surface.read ("fn c -> " ++ body ++ "\n").toUTF8

private structure Candidate where
  order : String
  lo : Nat
  hi : Nat
  body : String

private def candidates : List Candidate :=
  [47, 48, 49].flatMap fun lo =>
  [56, 57, 58].flatMap fun hi =>
  [⟨"lower", lo, hi, s!"case less c {lo}\n  0 -> less c {hi+1}\n  _ -> 0"⟩,
   ⟨"upper", lo, hi, s!"case less {hi} c\n  0 -> less {lo-1} c\n  _ -> 0"⟩]

private def train := [32,40,43,50,51,52,53,97]

private structure Evaluation where
  outputs : List Nat
  fuel : Nat

private def evaluate (term : Reflect.Term) (inputs : List Nat) : Except String Evaluation := do
  let mut outputs := []
  let mut cost := 0
  for x in inputs do
    let (.nat y, fuel) ← call term (.nat x) 100000 | throw "expected number"
    outputs := y :: outputs
    cost := cost + fuel
  return ⟨outputs.reverse, cost⟩

private structure Entry where
  candidate : Candidate
  term : Reflect.Term
  fits : Bool
  accepted : Bool
  fuel : Nat

private structure Search where
  slice : Slice
  src : Reflect.Term
  baseline : Nat
  rows : List Entry
  chosen : Entry

private def Search.charge (s : Search) : Nat := s.baseline + (s.rows.map Entry.fuel).sum

-- The benchmark supplies the source at the call boundary. Input rotation
-- changes traversal without changing the set of questions.
@[noinline] private def search (source : String) (inputs : List Nat) : Except String Search := do
  let part ← extract source
  let src ← parse part.body
  let truth ← evaluate src inputs
  let rows ← candidates.mapM fun cand => do
    let t ← parse cand.body
    let e ← evaluate t inputs
    return Entry.mk cand t (e.outputs == truth.outputs) (certify src t) e.fuel
  let some winner := ((rows.filter fun r => r.fits && r.accepted).mergeSort
    fun a b => a.fuel ≤ b.fuel).head? | throw "no accepted proposal"
  return ⟨part, src, truth.fuel, rows, winner⟩

def bench (mode : String) (nonce : Nat) : Except String Nat := do
  let inputs := train.rotateLeft (nonce % train.length)
  match mode with
  | "search" => return (← search pinned inputs).charge
  | "before" => return (← evaluate original inputs).fuel
  | "after" => return (← evaluate lowerFirst inputs).fuel
  | _ => throw "expected search, before or after"

private def calculator (s : String) : Except String (String × Nat) := do
  let t ← Surface.read s.toUTF8
  match metered 5000000 (load (Reflect.compile t)) with
  | (.halted (.value (.data (.text chars))), cost) => return (String.ofList chars, cost)
  | _ => throw "calculator failed to yield text within fuel"

-- Post-selection only. Repeat the whole pinned program with a single
-- literal changed, including all the proposals the proof gate rejected.
def context (question : Option String) : Except String Json := do
  let part ← extract pinned
  let src ← parse part.body
  let post ← match question with
    | none => pure part.post
    | some q => do
      unless q.length ≤ 64 && q.toList.all (fun c => "0123456789+-*/() :".toList.contains c) do
        throw "use up to 64 calculator characters including spaces and colon"
      let marker := "let question = \""
      let [a,b] := part.post.splitOn marker | throw "missing question binding"
      let _ :: rest := b.splitOn "\"" | throw "missing question literal"
      if rest.isEmpty then throw "missing end of question literal"
      pure (a ++ marker ++ q ++ "\"" ++ String.intercalate "\"" rest)
  let (originalText,base) ← calculator (part.pre ++ part.body ++ post)
  let rows ← candidates.mapM fun c => do
    let t ← parse c.body
    let (value,cost) ← calculator (part.pre ++ c.body ++ post)
    return Json.mkObj [("lo",toJson c.lo), ("hi",toJson c.hi), ("order",toJson c.order),
      ("accepted",toJson (certify src t)), ("matches",toJson (value == originalText)),
      ("exceptColonTree",toJson (Data.same (reify t) (reify allowsColon))),
      ("result",toJson value), ("fuel",toJson cost)]
  return Json.mkObj [("result",toJson originalText), ("fuel",toJson base), ("rows",toJson rows)]

private def fuelState (term : Reflect.Term) (x budget : Nat) : String × Nat :=
  match metered budget (load (Reflect.compile (.app term (lit x)))) with
  | (.running .., n) => ("exhausted",n)
  | (.halted (.value (.data (.nat _))), n) => ("halted",n)
  | (_, n) => ("error",n)

private def fields (r : Entry) : List (String × Json) :=
  [("order", toJson r.candidate.order), ("lo", toJson r.candidate.lo),
   ("hi", toJson r.candidate.hi), ("fits", toJson r.fits),
   ("accepted", toJson r.accepted), ("fuel", toJson r.fuel)]

private def holdout := [0, 47, 48, 49, 56, 57, 58, 59, 0x10FFFF, 2^128]
private def high := [97, 98, 99, 100, 101]

private def predict (e : Entry) (x : Nat) : Nat :=
  if e.candidate.lo ≤ x ∧ x ≤ e.candidate.hi then 1 else 0

-- A separate post-selection experiment. Start from *all* sparse fits.
-- Select without inspecting gate decisions, then audit each survivor's
-- prediction for the chosen input on the actual compiled candidate.
private def askBoundaries (s : Search) : Except String Json := do
  let menu := List.range 128
  let mut rivals := s.rows.filter Entry.fits
  let mut sourceFuel := 0
  let mut auditFuel := 0
  let mut steps := #[]
  for _ in [:rivals.length] do
    let some x := Inquiry.choose rivals menu predict [] | break
    let (.nat y, cost) ← call s.src (.nat x) 100000 | throw "expected digit answer"
    let mut audit := 0
    for r in rivals do
      let (.nat v, fuel) ← call r.term (.nat x) 100000 | throw "expected rival answer"
      unless v == predict r x do throw "candidate disagrees with interval model"
      audit := audit + fuel
    let next := Inquiry.retain rivals predict x y
    steps := steps.push <| Json.mkObj [
      ("input", toJson x), ("answer", toJson y),
      ("before", toJson rivals.length), ("after", toJson next.length),
      ("sourceFuel", toJson cost), ("auditFuel", toJson audit)]
    rivals := next
    sourceFuel := sourceFuel + cost
    auditFuel := auditFuel + audit
  unless (Inquiry.choose rivals menu predict []).isNone && rivals.length == 2 &&
      rivals.all Entry.accepted do throw "unexpected classification frontier"
  return Json.mkObj [
    ("steps", Json.arr steps), ("remaining", toJson rivals.length),
    ("status", "no-legal-separator"), ("orders", toJson (rivals.map (·.candidate.order))),
    ("sourceFuel", toJson sourceFuel), ("auditFuel", toJson auditFuel)]

def report : Except String Json := do
  let s ← search pinned train
  unless Data.same (reify s.chosen.term) (reify lowerFirst) do
    throw "selection changed, revisit benchmark"
  let some upper := s.rows.find? fun r =>
    r.accepted && Data.same (reify r.term) (reify upperFirst)
    | throw "upper-first alternative missing"
  -- The holdout never participates in selection. Exhibit a real machine
  -- counterexample for every rejected term, charging those extra runs apart.
  let oracle ← evaluate s.src holdout
  unless oracle.outputs == holdout.map digit do throw "source disagrees with specification"
  let mut auditFuel := oracle.fuel
  let mut rows := #[]
  for r in s.rows do
    let check ← evaluate r.term holdout
    auditFuel := auditFuel + check.fuel
    let first := (holdout.zip (oracle.outputs.zip check.outputs)).find? fun (_,a,b) => a != b
    unless first.isNone == r.accepted do throw "holdout no longer separates rejected terms"
    rows := rows.push (Json.mkObj (("counterexample", toJson first) :: fields r))
  let (value, base) ← calculator pinned
  let (answer, proposed) ← calculator (s.slice.pre ++ s.chosen.candidate.body ++ s.slice.post)
  unless value == answer do throw "calculator changed"
  let lowMix ← evaluate s.chosen.term high
  let highMix ← evaluate upper.term high
  unless highMix.fuel < lowMix.fuel && s.chosen.fuel < upper.fuel do
    throw "workload no longer reverses the ranking"
  let x := 50
  let old ← evaluate s.src [x]
  let new ← evaluate s.chosen.term [x]
  let b := new.fuel
  let (left,leftCost) := fuelState s.src x b
  let (right,rightCost) := fuelState s.chosen.term x b
  unless left == "exhausted" && right == "halted" && old.outputs == new.outputs do
    throw "missing fixed-fuel witness"
  let questions ← askBoundaries s
  let (lowerStatus,lowerCost) := fuelState s.chosen.term 97 43
  let (upperStatus,upperCost) := fuelState upper.term 97 43
  unless lowerStatus == "exhausted" && upperStatus == "halted" do
    throw "missing witness for survivor order"
  let saved := s.baseline - s.chosen.fuel
  let diagnostics := (← questions.getObjValAs? Nat "sourceFuel") +
    (← questions.getObjValAs? Nat "auditFuel")
  let total := s.charge + auditFuel + base + proposed + lowMix.fuel + highMix.fuel +
    old.fuel + new.fuel + leftCost + rightCost + diagnostics + lowerCost + upperCost
  return Json.mkObj [
    ("totalReportFuel", toJson total), ("budgetWitnessFuel",toJson (leftCost + rightCost + lowerCost + upperCost)),
    ("questions", questions),
    ("orderBudget", Json.mkObj [("input", toJson 97), ("budget", toJson 43),
      ("lowerFirst", toJson lowerStatus), ("upperFirst", toJson upperStatus)]),
    ("workload", toJson train), ("sourceFuel", toJson s.baseline),
    ("searchFuel", toJson s.charge), ("candidates", Json.arr rows),
    ("winner", Json.mkObj (("body", toJson s.chosen.candidate.body) :: fields s.chosen)),
    ("reuseForBreakEven", if saved == 0 then Json.null else toJson ((s.charge + saved - 1) / saved)),
    ("audit", Json.mkObj [("inputs", toJson (holdout.map toString)), ("fuel", toJson auditFuel)]),
    ("high", Json.mkObj [("inputs", toJson high), ("lowerFirst", toJson lowMix.fuel),
      ("upperFirst", toJson highMix.fuel)]),
    ("fixedBudget", Json.mkObj [("input", toJson x), ("budget", toJson b),
      ("original", toJson left), ("replacement", toJson right), ("sourceFuel", toJson old.fuel),
      ("replacementFuel", toJson new.fuel), ("answer", toJson (digit x))]),
    ("calculator", Json.mkObj [("result", toJson value), ("sourceFuel", toJson base),
      ("replacementFuel", toJson proposed)])]

end Lab.Routine

def Lab.routineReport : Except String Lean.Json := Lab.Routine.report
