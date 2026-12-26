import Balance

namespace Lab

/-- Accumulate a program from left to right. A withdrawal consumes any
    credit first, then adds the shortfall to the debit. -/
def advance (s : Summary) : Op → Summary
  | .add n => ⟨s.debit, s.credit + n⟩
  | .sub n => ⟨s.debit + (n - s.credit), s.credit - n⟩

def summarize (ops : List Op) : Summary := ops.foldl advance ⟨0, 0⟩

def compress (ops : List Op) : List Op := (summarize ops).program

theorem advance_correct (s : Summary) (op : Op) (x : Nat) :
    (advance s op).apply x = step (s.apply x) op := by
  cases op <;> simp only [advance, Summary.apply, step] <;> omega

theorem summarize_from (ops : List Op) (s : Summary) (x : Nat) :
    (ops.foldl advance s).apply x = execute ops (s.apply x) := by
  unfold execute
  induction ops generalizing s with
  | nil => rfl
  | cons op ops ih => rw [List.foldl_cons, List.foldl_cons, ih, advance_correct]

theorem summarize_correct (ops : List Op) (x : Nat) :
    (summarize ops).apply x = execute ops x :=
  summarize_from ops ⟨0, 0⟩ x

theorem Summary.program_correct (s : Summary) (x : Nat) :
    execute s.program x = s.apply x := by
  obtain ⟨d, c⟩ := s
  cases d <;> cases c <;> simp [program, execute, step, Summary.apply]

theorem compress_correct (ops : List Op) (x : Nat) :
    execute (compress ops) x = execute ops x :=
  ((summarize ops).program_correct x).trans (summarize_correct ops x)

theorem compress_length_le_two (ops : List Op) :
    (compress ops).length ≤ 2 := by
  unfold compress Summary.program
  split <;> split <;> simp

theorem compress_length_le (ops : List Op) :
    (compress ops).length ≤ ops.length := by
  match ops with
  | [] => decide
  | [op] =>
    cases op with
    | add n | sub n =>
      cases n <;> simp [compress, summarize, advance, Summary.program]
  | a :: b :: rest =>
    exact Nat.le_trans (compress_length_le_two _) (by simp)

/-- A conservative bound available from the syntax without running it. -/
def withdrawals : List Op → Nat
  | [] => 0
  | .add _ :: ops => withdrawals ops
  | .sub n :: ops => n + withdrawals ops

private theorem debit_from (ops : List Op) (s : Summary) :
    (ops.foldl advance s).debit ≤ s.debit + withdrawals ops := by
  induction ops generalizing s with
  | nil => exact Nat.le_refl _
  | cons op ops ih =>
    rw [List.foldl_cons]
    refine Nat.le_trans (ih _) ?_
    cases op <;> simp only [advance, withdrawals] <;> omega

theorem debit_le_withdrawals (ops : List Op) :
    (summarize ops).debit ≤ withdrawals ops := by
  simpa [summarize] using debit_from ops ⟨0, 0⟩

/-- For this program family, starting at zero exposes the floor. Starting at
    or above the debit exposes the linear part. Inputs from arbitrary sources
    need separate evidence for family membership and the bound. -/
def recover (bound atZero atBound : Nat) : Summary :=
  ⟨bound + atZero - atBound, atZero⟩

theorem Summary.recover_apply (s : Summary) (bound : Nat) (h : s.debit ≤ bound) :
    recover bound (s.apply 0) (s.apply bound) = s := by
  obtain ⟨d, c⟩ := s
  simp only [Summary.apply, recover, Summary.mk.injEq] at *
  omega

theorem recover_correct (ops : List Op) (bound : Nat)
    (h : (summarize ops).debit ≤ bound) :
    recover bound (execute ops 0) (execute ops bound) = summarize ops := by
  rw [← summarize_correct, ← summarize_correct]
  exact Summary.recover_apply _ _ h

theorem summarize_eq_iff (p q : List Op) :
    summarize p = summarize q ↔ ∀ x, execute p x = execute q x := by
  constructor
  · intro h x
    rw [← summarize_correct p, h, summarize_correct]
  · intro h
    let b := max (summarize p).debit (summarize q).debit
    rw [← recover_correct p b (Nat.le_max_left _ _), h, h]
    exact recover_correct q b (Nat.le_max_right _ _)

theorem two_questions (p q : List Op) (bound : Nat)
    (hp : (summarize p).debit ≤ bound) (hq : (summarize q).debit ≤ bound)
    (h0 : execute p 0 = execute q 0) (hB : execute p bound = execute q bound)
    (x : Nat) : execute p x = execute q x := by
  have same : summarize p = summarize q := by
    rw [← recover_correct p bound hp, h0, hB, recover_correct q bound hq]
  exact (summarize_eq_iff p q).mp same x

/-- Shortest by operation count among equivalent programs in this language.
    No claim about interpreter fuel, integer sizes, or intermediate events. -/
theorem compress_minimal (p q : List Op) (h : ∀ x, execute p x = execute q x) :
    (compress p).length ≤ q.length := by
  unfold compress
  rw [(summarize_eq_iff p q).mpr h]
  exact compress_length_le q

theorem compress_idempotent (p : List Op) : compress (compress p) = compress p := by
  exact congrArg Summary.program ((summarize_eq_iff _ _).mpr (compress_correct p))

/-- Without a justified bound, even agreement on the entire observed
    interval can conceal a difference at the very next input. -/
theorem insufficient_bound (b : Nat) :
    (∀ x ≤ b, execute [.sub b] x = execute [.sub (b+1)] x) ∧
    execute [.sub b] (b+1) ≠ execute [.sub (b+1)] (b+1) := by
  simp only [execute, List.foldl_cons, List.foldl_nil, step]
  constructor
  · intro x hx; omega
  · omega

/-- Two probes separate a family when agreement there forces agreement
    everywhere for any two programs in that family. -/
def separates (bound x y : Nat) : Prop :=
  ∀ p q : List Op, (summarize p).debit ≤ bound → (summarize q).debit ≤ bound →
    execute p x = execute q x → execute p y = execute q y →
    ∀ n, execute p n = execute q n

/-- Exact characterization of the questions, for a positive debit bound.
    This assumes only final-balance observations and no prior restrictions
    on the programs beyond the bound. -/
theorem separates_iff (bound x y : Nat) (hb : 0 < bound) :
    separates bound x y ↔ (x = 0 ∨ y = 0) ∧ bound ≤ max x y := by
  constructor
  · intro sep
    constructor
    · -- At any positive input, withdrawing one and re-crediting it
      -- looks identical to doing nothing. They disagree at zero.
      by_cases hx : x = 0
      · exact Or.inl hx
      by_cases hy : y = 0
      · exact Or.inr hy
      have bad := sep [] [.sub 1, .add 1] (Nat.zero_le _) hb
        (by simp [execute, step]; omega) (by simp [execute, step]; omega) 0
      contradiction
    · by_cases h : bound ≤ max x y
      · exact h
      let m := max x y
      have hp : (summarize [.sub m]).debit ≤ bound := by
        simp [summarize, advance, m]; omega
      have hq : (summarize [.sub (m+1)]).debit ≤ bound := by
        simp [summarize, advance, m]; omega
      obtain ⟨agree, disagree⟩ := insufficient_bound m
      exact False.elim (disagree (sep _ _ hp hq (agree x (Nat.le_max_left _ _))
        (agree y (Nat.le_max_right _ _)) (m+1)))
  · rintro ⟨zero, reach⟩ p q hp hq hx hy
    apply two_questions p q (max x y) (Nat.le_trans hp reach) (Nat.le_trans hq reach)
    · rcases zero with rfl | rfl
      · exact hx
      · exact hy
    · rcases Nat.le_total x y with h | h
      · rwa [Nat.max_eq_right h]
      · rwa [Nat.max_eq_left h]

theorem one_question_insufficient (bound x : Nat) (hb : 0 < bound) :
    ¬ separates bound x x := by
  rw [separates_iff _ _ _ hb]
  omega

end Lab
