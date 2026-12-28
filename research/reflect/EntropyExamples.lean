import Information
import Boundary
import Retention
import Transform.Meaning

namespace Lab.EntropyExamples
open Transform Information

private instance : DecidableEq Meaning := fun a b =>
  if h : Meaning.toSummary a = Meaning.toSummary b then
    isTrue (Meaning.from_to.injective h)
  else isFalse (fun eq => h (congrArg Meaning.toSummary eq))

/-- The representation depends on the chosen observer. The entropy
    of the final-balance quotient equals that of the computed summary. -/
theorem meaning_entropy (xs : List (List Op)) :
    entropy xs summarize = entropy xs Meaning.ofOps :=
  recode xs Meaning.ofOps Meaning.toSummary Meaning.fromSummary Meaning.from_to

theorem canonical_preserves (xs : List (List Op)) :
    entropy xs compress = entropy xs summarize := by
  apply (all_samples_iff compress summarize).mpr _ xs
  intro a b
  constructor
  · intro h
    apply (summarize_eq_iff a b).mpr
    intro x
    rw [← compress_correct a, ← compress_correct b, h]
  · intro h; simp [compress,h]

-- At every opening, saturation is determined by the summary.
theorem no_loss (xs : List (List Op)) (x : Nat) :
    let l := residual xs summarize (fun ops => execute ops x)
    l.1 = l.2 := by
  apply (recoverable_iff _ _).mpr _ xs
  intro a b h
  exact (summarize_eq_iff a b).mp h x

theorem transfer (s : Summary) (x : Nat) :
    (∀ xs : List (List Op), (∀ p ∈ xs, summarize p = s) →
      let l := residual xs summarize (fun p => Boundary.decline p x)
      l.1 = l.2) ↔ s.debit ≤ x := by
  rw [← Boundary.transfers_iff]
  constructor
  · intro h a b ha hb
    have eq := h [a,b] (by simp [ha,hb])
    exact ((residual_law [a,b] summarize (fun p => Boundary.decline p x)).2.mp eq.symm)
      a (by simp) b (by simp) (ha.trans hb.symm)
  · intro h xs hs
    exact ((residual_law xs summarize (fun p => Boundary.decline p x)).2.mpr
      fun a ha b hb _ => h a b (hs a ha) (hs b hb)).symm

private theorem copies (a n : Nat) : (List.replicate n a).prod = a ^ n := by
  induction n with
  | zero => simp
  | succ n ih => simp [List.replicate_succ,ih,Nat.pow_succ,Nat.mul_comm]

private theorem constant_mass (s : Summary) (n : Nat) :
    mass (List.range n) (fun k => summarize (Boundary.witness s k)) = n^n := by
  unfold mass
  have row (k : Nat) :
      (cell (List.range n) (fun i => summarize (Boundary.witness s i)) k).length = n := by
    simp [cell,Boundary.witness_summary]
    rw [List.filter_eq_self.mpr (by simp),List.length_range]
  rw [List.map_congr_left (g := Function.const _ n) (fun k _ => row k),
      List.map_const,List.length_range,copies]

/-- The prior is uniform on k = 0,...,n-1. For n positive the result
    decodes to log₂ n bits. The n=0 algebraic case has no bit reading. -/
theorem full_loss (s : Summary) (x n : Nat) (h : x < s.debit) :
    residual (List.range n) (fun k => summarize (Boundary.witness s k))
      (fun k => Boundary.decline (Boundary.witness s k) x) = (n^n,1) := by
  let j := joint (fun k => summarize (Boundary.witness s k))
    (fun k => Boundary.decline (Boundary.witness s k) x)
  have row (k : Nat) (hk : k ∈ List.range n) : (cell (List.range n) j k).length = 1 := by
    have eq : cell (List.range n) j k = (List.range n).filter (fun i => i == k) := by
      apply List.filter_congr
      intro i _
      simp [j,joint,Boundary.witness_summary,Boundary.unbounded_error s x _ h,eq_comm]
      by_cases e : i = k <;> simp_all [Ne.symm]
    rw [eq,← List.count_eq_length_filter,List.nodup_range.count,ite_eq_left hk]
  change (mass _ _, mass (List.range n) j) = _
  rw [constant_mass]
  unfold mass
  rw [List.map_congr_left (g := Function.const _ 1) row, List.map_const, copies]
  simp

def four := [[false,false],[false,true],[true,false],[true,true]].map History.encode

def atZero (p : List Op) := History.first p 0
def atOne (p : List Op) := History.first p 1

-- For four rows, 256/16 means one bit, 16/16 means zero.
theorem wrong_bit :
    residual four summarize atZero = (256,16) ∧
    residual four summarize atOne = (256,16) ∧
    residual four (joint summarize atZero) atOne = (16,1) ∧
    residual four (joint summarize atOne) atOne = (16,16) := by decide

-- Even perfect recoverability does not certify the intended decoder.
theorem wrong_decoder :
    let flip := fun b : Bool => !b
    residual [false,true] flip id = (1,1) ∧
    (∀ b, flip b ≠ b) := by decide

-- In particular this fixed transformation is safe for a query precisely
-- when the summary suffices on every pair of histories.
theorem compression_criterion {A : Type} [DecidableEq A] (q : List Op → A) :
    (∀ p, q (compress p) = q p) ↔
      ∀ a b, (residual [a,b] summarize q).1 = (residual [a,b] summarize q).2 :=
  canonical_iff summarize q compress
    (fun p => (summarize_eq_iff _ _).mpr (compress_correct p))
    (fun a b h => by simp [compress,h])

-- From the twelve-model example. A and B partition the same prior in
-- different ways. Shrinking the worst branch and maximizing the entropy
-- of the answer are different objectives.
def splitA (x : Nat) := if x < 6 then 0 else x
def splitB (x : Nat) := x / 5

theorem closed_compression {A : Type} [DecidableEq A] (xs : List (List Op))
    (q : List Op → A) :
    (∀ p ∈ xs, q (compress p) = q p) ↔
    let l := residual (xs ++ xs.map compress) summarize q
    l.2 = l.1 :=
  closed_iff xs summarize q compress
    (fun p => (summarize_eq_iff _ _).mpr (compress_correct p))
    (fun a b h => by simp [compress,h])

theorem rival_questions :
    let ms := List.range 12
    Inquiry.worst ms (fun m _ => splitA m) 0 = 6 ∧
    Inquiry.worst ms (fun m _ => splitB m) 0 = 5 ∧
    mass ms splitA < mass ms splitB := by decide

-- One rare shift of size k+1 among n+1 rows. It can be increased
-- arbitrarily without changing the entropy factors.
theorem rare_loss (s : Summary) (x n k : Nat) (h : x < s.debit) :
    let rows := (k+1) :: List.replicate n 0
    let f := fun i => summarize (Boundary.witness s i)
    let q := fun i => Boundary.decline (Boundary.witness s i) x
    residual rows f q = ((n+1)^(n+1), n^n) ∧ q (k+1) = q 0 + (k+1) := by
  intro rows f q
  have hf (i : Nat) : f i = s := Boundary.witness_summary s i
  have hq (i : Nat) : q i = x + i + s.credit := Boundary.unbounded_error s x i h
  have cf (i : Nat) : (cell rows f i).length = n+1 := by
    unfold cell
    rw [List.filter_eq_self.mpr (by simp [hf])]
    simp [rows]
  let j := joint f q
  have ce : (cell rows j (k+1)).length = 1 := by
    have ne : j (k+1) ≠ j 0 := by simp [j,joint,hq,hf]
    simp [cell,rows,ne]
  have co : (cell rows j 0).length = n := by
    have ne : j 0 ≠ j (k+1) := by simp [j,joint,hq,hf]
    simp [cell,rows,ne]
  change (mass rows f, mass rows j) = _ ∧ _
  constructor
  · unfold mass
    rw [List.map_congr_left (g := Function.const _ (n+1)) (fun i _ => cf i),
        List.map_const,copies]
    rw [show rows.length = n+1 by simp [rows]]
    change (_, (((k+1) :: List.replicate n 0).map _).prod) = _
    simp only [List.map_cons,List.map_replicate,ce,co,List.prod_cons,copies,Nat.one_mul]
  · rw [hq,hq]; omega

theorem loss_on_one_row :
    let p := [Op.sub 1, .sub 1]
    let q := fun a => Boundary.decline a 1
    residual [p] summarize q = (1,1) ∧ q (compress p) ≠ q p := by decide

end Lab.EntropyExamples
