-- The same arithmetic operation passes with a fixed natural accumulator and
-- fails when the first event initializes an optional accumulator (sub.lean).
theorem subtractUpdates (s : Nat) (xs : List Nat) :
    xs.foldl Nat.sub s = xs.foldr (fun x a => Nat.sub a x) s := by
  apply (actions Nat.sub).mpr _ s xs
  intro a x y
  change a - x - y = a - y - x
  omega

-- A fixed initial state may never reach the states where order matters.
def gatedStep (s : Nat) (x : Nat) := if s == 0 then 0 else x+1

theorem gatedZero (xs : List Nat) :
    xs.foldl gatedStep 0 = xs.foldr (fun x a => gatedStep a x) 0 := by
  have l : xs.foldl gatedStep 0 = 0 := by
    induction xs with
    | nil => rfl
    | cons x xs ih => exact ih
  have r : xs.foldr (fun x a => gatedStep a x) 0 = 0 := by
    clear l
    induction xs with
    | nil => rfl
    | cons x xs ih => rw [List.foldr_cons, ih]; rfl
  exact l.trans r.symm

example : gatedStep (gatedStep 1 0) 1 ≠ gatedStep (gatedStep 1 1) 0 := by decide

-- Adjacent swaps generate all permutations. Reuse the checked characterization
-- rather than conducting a second search for arbitrary reorderings.
theorem anyOrder {S E : Type} (step : S → E → S)
    (rev : ∀ (s : S) (xs : List E), xs.foldl step s = xs.foldr (fun x a => step a x) s)
    (s : S) {xs ys : List E} (h : xs.Perm ys) :
    xs.foldl step s = ys.foldl step s := by
  have swapLaw := (actions step).mp rev
  induction h generalizing s with
  | nil => rfl
  | cons x _ ih => exact ih (step s x)
  | swap x y zs => simp only [List.foldl_cons]; rw [swapLaw s y x]
  | trans _ _ ih1 ih2 => exact (ih1 s).trans (ih2 s)

theorem subtractInAnyOrder (s : Nat) {xs ys : List Nat} (h : xs.Perm ys) :
    xs.foldl Nat.sub s = ys.foldl Nat.sub s :=
  anyOrder Nat.sub subtractUpdates s h
#print axioms subtractInAnyOrder
