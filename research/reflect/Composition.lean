import Normal

/- The warehouse reading of the register, as in docs/discussions/two-searches.md.
   Here shipments are recorded even when the signed balance becomes negative. -/
namespace Lab

/-- Combine adjacent blocks in order. The first credit pays the second debit. -/
def Summary.thenDo (a b : Summary) : Summary :=
  ⟨a.debit + (b.debit - a.credit), a.credit - b.debit + b.credit⟩

theorem Summary.thenDo_apply (a b : Summary) (x : Nat) :
    (a.thenDo b).apply x = b.apply (a.apply x) := by
  simp only [thenDo, apply]
  omega

private theorem Summary.ext_apply {a b : Summary} (h : ∀ x, a.apply x = b.apply x) :
    a = b := by
  let k := max a.debit b.debit
  rw [← a.recover_apply k (Nat.le_max_left _ _), h, h]
  exact b.recover_apply k (Nat.le_max_right _ _)

theorem Summary.thenDo_assoc (a b c : Summary) :
    (a.thenDo b).thenDo c = a.thenDo (b.thenDo c) := by
  apply ext_apply
  intro x
  simp only [thenDo_apply]

theorem summarize_append (xs ys : List Op) :
    summarize (xs ++ ys) = (summarize xs).thenDo (summarize ys) := by
  apply Summary.ext_apply
  intro x
  simp only [Summary.thenDo_apply, summarize_correct, execute, List.foldl_append]

/-- The independent signed model tracks the total change and the least
    prefix sum, including zero for the empty prefix. -/
structure Ledger where
  total : Int
  low : Int
  deriving Repr, DecidableEq

def delta : Op → Int
  | .add n => n
  | .sub n => -(n : Int)

def ledger : List Op → Ledger
  | [] => ⟨0, 0⟩
  | op :: ops =>
    let rest := ledger ops
    ⟨delta op + rest.total, min 0 (delta op + rest.low)⟩

def Ledger.combine (a b : Ledger) : Ledger :=
  ⟨a.total + b.total, min a.low (a.total + b.low)⟩

def Summary.toLedger (s : Summary) : Ledger :=
  ⟨(s.credit : Int) - s.debit, -(s.debit : Int)⟩

theorem Summary.toLedger_thenDo (a b : Summary) :
    (a.thenDo b).toLedger = a.toLedger.combine b.toLedger := by
  simp only [thenDo, toLedger, Ledger.combine, Ledger.mk.injEq]
  omega

theorem ledger_eq (ops : List Op) : ledger ops = (summarize ops).toLedger := by
  induction ops with
  | nil => rfl
  | cons op ops ih =>
    have h : summarize (op :: ops) = (summarize [op]).thenDo (summarize ops) :=
      summarize_append [op] ops
    rw [ledger, h, Summary.toLedger_thenDo, ← ih]
    have low : (ledger ops).low ≤ 0 := by
      rw [ih]
      simp [Summary.toLedger]
    cases op <;> simp [summarize, advance, Summary.toLedger, Ledger.combine, delta] <;> omega

theorem ledger_append (xs ys : List Op) :
    ledger (xs ++ ys) = (ledger xs).combine (ledger ys) := by
  rw [ledger_eq, summarize_append, Summary.toLedger_thenDo, ← ledger_eq, ← ledger_eq]

theorem debit_eq_neg_low (ops : List Op) :
    ((summarize ops).debit : Int) = -(ledger ops).low := by
  rw [ledger_eq]
  simp [Summary.toLedger]

theorem credit_sub_debit_eq_total (ops : List Op) :
    ((summarize ops).credit : Int) - (summarize ops).debit = (ledger ops).total := by
  rw [ledger_eq]
  rfl

theorem low_iff (ops : List Op) (opening : Int) :
    (∀ n, 0 ≤ opening + (ledger (ops.take n)).total) ↔ 0 ≤ opening + (ledger ops).low := by
  induction ops generalizing opening with
  | nil => simp [ledger]
  | cons op ops ih =>
    change _ ↔ 0 ≤ opening + min 0 (delta op + (ledger ops).low)
    constructor
    · intro h
      have h0 : 0 ≤ opening := by simpa [ledger] using h 0
      have h1 : 0 ≤ opening + delta op + (ledger ops).low := by
        apply (ih _).mp
        intro n
        simpa [ledger, Int.add_assoc] using h (n+1)
      omega
    · intro h n
      cases n with
      | zero => simp [ledger]; omega
      | succ n =>
        have h1 := (ih (opening + delta op)).mpr (by omega) n
        simpa [ledger, Int.add_assoc] using h1

/-- The debit is precisely the least opening stock that avoids any shortage. -/
theorem no_shortage_iff (ops : List Op) (opening : Int) :
    (∀ n, 0 ≤ opening + (ledger (ops.take n)).total) ↔ (summarize ops).debit ≤ opening := by
  rw [low_iff, debit_eq_neg_low]
  omega

theorem signed_final_iff (ops : List Op) (x : Nat) :
    (execute ops x : Int) = x + (ledger ops).total ↔
    ∀ n, 0 ≤ (x : Int) + (ledger (ops.take n)).total := by
  rw [no_shortage_iff, ← credit_sub_debit_eq_total, ← summarize_correct, Summary.apply]
  omega

/-- Ledger equality and indistinguishability by all final register reads
    define exactly the same classes of histories. -/
theorem ledger_eq_iff (xs ys : List Op) :
    ledger xs = ledger ys ↔ ∀ x, execute xs x = execute ys x := by
  rw [← summarize_eq_iff, ledger_eq, ledger_eq]
  generalize summarize xs = a, summarize ys = b
  cases a
  cases b
  simp only [Summary.toLedger, Ledger.mk.injEq, Summary.mk.injEq]
  omega

/-- If the register's debit is bounded, two final reads also recover the
    signed ledger summary, including its least prefix sum. -/
theorem recover_ledger (ops : List Op) (bound : Nat)
    (h : (summarize ops).debit ≤ bound) :
    (recover bound (execute ops 0) (execute ops bound)).toLedger = ledger ops := by
  rw [recover_correct _ _ h, ledger_eq]

/-- Compression preserves the total and lowest prefix sum, but may
    forget the first shortage's location. -/
theorem ledger_compress (ops : List Op) : ledger (compress ops) = ledger ops := by
  rw [ledger_eq, ledger_eq, (summarize_eq_iff _ _).mpr (compress_correct ops)]

theorem warehouse_order :
    let a : List Op := [.sub 4, .add 6]
    let b : List Op := [.sub 3, .add 1]
    ledger (a ++ b) = ⟨0, -4⟩ ∧ ledger (b ++ a) = ⟨0, -6⟩ ∧
      (summarize a).thenDo (summarize b) ≠ (summarize b).thenDo (summarize a) := by
  decide

theorem timing_lost :
    let p : List Op := [.sub 4, .add 4, .add 0]
    let q : List Op := [.add 0, .sub 4, .add 4]
    summarize p = summarize q ∧
      3 + (ledger (p.take 1)).total < 0 ∧ 0 ≤ 3 + (ledger (q.take 1)).total := by
  decide

end Lab
