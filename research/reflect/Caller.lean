import Routine

namespace Lab.Caller
open Transform (metered)
open Lean Reflect

/- Erase values and precedence, keeping the cursor movement of the pinned
   calculator. At the end of a parenthesized expression the real parser
   drops the next nonspace character without checking that it is ')'.
   Keep this behavior, including on malformed text. -/
inductive Phase where
  | factor | number | operator | done
  deriving DecidableEq

structure Cursor where
  phase : Phase := .factor
  depth : Nat := 0

def asks (p : Phase) (c : Nat) : Bool :=
  match p with
  | .factor => c != 32 && c != 40
  | .number => true
  | _ => false

def advance (s : Cursor) (c answer : Nat) : Cursor :=
  if s.phase = .done then s
  else if asks s.phase c && answer != 0 then ⟨.number, s.depth⟩
  else if c = 32 then ⟨if s.phase = .factor then .factor else .operator, s.depth⟩
  else if s.phase = .factor && c == 40 then ⟨.factor, s.depth + 1⟩
  else if [42,43,45,47].contains c then ⟨.factor, s.depth⟩
  else if s.depth = 0 then ⟨.done, 0⟩
  else ⟨.operator, s.depth - 1⟩

def events (f : Nat → Nat) : Cursor → List Nat → List (Nat × Nat)
  | _, [] => []
  | s, c :: cs =>
    if asks s.phase c then (c,f c) :: events f (advance s c (f c)) cs
    else events f (advance s c 0) cs

def calls (s : Cursor) (xs : List Nat) := (events Transform.Digit.digit s xs).map Prod.fst

def extra (c : Nat) := if 48 ≤ c ∧ c ≤ 58 then 1 else 0

theorem calls_subset (xs : List Nat) (s : Cursor) :
    calls s xs ⊆ xs := by
  induction xs generalizing s with
  | nil => simp [calls,events]
  | cons a xs ih =>
    unfold calls at *
    simp only [events]
    split
    · exact List.cons_subset_cons _ (ih _)
    · exact List.subset_cons_of_subset _ (ih _)

/-- Exact boundary for preserving the sequence of (argument, answer)
    pairs in this parser model. The final text can mask a changed answer. -/
theorem events_iff (xs : List Nat) (s : Cursor) :
    events Transform.Digit.digit s xs = events extra s xs ↔ 58 ∉ calls s xs := by
  unfold calls
  induction xs generalizing s with
  | nil => simp [events]
  | cons c xs ih =>
    simp only [events]
    split
    · by_cases h : c = 58
      · subst c; simp [Transform.Digit.digit, extra]
      · have eq : extra c = Transform.Digit.digit c := by
          unfold extra Transform.Digit.digit
          split <;> split <;> omega
        rw [eq]
        simp [ih, Ne.symm h]
    · exact ih _

-- A superset of well-formed arithmetic: no grammar validation required.
def alphabet : List Nat := "0123456789+-*/() ".toList.map Char.toNat

theorem arithmetic_safe (xs : List Nat) (h : xs ⊆ alphabet) :
    58 ∉ calls {} xs :=
  fun bad => (by decide : 58 ∉ alphabet) (h (calls_subset _ _ bad))

/-- The premise is about the calls that actually occur in the model.
    It also covers a colon in a suffix left unexamined. -/
theorem call_boundary (xs : List Nat) (h : 58 ∉ calls {} xs)
    (c : Nat) (hc : c ∈ calls {} xs) (o : Outcome) :
    Direct [] (.app Transform.Digit.original (.lit (.nat c))) o ↔
      Direct [] (.app Transform.Digit.allowsColon (.lit (.nat c))) o := by
  have hn : c ≠ 58 := fun eq => h (eq ▸ hc)
  have a := Transform.Digit.source_digit c
  have b := Transform.Digit.except_colon c hn
  exact ⟨fun ha => direct_deterministic a ha ▸ b,
         fun hb => direct_deterministic b hb ▸ a⟩

-- Observe every actual binary "less" operation at the primitive
-- instruction. In the pinned calculator only isDigit uses this opcode.
private def record (s next : State) (acc : List (Nat × Nat × Nat)) :=
  match s, next with
  | .running (.prim _) _ (.data (.arr [.nat a, .nat b]) :: .data (.nat 6) :: _) _,
    .running _ _ (.data (.nat y) :: _) _ => (a,b,y) :: acc
  | _, _ => acc

def watch : Nat → State → List (Nat × Nat × Nat) → State × List (Nat × Nat × Nat)
  | 0, s, acc => (s, acc.reverse)
  | n+1, s, acc =>
    let next := Reflect.step s
    watch n next (record s next acc)

/-- Reading comparisons leaves the ordinary unpriced machine state unchanged. -/
theorem watch_fst (n : Nat) (s : State) (acc : List (Nat × Nat × Nat)) :
    (watch n s acc).1 = Reflect.run n s := by
  induction n generalizing s acc with
  | zero => rfl
  | succ n ih => rw [watch, Reflect.run, ih]

example : 58 ∈ calls {} [48,42,49,58,50] := by decide
example : 58 ∉ calls {} [49,32,58,50] := by decide

private def pinned := include_str "routine-source.hom"

private def expected (limit : Nat) (e : List (Nat × Nat)) :=
  e.flatMap fun (c,y) => if c < 48 then [(c,48,1)] else [(c,48,0),(c,limit,y)]

private structure Result where
  text : String
  fuel : Nat
  arguments : List Nat

private def evaluate (source : String) (limit : Nat) (es : List (Nat × Nat)) :
    Except String Result := do
  let init := load (Reflect.compile (← Surface.read source.toUTF8))
  let (.halted (.value (.data (.text output))), used) := metered 5000000 init
    | throw "expected calculator text within five million fuel"
  -- Each charged step costs at least one fuel. The halted state stutters.
  let (.halted (.value (.data (.text again))), seen) := watch used init []
    | throw "machine trace did not finish"
  unless again == output do throw "machine trace changed answer"
  unless seen == expected limit es do
    throw s!"comparison trace disagrees with control model: {seen} vs {expected limit es}"
  let actual := (seen.filter fun p => p.2.1 == 48).map Prod.fst
  return ⟨String.ofList output,used,actual⟩

private def body (limit : Nat) := s!"case less c 48\n  0 -> less c {limit}\n  _ -> 0"

private def parse (b : String) : Except String Reflect.Term :=
  Surface.read ("fn c -> " ++ b ++ "\n").toUTF8

private def calculator (q : String) : Except String (String × (String → String)) := do
  let xs := q.toList.map Char.toNat
  unless xs.length ≤ 64 && xs.all (fun c => 32 ≤ c && c ≤ 126 && c != 34 && c != 92) do
    throw "use at most 64 printable ASCII characters excluding double quote and backslash"
  let marker := "def isDigit c = "
  let [pre, rest] := pinned.splitOn marker | throw "missing unique isDigit"
  let original :: tail := rest.splitOn "\n\n" | throw "missing classifier body"
  let qmark := "let question = \""
  let [before, after] := (String.intercalate "\n\n" tail).splitOn qmark
    | throw "missing question binding"
  let _ :: pieces := after.splitOn "\"" | throw "missing question literal"
  if pieces.isEmpty then throw "unterminated question"
  let source (b : String) :=
    pre ++ marker ++ b ++ "\n\n" ++ before ++ qmark ++ q ++ "\"" ++ String.intercalate "\"" pieces
  return (original,source)

def probe (q : String) : Except String Json := do
  let (original,source) ← calculator q
  let xs := q.toList.map Char.toNat
  let base ← parse original
  let variant ← parse (body 59)
  let safe ← parse (body 58)
  unless Data.same (reify base) (reify Transform.Digit.original) &&
      Data.same (reify variant) (reify Transform.Digit.allowsColon) &&
      Data.same (reify safe) (reify Transform.Digit.lowerFirst) &&
      Transform.Digit.certify base safe && !Transform.Digit.certify base variant do
    throw "classified source trees or acceptance changed"
  let es := events Transform.Digit.digit {} xs
  let proposed := events extra {} xs
  let a ← evaluate (source original) 58 es
  let b ← evaluate (source (body 59)) 59 proposed
  let legal ← evaluate (source (body 58)) 58 es
  let reaches := a.arguments.contains 58
  unless (es == proposed) == !reaches && legal.text == a.text &&
      (reaches || a.text == b.text) do throw "caller observation mismatch"
  return Json.mkObj [
    ("question",toJson q), ("source",toJson a.text), ("proposal",toJson b.text),
    ("sourceFuel",toJson a.fuel), ("proposalFuel",toJson b.fuel),
    ("safeFuel",toJson legal.fuel), ("calls",toJson a.arguments),
    ("events",toJson es), ("proposalEvents",toJson proposed),
    ("proposalCalls",toJson b.arguments), ("colonReached",toJson reaches),
    ("sameResult",toJson (a.text == b.text)), ("arithmeticAlphabet",toJson (xs.all alphabet.contains)),
    ("globalAccepted",toJson (Transform.Digit.certify base variant))]

-- Change only the model predictions. A syntax, budget or other execution
-- failure is not evidence that the checker caught the false prediction.
private def challenge (q : String) (wrong : List (Nat × Nat)) : Except String Json := do
  let (_,source) ← calculator q
  let actual := events extra {} (q.toList.map Char.toNat)
  let candidate := source (body 59)
  let result ← evaluate candidate 59 actual
  match evaluate candidate 59 wrong with
  | .ok _ => throw s!"accepted incorrect model for {q}"
  | .error msg =>
    unless msg == s!"comparison trace disagrees with control model: {expected 59 actual} vs {expected 59 wrong}" do
      throw msg
    return Json.mkObj [("question",toJson q), ("status","trace-mismatch"),
      ("checkedEvents",toJson actual), ("rejectedEvents",toJson wrong),
      ("proposalFuelPerRun",toJson result.fuel)]

def report : Except String Json := do
  let (.nat a, costA) ← call Transform.Digit.original (.nat 58) 100000 | throw "source at 58"
  let (.nat b, costB) ← call Transform.Digit.allowsColon (.nat 58) 100000 | throw "proposal at 58"
  unless a == 0 && b == 1 do throw "lost the global counterexample"
  let cases ← ["10/2+9", "2 * (3 + 4) * 5 - 100 / (7 - 2)", "1:2", "0*1:2", "1 :2",
    "1+:", "(1):2", "1x:2", "1+(:)", "((1+2)*3)", "", "0*1:"].mapM probe
  let wrongAnswer ← challenge "1:2" [(49,1),(58,0),(50,1)]
  let wrongCursor ← challenge "(1)" [(40,0),(49,1),(41,0)]
  return Json.mkObj [("input",toJson (58 : Nat)), ("source",toJson a), ("proposal",toJson b),
    ("negativeControls",toJson [wrongAnswer,wrongCursor]),
    ("sourceFuel",toJson costA), ("proposalFuel",toJson costB), ("cases",toJson cases)]

end Lab.Caller
