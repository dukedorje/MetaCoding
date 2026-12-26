import Balance
import Reflect.Arith
import Reflect.Correctness
import Reflect.RunUntilProof

namespace Lab
open Reflect

/-- Lower one balance operation to a Reflect primitive on [previous, amount]. -/
def lower (prev : Term) : Op → Term
  | .add n => .prim (.lit (.nat 0)) (.cons prev (.lit (.arr [.nat n])))
  | .sub n => .prim (.lit (.nat 1)) (.cons prev (.lit (.arr [.nat n])))

def body (ops : List Op) : Term := ops.foldl lower (.var 0)
def program (ops : List Op) : Term := .lam (body ops)

private theorem lower_correct {env : Env} {prev : Term} {x : Nat}
    (h : Direct env prev (.value (.data (.nat x)))) (op : Op) :
    Direct env (lower prev op) (.value (.data (.nat (step x op)))) := by
  cases op with
  | add n =>
    exact Direct.primData (k := 0) (d := .arr [.nat x, .nat n]) .lit (.consArr h .lit)
  | sub n =>
    exact Direct.primData (k := 1) (d := .arr [.nat x, .nat n]) .lit (.consArr h .lit)

private theorem fold_correct (ops : List Op) {env : Env} {prev : Term} {x : Nat}
    (h : Direct env prev (.value (.data (.nat x)))) :
    Direct env (ops.foldl lower prev) (.value (.data (.nat (execute ops x)))) := by
  induction ops generalizing prev x with
  | nil => exact h
  | cons op ops ih => exact ih (lower_correct h op)

/-- The actual lowered program has exactly the specified arithmetic outcome. -/
theorem program_correct (ops : List Op) (x : Nat) (o : Outcome) :
    Direct [] (.app (program ops) (.lit (.nat x))) o ↔
      o = .value (.data (.nat (execute ops x))) := by
  have h : Direct [] (.app (program ops) (.lit (.nat x)))
      (.value (.data (.nat (execute ops x)))) :=
    .appValue (b := body ops) (cap := []) (v := .data (.nat x)) .lam .lit
      (fold_correct ops (prev := .var 0) (.varBound rfl))
  exact ⟨fun ho => direct_deterministic ho h, fun he => he.symm ▸ h⟩

/-- Each level interprets the program as data, adding one result wrapper. -/
theorem program_level (ops : List Op) (x k : Nat) (o : Outcome) :
    Direct [] (level k (.app (program ops) (.lit (.nat x)))) o ↔
      o = lift k (.value (.data (.nat (execute ops x)))) := by
  have h := (tower k _ _).mp ((program_correct ops x _).mpr rfl)
  exact ⟨fun ho => direct_deterministic ho h, fun he => he.symm ▸ h⟩

-- A finite halting trace has a finite price. The bound may depend on every
-- intermediate state, so this does not promise equal cost for two programs.
private theorem priced_halts {n : Nat} {s : State} {w : MOutcome}
    (h : run n s = .halted w) :
    ∃ bound, ∀ fuel ≥ bound, runPriced fuel s = .halted w := by
  induction n generalizing s with
  | zero =>
    change s = .halted w at h
    subst s
    exact ⟨0, fun f _ => by cases f <;> rw [runPriced]⟩
  | succ n ih =>
    cases s with
    | halted o =>
      rw [run_halted] at h
      exact ⟨0, fun f _ => by cases f <;> rw [runPriced] <;> exact h⟩
    | fault => rw [run_fault] at h; cases h
    | running c env stk fr =>
      obtain ⟨b, hb⟩ := ih (s := Reflect.step (.running c env stk fr)) h
      refine ⟨b + stepCost (.running c env stk fr) + 1, ?_⟩
      intro fuel hf
      cases fuel with
      | zero => omega
      | succ f =>
        rw [runPriced]
        case x_2 => intro o h'; cases h'
        case x_3 => intro h'; cases h'
        split
        · apply hb; omega
        · split
          · apply hb; omega
          · omega

/-- At each interpreter depth, sufficient priced fuel yields the specified
    read-back on Reflect's compiled machine. The bound need not be uniform. -/
theorem program_priced (ops : List Op) (x k : Nat) :
    ∃ bound, ∀ fuel ≥ bound, ∃ w,
      runPricedWithin fuel (load (compile (level k (.app (program ops) (.lit (.nat x)))))) =
        .halted w ∧
      readOutcome w = some (lift k (.value (.data (.nat (execute ops x))))) := by
  obtain ⟨_, w, hw, hr⟩ := (machine_correct _ _).mp ((program_level ops x k _).mpr rfl)
  obtain ⟨b, hb⟩ := priced_halts hw
  rw [runPriced_eq_within] at hb
  exact ⟨b, fun f hf => ⟨w, hb f hf, hr⟩⟩

/-- Even below the existential bound, a halted run cannot have another answer. -/
theorem program_halted (ops : List Op) (x k fuel : Nat) {w : MOutcome}
    (h : runPricedWithin fuel
      (load (compile (level k (.app (program ops) (.lit (.nat x)))))) = .halted w) :
    readOutcome w = some (lift k (.value (.data (.nat (execute ops x))))) := by
  rw [← runPriced_eq_within] at h
  obtain ⟨_, hr⟩ := runPriced_reach h
  obtain ⟨_, _, hw, ho⟩ := (machine_correct _ _).mp ((program_level ops x k _).mpr rfl)
  rw [MP.halted_unique hr hw]
  exact ho

end Lab
