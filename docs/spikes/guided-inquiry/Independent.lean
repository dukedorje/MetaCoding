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

-- After scoring, generalize capacity itself. This was outside the search grammar.
theorem guided_capacity (a b k : Nat) (ha : 0 < a) (hb : 0 < b) (hk : 0 < k) :
    (a - 1) % k + (b - 1) % k ≥ k - 1 ↔
    (a + (k - 1)) / k + (b + (k - 1)) / k = (a + b + (k - 1)) / k := by
  have single (x : Nat) (hx : 0 < x) :
      (x + (k - 1)) / k = (x - 1) / k + 1 := by
    rw [show x + (k - 1) = x - 1 + k * 1 by omega, Nat.add_mul_div_left _ _ hk]
  let r := (a - 1) % k + (b - 1) % k + 1
  have pool : a + b - 1 = r + k * ((a - 1) / k + (b - 1) / k) := by
    rw [Nat.mul_add]
    unfold r
    have := Nat.mod_add_div (a - 1) k
    have := Nat.mod_add_div (b - 1) k
    omega
  rw [single a ha, single b hb, single (a + b) (by omega), pool, Nat.add_mul_div_left _ _ hk]
  have lo := Nat.le_div_iff_mul_le (x := 1) (y := r) hk
  have hi : r / k < 2 := by
    rw [Nat.div_lt_iff_lt_mul hk, Nat.two_mul]
    unfold r
    have := Nat.mod_lt (a - 1) hk
    have := Nat.mod_lt (b - 1) hk
    omega
  rw [Nat.one_mul] at lo
  unfold r at *
  omega

#print axioms guided_capacity
