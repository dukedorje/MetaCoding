import Reflect.Arith
import Reflect.RunUntil

namespace Lab
open Reflect
variable [Ops]

/-- Run the actual transition function, retaining the unused budget. The cost
    query is capped at the remaining fuel, exactly as in runPricedWithin. -/
private def runLeft : Nat → State → State × Nat
  | 0, s => (s, 0)
  | n + 1, .halted o => (.halted o, n + 1)
  | n + 1, .fault => (.fault, n + 1)
  | n + 1, .running c env stk frames =>
    let s := State.running c env stk frames
    match stepCostWithin s (n + 1) with
    | 0 => runLeft n (Reflect.step s)
    | k + 1 =>
      if k + 1 ≤ n + 1 then runLeft (n - k) (Reflect.step s)
      else (s, n + 1)
termination_by fuel => fuel
decreasing_by all_goals omega

/-- Machine state and charged fuel. A zero-price step consumes one unit,
    an unaffordable step consumes none. This is not a CPU or allocation meter. -/
def metered (fuel : Nat) (s : State) : State × Nat :=
  let (out, left) := runLeft fuel s
  (out, fuel - left)

private theorem runLeft_spec (fuel : Nat) (s : State) :
    (runLeft fuel s).1 = runPricedWithin fuel s ∧ (runLeft fuel s).2 ≤ fuel := by
  induction fuel using Nat.strongRecOn generalizing s with
  | _ fuel ih =>
    cases fuel with
    | zero => rw [runLeft, runPricedWithin]; exact ⟨rfl, Nat.le_refl _⟩
    | succ n =>
      cases s with
      | halted o => rw [runLeft, runPricedWithin]; exact ⟨rfl, Nat.le_refl _⟩
      | fault => rw [runLeft, runPricedWithin]; exact ⟨rfl, Nat.le_refl _⟩
      | running c env stk frames =>
        rw [runLeft, runPricedWithin]
        case x_2 => intro o h; cases h
        case x_3 => intro h; cases h
        cases stepCostWithin (.running c env stk frames) (n + 1) with
        | zero =>
          obtain ⟨eq, le⟩ := ih n (by omega) (Reflect.step (.running c env stk frames))
          exact ⟨eq, Nat.le_succ_of_le le⟩
        | succ k =>
          by_cases affordable : k + 1 ≤ n + 1
          · simp only [affordable, ite_true]
            obtain ⟨eq, le⟩ := ih (n - k) (by omega) (Reflect.step (.running c env stk frames))
            exact ⟨eq, by omega⟩
          · simp [affordable]

theorem metered_fst (fuel : Nat) (s : State) :
    (metered fuel s).1 = runPricedWithin fuel s :=
  (runLeft_spec fuel s).1

theorem metered_le (fuel : Nat) (s : State) :
    (metered fuel s).2 ≤ fuel :=
  Nat.sub_le _ _

/-- State agreement and an upper bound alone would allow a meter returning
    zero on every input. This recurrence fixes the actual accounting rule. -/
theorem metered_step (fuel : Nat) {c env stk frames} :
    let s := State.running c env stk frames
    let price := max 1 (stepCost s)
    (metered fuel s).2 =
      if price ≤ fuel then price + (metered (fuel - price) (Reflect.step s)).2 else 0 := by
  dsimp only [metered]
  cases fuel with
  | zero => simp
  | succ n =>
    rw [runLeft, stepCostWithin_eq]
    generalize stepCost (.running c env stk frames) = k
    by_cases h : k ≤ n+1
    · rw [Nat.min_eq_left (by omega)]
      cases k with
      | zero =>
        have le := (runLeft_spec n (Reflect.step (.running c env stk frames))).2
        simp only [Nat.zero_le, Nat.max_eq_left, Nat.succ_sub_one, Nat.succ_le_succ_iff, ite_true]
        omega
      | succ k =>
        have le := (runLeft_spec (n-k) (Reflect.step (.running c env stk frames))).2
        rw [Nat.max_eq_right (by omega), ite_eq_left h, Nat.succ_sub_succ]
        simp only [h, ite_true]
        omega
    · rw [Nat.min_eq_right (by omega), ite_eq_right (by omega)]
      simp [show ¬ n + 1 ≤ n by omega]

theorem metered_terminal (fuel : Nat) (o : MOutcome) :
    metered fuel (.halted o) = (.halted o, 0) ∧
    metered fuel .fault = (.fault, 0) := by
  cases fuel <;> simp [metered, runLeft]

end Lab
