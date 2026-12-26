/- Finite theory exploration. The learner can evaluate the supplied hypotheses.
   Only the caller has the oracle. Scores count entries, so deduplicate models
   before calling if each distinct hypothesis should carry one vote. -/
namespace Inquiry
variable {α : Type}

def retain (models : List α) (predict : α → Nat → Nat) (input answer : Nat) : List α :=
  models.filter (fun m => predict m input == answer)

def retainAll (models : List α) (predict : α → Nat → Nat)
    (observations : List (Nat × Nat)) : List α :=
  models.filter fun m => observations.all fun (x, y) => predict m x == y

theorem mem_retain {models : List α} {predict : α → Nat → Nat} {x y : Nat} {m : α} :
    m ∈ retain models predict x y ↔ m ∈ models ∧ predict m x = y := by
  simp [retain]

theorem mem_retainAll {models : List α} {predict : α → Nat → Nat}
    {obs : List (Nat × Nat)} {m : α} :
    m ∈ retainAll models predict obs ↔
    m ∈ models ∧ ∀ p ∈ obs, predict m p.1 = p.2 := by
  simp [retainAll, List.all_eq_true]

/-- Compute one prediction per model, then count each answer's bucket. -/
def worst (models : List α) (predict : α → Nat → Nat) (input : Nat) : Nat :=
  let ys := models.map fun m => predict m input
  (ys.eraseDups.map (fun y => ys.count y)).max?.getD 0

/-- Vacuously true on the empty list. Check for inconsistent observations first. -/
def unanimous (models : List α) (predict : α → Nat → Nat) (input : Nat) : Bool :=
  worst models predict input == models.length

section
variable (models : List α) (predict : α → Nat → Nat) (x : Nat)

private theorem count_bucket (y : Nat) :
    (models.map fun m => predict m x).count y = (retain models predict x y).length := by
  rw [List.count_eq_length_filter, List.filter_map, List.length_map]
  rfl

theorem retain_le_worst (y : Nat) :
    (retain models predict x y).length ≤ worst models predict x := by
  rw [← count_bucket]
  unfold worst
  generalize models.map (fun m => predict m x) = ys
  dsimp only
  by_cases h : y ∈ ys
  · have hm : ys.count y ∈ ys.eraseDups.map (fun z => ys.count z) :=
      List.mem_map.mpr ⟨y, by simpa using h, rfl⟩
    rw [List.max?_eq_some_max (List.ne_nil_of_mem hm)]
    exact List.le_max_of_mem hm
  · simp [List.count_eq_zero_of_not_mem h]

theorem worst_attained : ∃ y, worst models predict x = (retain models predict x y).length := by
  cases models with
  | nil => exact ⟨0, by simp [worst, retain]⟩
  | cons m ms =>
    let ys := (m :: ms).map fun t => predict t x
    let counts := ys.eraseDups.map (fun z => ys.count z)
    have hm : ys.count (predict m x) ∈ counts :=
      List.mem_map.mpr ⟨predict m x, by simp [ys], rfl⟩
    have h := List.ne_nil_of_mem hm
    obtain ⟨y, _, hy⟩ := List.mem_map.mp (List.max_mem h)
    refine ⟨y, ?_⟩
    rw [← count_bucket]
    change counts.max?.getD 0 = ys.count y
    rw [List.max?_eq_some_max h]
    exact hy.symm

theorem unanimous_iff :
    unanimous models predict x = true ↔
      ∀ a ∈ models, ∀ b ∈ models, predict a x = predict b x := by
  obtain ⟨y, hy⟩ := worst_attained models predict x
  constructor
  · intro h
    simp only [unanimous, hy, beq_iff_eq, retain, List.length_filter_eq_length_iff] at h
    exact fun a ha b hb => (h a ha).trans (h b hb).symm
  · intro h
    cases models with
    | nil => simp [unanimous, worst]
    | cons m ms =>
      have full : (retain (m :: ms) predict x (predict m x)).length = (m :: ms).length :=
        List.length_filter_eq_length_iff.mpr fun a ha => beq_iff_eq.mpr (h a ha m (by simp))
      have lower := retain_le_worst (m :: ms) predict x (predict m x)
      have upper : (retain (m :: ms) predict x y).length ≤ (m :: ms).length :=
        List.length_filter_le _ _
      rw [unanimous, beq_iff_eq]
      omega

end

/-- Lexicographic ordering. A hint can only break a tie on worst-case cost. -/
structure Score where
  remaining : Nat
  priority : Nat
  input : Nat

def Score.le (a b : Score) : Prop :=
  a.remaining < b.remaining ∨
  (a.remaining = b.remaining ∧
   (a.priority < b.priority ∨ (a.priority = b.priority ∧ a.input ≤ b.input)))

private instance (a b : Score) : Decidable (a.le b) := by
  unfold Score.le
  infer_instance

private def cmp (a b : Score) : Bool := decide (a.le b)

private theorem cmp_iff (a b : Score) : cmp a b ↔ a.le b := by
  simp [cmp]

private def scored (models : List α) (predict : α → Nat → Nat) (prefer : List Nat)
    (x : Nat) : Score := ⟨worst models predict x, prefer.idxOf x, x⟩

private def ranked (models : List α) (inputs : List Nat)
    (predict : α → Nat → Nat) (prefer : List Nat) :=
  ((inputs.map (scored models predict prefer)).filter
    fun s => decide (s.remaining < models.length)).mergeSort cmp

/-- Minimize the largest possible survivor count in a single query.
    Only separating inputs are eligible. Earlier hints break ties, then
    smaller inputs. Missing or repeated hints never expand the legal set. -/
def choose (models : List α) (inputs : List Nat)
    (predict : α → Nat → Nat) (prefer : List Nat) : Option Nat :=
  (ranked models inputs predict prefer).head?.map Score.input

section
variable {models : List α} {inputs : List Nat} {predict : α → Nat → Nat} {prefer : List Nat}

private theorem mem_ranked {r : Score} :
    r ∈ ranked models inputs predict prefer ↔
      (∃ x ∈ inputs, scored models predict prefer x = r) ∧ r.remaining < models.length := by
  unfold ranked
  rw [(List.mergeSort_perm _ _).mem_iff]
  simp only [List.mem_filter, List.mem_map, decide_eq_true_eq]

theorem choose_order {x : Nat} (h : choose models inputs predict prefer = some x) :
    x ∈ inputs ∧ worst models predict x < models.length ∧
    ∀ y ∈ inputs, Score.le ⟨worst models predict x, prefer.idxOf x, x⟩
        ⟨worst models predict y, prefer.idxOf y, y⟩ := by
  unfold choose at h
  cases hr : ranked models inputs predict prefer with
  | nil => simp [hr] at h
  | cons r rs =>
    simp only [hr, List.head?_cons, Option.map_some, Option.some.injEq] at h
    obtain ⟨⟨z, hz, rfl⟩, lt⟩ := mem_ranked.mp
      (show r ∈ ranked models inputs predict prefer from hr ▸ List.mem_cons_self)
    change z = x at h
    subst x
    refine ⟨hz, lt, ?_⟩
    intro y hy
    change worst models predict z < models.length at lt
    by_cases hlt : worst models predict y < models.length
    · have hm : scored models predict prefer y ∈ ranked models inputs predict prefer :=
        mem_ranked.mpr ⟨⟨y,hy,rfl⟩, hlt⟩
      have hs : (ranked models inputs predict prefer).Pairwise (fun a b => cmp a b = true) := by
        apply List.pairwise_mergeSort
        · intro a b c
          simp only [cmp_iff, Score.le]
          omega
        · intro a b
          simp only [Bool.or_eq_true, cmp_iff, Score.le]
          omega
      rw [hr] at hm hs
      rcases List.mem_cons.mp hm with he | ht
      · have eq : y = z := congrArg Score.input he
        subst y
        exact Or.inr ⟨rfl, Or.inr ⟨rfl, Nat.le_refl _⟩⟩
      · exact (cmp_iff _ _).mp ((List.pairwise_cons.mp hs).1 _ ht)
    · exact Or.inl (show worst models predict z < worst models predict y by omega)

theorem choose_spec {x : Nat} (h : choose models inputs predict prefer = some x) :
    x ∈ inputs ∧ worst models predict x < models.length ∧
    ∀ y ∈ inputs, worst models predict x ≤ worst models predict y := by
  obtain ⟨hx, hl, best⟩ := choose_order h
  refine ⟨hx, hl, fun y hy => ?_⟩
  exact (best y hy).elim Nat.le_of_lt (fun ht => Nat.le_of_eq ht.1)

theorem choose_shrinks {x : Nat} (h : choose models inputs predict prefer = some x) (y : Nat) :
    (retain models predict x y).length < models.length :=
  Nat.lt_of_le_of_lt (retain_le_worst _ _ _ _) (choose_spec h).2.1

theorem choose_none_iff :
    choose models inputs predict prefer = none ↔
      ∀ x ∈ inputs, unanimous models predict x = true := by
  constructor
  · intro hn x hx
    unfold choose at hn
    simp only [Option.map_eq_none_iff, List.head?_eq_none_iff] at hn
    obtain ⟨y, hy⟩ := worst_attained models predict x
    have hu : (retain models predict x y).length ≤ models.length := List.length_filter_le _ _
    rw [unanimous, beq_iff_eq]
    apply Classical.byContradiction
    intro h
    have hm : scored models predict prefer x ∈ ranked models inputs predict prefer :=
      mem_ranked.mpr ⟨⟨x,hx,rfl⟩, show worst models predict x < models.length by omega⟩
    simp [hn] at hm
  · intro h
    cases hc : choose models inputs predict prefer with
    | none => rfl
    | some x =>
      have hu := h x (choose_spec hc).1
      have lt := (choose_spec hc).2.1
      rw [unanimous, beq_iff_eq] at hu
      omega

end
-- Four possible hidden quantities. Input 0 is useless, 1 splits them 1:3,
-- and 2 and 3 each split them 2:2. Input 9 is off limits.
private def query (m x : Nat) := if x == 3 then m % 2 else if m < x then 1 else 0

#guard choose [0,1,2,3] [3,2,1,0] query [9,0,1] == some 2
#guard choose [0,1,2,3] [3,2,1,0] query [9,0,1,3,3,2] == some 3
#guard choose [0,1,2,3] [0] query [2] == none
example : retainAll [0,1,2,3] query [(2,1), (3,0)] = [0] := by decide
example : retainAll [0,1,2,3] query [(2,1), (2,0)] = [] := by decide

end Inquiry
