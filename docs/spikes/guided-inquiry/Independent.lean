import Std

/- Independent check after the blind trial. Unit capacity is five.
   Agreement means that pooling the batches saves no container. -/
def agree (a b : Nat) : Prop :=
  (a + 4) / 5 + (b + 4) / 5 = (a + b + 4) / 5

def guided (a b : Nat) : Prop :=
  (a - 1) % 5 + (b - 1) % 5 ≥ 4

def plain (a b : Nat) : Prop :=
  a % 5 + b % 5 ≥ 6

theorem guided_correct (a b : Nat) (ha : a > 0) (hb : b > 0) :
    guided a b ↔ agree a b := by
  unfold guided agree
  omega

theorem plain_counterexample : agree 10 11 ∧ ¬ plain 10 11 := by
  unfold agree plain
  decide

-- Nat subtraction saturates, unlike Python's signed subtraction.
theorem zero_counterexample : agree 0 11 ∧ ¬ guided 0 11 := by
  unfold agree guided
  decide

theorem plain_errors (a b : Nat) :
    (¬ (plain a b ↔ agree a b)) ↔ (a % 5 = 0 ∨ b % 5 = 0) := by
  unfold plain agree
  omega

theorem shifted_correct (a b : Nat) :
    ((a + 4) % 5 + (b + 4) % 5 ≥ 4) ↔ agree a b := by
  unfold agree
  omega

#print axioms guided_correct
#print axioms plain_counterexample
#print axioms zero_counterexample
#print axioms plain_errors
#print axioms shifted_correct
