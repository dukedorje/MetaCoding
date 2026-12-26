-- Appended to Model.lean during replay. The output file imports no search code.
namespace Guards

def values := [0, 1, 2]
def events : List Event := values.flatMap fun k => values.map fun v => (k, v)
def pairs := events.flatMap fun s => events.map fun e => (s, e)

-- Reject a missing, rearranged or disagreeing live observation before searching.
def checkOracle (file : String) : IO Unit := do
  let actual ← IO.FS.lines file
  let mut expected := #[]
  for (s, e) in pairs do
    let row := [s.1, s.2, e.1, e.2] ++ [false, true].flatMap fun policy =>
      [View.rank, .payload, .accepted].map fun v => see v policy s e
    expected := expected.push (String.intercalate " " (row.map toString))
  unless actual.size == 81 && actual == expected do
    throw <| IO.userError "live transition table differs from the model"
  IO.println "81 live register transitions and challenger transitions matched both models"

-- Only fixed atoms reach the printer. A guide supplies names, never code.
structure Expr where
  name : String
  code : String
  eval : Event → Event → Bool

structure Field where
  name : String
  code : String
  read : Event → Event → Nat

def fields : List Field := [
  ⟨"oldRank", "s.1", fun s _ => s.1⟩, ⟨"oldValue", "s.2", fun s _ => s.2⟩,
  ⟨"rank", "e.1", fun _ e => e.1⟩, ⟨"value", "e.2", fun _ e => e.2⟩]

def comparisons : List (String × String × (Nat → Nat → Bool)) := [
  ("=", "=", (· == ·)), ("!=", "≠", (· != ·)),
  ("<", "<", fun a b => decide (a < b)), (">", ">", fun a b => decide (a > b))]

def distinctPairs {α : Type} : List α → List (α × α)
  | [] => []
  | a :: rest => rest.map (a, ·) ++ distinctPairs rest

def atoms : List Expr := (distinctPairs fields).flatMap fun (a, b) =>
  comparisons.map fun (name, code, cmp) =>
    ⟨a.name ++ name ++ b.name, s!"{a.code} {code} {b.code}",
      fun s e => cmp (a.read s e) (b.read s e)⟩

def grammar : List Expr :=
  [⟨"always", "True", fun _ _ => true⟩, ⟨"never", "False", fun _ _ => false⟩] ++
  atoms ++ (distinctPairs atoms).flatMap fun (a, b) =>
    [⟨a.name ++ "|" ++ b.name, s!"{a.code} ∨ {b.code}", fun s e => a.eval s e || b.eval s e⟩,
     ⟨a.name ++ "&" ++ b.name, s!"{a.code} ∧ {b.code}", fun s e => a.eval s e && b.eval s e⟩]

def agrees (v : View) (s e : Event) := see v false s e == see v true s e

def witness (v : View) (g : Expr) :=
  pairs.find? fun (s, e) => g.eval s e != agrees v s e

-- Simple non-AI prior: prefer comparisons between the same fields of two events.
def parts (g : Expr) := (g.name.replace "&" "|").splitOn "|"

def structural (g : Expr) : Bool :=
  (parts g).all fun p => p == "always" || p == "never" ||
    (p.startsWith "oldRank" && p.endsWith "rank") ||
    (p.startsWith "oldValue" && p.endsWith "value")

def prioritize (gs : List Expr) (f : Expr → Bool) :=
  gs.filter f ++ gs.filter (fun g => !(f g))

-- Failed guesses supply examples for rejecting later ones cheaply.
-- Search the same set in each order. No proof status is decided here.
def search (v : View) (gs : List Expr) : IO (Expr × Nat × Nat) := do
  let mut examples : List (Event × Event) := []
  let mut tried := 0
  for g in gs do
    tried := tried + 1
    if examples.any (fun (s,e) => g.eval s e != agrees v s e) then continue
    match witness v g with
    | some pair => examples := pair :: examples
    | none => return (g, tried, examples.length)
  throw <| IO.userError s!"no exact guard for {repr v} in this grammar"

-- Search candidate state relations in this order. Rank and value are incomparable.
def relations : List Expr := [
  ⟨"anything", "True", fun _ _ => true⟩,
  ⟨"rank", "a.1 = b.1", fun a b => a.1 == b.1⟩,
  ⟨"value", "a.2 = b.2", fun a b => a.2 == b.2⟩,
  ⟨"state", "a = b", (· == ·)⟩]

def simulation (v : View) (g : Expr) : Option Expr :=
  relations.find? fun r => pairs.all fun (s, t) =>
    !r.eval s t || events.all fun e =>
      let ok := g.eval s e
      ((see v false s e == see v true t e) == ok) &&
        (!ok || r.eval (update false s e) (update true t e))

def certificate (name : String) (g r : Expr) : String :=
  let args := if g.name == "always" then "_ _" else "s e"
  let tactic := "intros; simp [see, wins, update, Bool.toNat] at * <;> grind"
  s!"\ntheorem {name}Trace (s : Event) (xs : List Event) :\n" ++
  s!"    traceOf .{name} false s xs = traceOf .{name} true s xs ↔\n" ++
  s!"    safe (fun {args} => {g.code}) s xs := by\n" ++
  s!"  apply liftGuard _ _ (fun a b => {r.code})\n" ++
  "  · intros; simp\n" ++ s!"  · {tactic}\n  · {tactic}\n#print axioms {name}Trace\n"

def views := [("rank", View.rank), ("payload", View.payload), ("accepted", View.accepted)]

def run (guide : List String) : IO String := do
  let gs := grammar
  let features :: hints := guide | throw <| IO.userError "empty guide"
  let prefs := features.splitOn " "
  unless prefs.length <= 4 && prefs.all (fun p => atoms.any (·.name == p)) do
    throw <| IO.userError "expected one to four known comparisons"
  let focus := fun g => (parts g).all fun p => p == "always" || p == "never" || prefs.contains p
  unless hints.length == views.length do
    throw <| IO.userError "supply exactly one guard per line for rank, payload and accepted"
  IO.println s!"{gs.length} possible guards. Search cost = candidates tried / counterexamples added."
  let mut out := "\nset_option linter.unusedSimpArgs false\n"
  for ((name, v), hint) in views.zip hints do
    let some guess := gs.find? (·.name == hint)
      | throw <| IO.userError s!"unknown guard for {name}"
    if let some (s,e) := witness v guess then
      IO.println s!"{name}: rejected hint {hint} at {s} + {e}, agreement={agrees v s e}"
    for (label, order) in [("plain", gs), ("field", prioritize gs structural),
        ("features", prioritize gs focus), ("guided", prioritize gs (·.name == hint))] do
      let (g, tried, cex) ← search v order
      let some r := simulation v g | throw <| IO.userError s!"no simulation for {name}"
      IO.println s!"{name} {label}: {tried}/{cex} {g.name} [relation={r.name}]"
      if label == "guided" then out := out ++ certificate name g r
  return out

end Guards
