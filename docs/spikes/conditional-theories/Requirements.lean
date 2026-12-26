-- Explore operation tables instead of input lists to distinguish necessary
-- laws from incidental properties of the initial implementation.
namespace Folds
abbrev Op := Nat → Nat → Nat

-- 0 is a two-sided unit. Four entries remain free over the three-element set.
def tables : List Op := (List.range 81).map fun index a b =>
  if a == 0 then b else if b == 0 then a
  else index / 3 ^ ((a - 1) * 2 + b - 1) % 3

def satisfies (op : Op) (law : Law) : Bool :=
  (environments ranks).all fun env => law.lhs.eval op 0 env == law.rhs.eval op 0 env

def compatible (op : Op) : Bool :=
  (lists 3).all fun xs => xs.foldl op 0 == xs.foldr (fun x acc => op acc x) 0

def subsets {α : Type} : List α → List (List α)
  | [] => [[]]
  | x :: xs => let rest := subsets xs; rest ++ rest.map (x :: ·)

def requirements : IO String := do
  let rows := tables.map fun op => (compatible op, laws.map (satisfies op))
  let fits := (subsets (List.range laws.length)).filter fun idx =>
    rows.all fun (goal, truth) => goal == idx.all (fun i => truth[i]!)
  let some best := (fits.mergeSort fun a b => a.length <= b.length).head?
    | throw <| IO.userError "no exact law combination"
  IO.println s!"{rows.length} tables, {(rows.filter Prod.fst).length} agree, {fits.length} fitting law sets"
  let mut clauses := []
  for (l,i) in laws.zipIdx do
    if best.contains i then
      clauses := clauses ++ ["(∀ " ++ String.intercalate " " l.args ++ ", " ++
        l.lhs.render "op" "u" ++ " = " ++ l.rhs.render "op" "u" ++ ")"]
  let condition := String.intercalate " ∧ " clauses
  IO.println s!"smallest fit: {condition}"
  -- Generic proof recipe. Necessity specializes the claim at short lists.
  -- Sufficiency reuses the generalized accumulator proof strategy.
  return "
section
variable {A : Type} (op : A → A → A) (u : A)
def backward (xs : List A) := xs.foldr (fun x acc => op acc x) u

theorem characterization (left : ∀ x, op u x = x) (right : ∀ x, op x u = x) :
    (∀ xs : List A, xs.foldl op u = backward op u xs) ↔
      " ++ condition ++ " := by
  constructor
  · intro h
    have two (x y : A) := h [x,y]
    have three (x y z : A) := h [x,y,z]
    simp only [backward, List.foldl_cons, List.foldl_nil, List.foldr_cons, List.foldr_nil, left] at two three
    repeat' apply And.intro
    all_goals intros; grind
  · intro laws xs
    have helper (s : A) : xs.foldl op s = op s (backward op u xs) := by
      induction xs generalizing s with
      | nil => exact (right s).symm
      | cons x xs ih =>
        simp only [List.foldl_cons, ih, backward, List.foldr_cons]
        grind
    exact (helper u).trans (left _)
end
#print axioms characterization
"

end Folds
