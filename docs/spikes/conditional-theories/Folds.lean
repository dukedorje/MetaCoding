-- The inputs are the four definitions above, extracted from Compare.lean.
namespace Folds

def ranks := [0, 1, 2]
def states : List (Option Nat) := none :: ranks.map some

def lists : Nat → List (List Nat)
  | 0 => [[]]
  | n+1 => [] :: (ranks.flatMap fun x => (lists n).map (x :: ·))

inductive Term
  | unit
  | var (name : String)
  | app (a b : Term)

def Term.render (op := "join") (u := "none") : Term → String
  | .unit => u
  | .var x => x
  | .app a b => s!"({op} {a.render op u} {b.render op u})"

def Term.eval {α : Type} (op : α → α → α) (u : α) (env : String → α) : Term → α
  | .unit => u
  | .var x => env x
  | .app a b => op (a.eval op u env) (b.eval op u env)

def Term.vars : Term → List String
  | .unit => []
  | .var x => [x]
  | .app a b => a.vars ++ b.vars

def products (as bs : List Term) := as.flatMap fun a => bs.map (Term.app a ·)
def variables := ["x", "y", "z"]

def terms : List Term := Id.run do
  let leaves := variables.map Term.var
  let base := leaves ++ [.unit]
  let pairs := products base base
  -- At size five, spend the budget on linear terms in three distinct variables.
  let triples := (products leaves pairs ++ products pairs leaves).filter fun t =>
    t.vars.eraseDups.length == 3
  return base ++ pairs ++ triples

def environments {α : Type} (domain : List α) : List (String → α) :=
  domain.flatMap fun x => domain.flatMap fun y => domain.map fun z =>
    fun name => if name == "x" then x else if name == "y" then y else z

structure Law where
  lhs : Term
  rhs : Term

def Law.args (l : Law) := l.rhs.vars.eraseDups

-- Group by evaluation. Keep short orientations, dropping variable renamings
-- and compound permutations of the three-variable laws.
def laws : List Law := Id.run do
  let mut reps : List (List (Option Nat) × Term) := []
  let mut found := []
  for t in terms do
    let table := (environments states).map fun env => t.eval join none env
    match reps.find? (·.1 == table) with
    | none => reps := (table, t) :: reps
    | some (_, rep) =>
      let vs := rep.vars.eraseDups
      if vs != [] && vs == variables.take vs.length &&
          (t.vars.eraseDups == vs || (t.vars.length == 2 && t.vars == vs.reverse)) then
        found := found ++ [Law.mk t rep]
  return found

-- An induction hypothesis starting at empty cannot directly handle a changed
-- accumulator. Search for a summary of the fold from any seed.
def helpers (xs : List (List Nat)) : List Term :=
  let base := [Term.var "s", .unit, .var "(batch xs)"]
  (base ++ products base base).filter fun t => states.all fun s => xs.all fun ys =>
    let env := fun name => if name == "s" then s else batch ys
    t.eval join none env == ys.foldl observe s

def emit (scope : String) : IO String := do
  let xs := (lists 3).mergeSort (fun a b => a.length <= b.length)
  if let some bad := xs.find? (fun ys => stream ys != batch ys) then
    IO.println s!"{scope} refuted on {bad}: stream={stream bad}, batch={batch bad}"
    return s!"\ntheorem refuted : stream {bad} ≠ batch {bad} := by decide\n#print axioms refuted\n"
  let mut out := "\n"
  let mut facts := []
  for (l,i) in laws.zipIdx do
    let args := String.intercalate " " l.args
    let cases := String.join (l.args.map fun v => s!"cases {v} <;> ")
    let stmt := s!"{l.lhs.render} = {l.rhs.render}"
    IO.println s!"{scope} candidate {stmt}"
    out := out ++ s!"theorem law{i} ({args} : Option Nat) : {stmt} := by\n" ++
      s!"  {cases}simp [join] <;> grind\n"
    facts := facts ++ [s!"= law{i}"]
  let solve := "grind only [" ++ String.intercalate ", " facts ++ "]"
  let candidates := helpers xs
  let some h := candidates.head? | throw <| IO.userError "no generalization in the grammar"
  IO.println s!"{scope} {terms.length} terms, {candidates.length}/12 generalizations fit, trying {h.render}"
  let script := "
theorem bridge (xs : List Nat) (s : Option Nat) :
    xs.foldl observe s = " ++ h.render ++ " := by
  induction xs generalizing s with
  | nil => simp only [List.foldl_nil, batch]; " ++ solve ++ "
  | cons x xs ih =>
    simp only [List.foldl_cons, ih, batch, observe]
    " ++ solve ++ "

theorem target (xs : List Nat) : stream xs = batch xs := by
  fail_if_success
    induction xs <;> simp only [stream, batch, List.foldl_cons, List.foldl_nil, observe] at * <;> " ++ solve ++ "
  simp only [stream, bridge]
  " ++ solve ++ "
#print axioms bridge
#print axioms target
"
  return out ++ script

end Folds
