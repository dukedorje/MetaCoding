import Transform.Composition
import Runner

namespace Lab.Boundary
open Transform Lean

-- A different interpretation of an unaffordable withdrawal. Decline
-- the entire transaction, leave the balance intact and continue.
def decline : List Op → Nat → Nat
  | [], x => x
  | .add n :: ops, x => decline ops (x+n)
  | .sub n :: ops, x => decline ops (if n ≤ x then x-n else x)

theorem safe (ops : List Op) (x : Nat) (h : (summarize ops).debit ≤ x) :
    decline ops x = execute ops x := by
  have funded : 0 ≤ (x : Int) + (ledger ops).low := by
    have := debit_eq_neg_low ops
    omega
  clear h
  induction ops generalizing x with
  | nil => rfl
  | cons op ops ih =>
    simp only [ledger] at funded
    have low : (ledger ops).low ≤ 0 := by
      rw [ledger_eq]; simp [Summary.toLedger]
    cases op with
    | add n =>
      simp only [delta] at funded
      exact ih (x+n) (by omega)
    | sub n =>
      simp only [delta] at funded
      rw [decline, ite_eq_left (by omega)]
      exact ih (x-n) (by omega)

def witness (s : Summary) (k : Nat) : List Op :=
  [.add k, .sub (s.debit + k), .add s.credit]

theorem witness_summary (s : Summary) (k : Nat) : summarize (witness s k) = s := by
  cases s
  simp [witness,summarize,advance]
  <;> omega

theorem unbounded_error (s : Summary) (x k : Nat) (h : x < s.debit) :
    decline (witness s k) x = x + k + s.credit := by
  simp [witness,decline,show ¬s.debit+k ≤ x+k by omega]

/-- This concerns ALL representatives of one class. Two specific histories
    may still agree below the boundary. -/
theorem transfers_iff (s : Summary) (x : Nat) :
    (∀ a b, summarize a = s → summarize b = s → decline a x = decline b x) ↔
      s.debit ≤ x := by
  constructor
  · intro same
    by_cases h : s.debit ≤ x
    · exact h
    · have bad := same _ _ (witness_summary s 0) (witness_summary s 1)
      rw [unbounded_error _ _ _ (by omega), unbounded_error _ _ _ (by omega)] at bad
      omega
  · intro h a b ha hb
    rw [safe a x (ha.symm ▸ h), safe b x (hb.symm ▸ h),
        ← summarize_correct, ← summarize_correct, ha, hb]

def report (ops : List Op) (x : Nat) : Json :=
  let s := summarize ops
  let variants := [ops, compress ops, witness s 0, witness s 1]
  Json.mkObj [("opening",toJson x), ("threshold",toJson s.debit),
    ("allRepresentativesAgree",toJson (decide (s.debit ≤ x))),
    ("examples",toJson (variants.map fun p => Json.mkObj [
      ("chain",toJson (spelling p)), ("saturate",toJson (execute p x)),
      ("decline",toJson (decline p x))]))]

end Lab.Boundary
