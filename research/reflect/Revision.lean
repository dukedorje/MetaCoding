import Experiment

open Transform

/- A deduction depends on the family and observations that implied it.
   Never feed deductions back as observations. Recompute the surviving
   models from the raw evidence after a challenge. -/
namespace Lab.Revision
open Lean

inductive Status where
  | retained | reopened | refuted | inconsistent
  deriving DecidableEq, Repr, ToJson

def assess (ms : List Summary) (x y : Nat) : Status :=
  if ms.isEmpty then .inconsistent
  else if ms.all fun m => m.apply x == y then .retained
  else if ms.any fun m => m.apply x == y then .reopened
  else .refuted

theorem retained_iff (ms : List Summary) (x y : Nat) :
    assess ms x y = .retained ↔ ms ≠ [] ∧ ∀ m ∈ ms, m.apply x = y := by
  unfold assess
  cases ms with
  | nil => simp
  | cons m ms =>
    simp only [List.isEmpty_cons, Bool.false_eq_true, ↓reduceIte]
    split
    · rename_i h; simp_all [List.all_eq_true]
    · rename_i h; split <;> simp_all [List.all_eq_true]

theorem refuted_iff (ms : List Summary) (x y : Nat) :
    assess ms x y = .refuted ↔ ms ≠ [] ∧ ∀ m ∈ ms, m.apply x ≠ y := by
  cases ms with
  | nil => simp [assess]
  | cons m ms =>
    simp only [assess, List.isEmpty_cons, Bool.false_eq_true, ↓reduceIte]
    split
    · rename_i h; simp_all [List.all_eq_true]
    · split <;> simp_all [List.any_eq_true] <;> grind

theorem reopened_iff (ms : List Summary) (x y : Nat) :
    assess ms x y = .reopened ↔
      (∃ m ∈ ms, m.apply x = y) ∧ (∃ m ∈ ms, m.apply x ≠ y) := by
  cases ms with
  | nil => simp [assess]
  | cons m ms =>
    simp only [assess, List.isEmpty_cons, Bool.false_eq_true, ↓reduceIte]
    split
    · rename_i h; simp_all [List.all_eq_true]
    · rename_i h
      have bad : ∃ t ∈ m :: ms, t.apply x ≠ y := by
        apply Classical.byContradiction
        intro H
        simp only [not_exists, not_and, Classical.not_not] at H
        exact h (by simpa [List.all_eq_true] using H)
      rw [and_iff_left bad]
      split <;> simp_all [List.any_eq_true] <;> grind

def report (p : Packet) (bound : Nat) (extra : List (Nat × Nat)) : Json := Id.run do
  let after := {p with bound := bound, observations := p.observations ++ extra}
  let old := survivors p
  let fresh := survivors after
  let prior := match old.head? with
    | none => []
    | some m =>
      p.menu.filterMap fun x =>
        if p.observations.any (·.1 == x) || !Inquiry.unanimous old Summary.apply x then none
        else
          let y := m.apply x
          let answers := (fresh.map (fun (t : Summary) => t.apply x)).eraseDups.mergeSort
          some (Json.mkObj [("input",toJson x), ("prior",toJson y),
            ("status",toJson (assess fresh x y)), ("possibleNow",toJson answers)])
  return Json.mkObj [("previous",advise p), ("current",advise after),
    ("menu",toJson p.menu), ("prefer",toJson p.prefer),
    ("observations",toJson p.observations), ("extra",toJson extra),
    ("priorDeductions",Json.arr prior.toArray)]

end Lab.Revision
