/- Finite Shannon entropy in exact multiplicative coordinates.
A row is one unit of probability mass. Duplicates implement rational
weights. At sample size n > 0, a pair (a,b) means log₂(a/b) / n bits.
No logarithm, division or floating point enters a proof. -/
namespace Lab.Information
variable {Ω A B C : Type}

def cell [DecidableEq A] (xs : List Ω) (f : Ω → A) (x : Ω) : List Ω :=
  xs.filter fun y => decide (f x = f y)

def mass [DecidableEq A] (xs : List Ω) (f : Ω → A) : Nat :=
  (xs.map fun x => (cell xs f x).length).prod

def joint (f : Ω → A) (g : Ω → B) (x : Ω) := (f x,g x)

def Determines (xs : List Ω) (f : Ω → A) (q : Ω → B) : Prop :=
  ∀ x ∈ xs, ∀ y ∈ xs, f x = f y → q x = q y

/-- An exact representation of 2^(n H(q|f)). -/
def residual [DecidableEq A] [DecidableEq B] (xs : List Ω) (f : Ω → A) (q : Ω → B) :=
  (mass xs f, mass xs (joint f q))

def entropy [DecidableEq A] (xs : List Ω) (f : Ω → A) :=
  (xs.length ^ xs.length, mass xs f)

private theorem product_bound (xs : List Ω) (a b : Ω → Nat)
    (h : ∀ x ∈ xs, 0 < a x ∧ a x ≤ b x) :
    0 < (xs.map a).prod ∧ (xs.map a).prod ≤ (xs.map b).prod ∧
      ((xs.map a).prod = (xs.map b).prod ↔ ∀ x ∈ xs, a x = b x) := by
  induction xs with
  | nil => simp
  | cons x xs ih =>
    obtain ⟨p,le⟩ := h x (by simp)
    obtain ⟨pt,lt,eq⟩ := ih (fun y hy => h y (by simp [hy]))
    simp only [List.map_cons,List.prod_cons,List.forall_mem_cons]
    refine ⟨Nat.mul_pos p pt, Nat.mul_le_mul le lt, ?_⟩
    constructor
    · intro e
      have same : a x = b x := by
        apply Nat.le_antisymm le; apply Nat.le_of_not_gt
        intro hlt
        have := Nat.lt_of_lt_of_le (Nat.mul_lt_mul_of_pos_right hlt pt)
          (Nat.mul_le_mul_left (b x) lt)
        omega
      rw [same] at e
      exact ⟨same,eq.mp (Nat.mul_left_cancel (by omega) e)⟩
    · rintro ⟨he,ht⟩
      rw [he,eq.mpr ht]

variable [DecidableEq A] [DecidableEq B] [DecidableEq C]
variable (xs : List Ω) (f : Ω → A) (q : Ω → B) (r : Ω → C)

theorem positive (x : Ω) (hx : x ∈ xs) : 0 < (cell xs f x).length :=
  List.length_pos_of_mem (a := x) (by simp [cell,hx])

theorem mass_pos : 0 < mass xs f :=
  (product_bound xs (fun x => (cell xs f x).length) _ (fun x h =>
    ⟨positive xs f x h, Nat.le_refl _⟩)).1

theorem joint_cell (x : Ω) : cell xs (joint f q) x =
    (cell xs f x).filter (fun y => decide (q x = q y)) := by
  simp only [cell,List.filter_filter]
  apply List.filter_congr
  intro y _
  simp [joint,Bool.and_comm]

/-- Conditioning leaves zero uncertainty precisely on the support where
    no two histories agree on f and disagree on q. -/
theorem residual_law :
    (residual xs f q).2 ≤ (residual xs f q).1 ∧
    ((residual xs f q).2 = (residual xs f q).1 ↔ Determines xs f q) := by
  have h := product_bound xs (fun x => (cell xs (joint f q) x).length)
    (fun x => (cell xs f x).length) (fun x hx =>
      ⟨positive xs (joint f q) x hx, by rw [joint_cell]; apply List.length_filter_le⟩)
  refine ⟨h.2.1, h.2.2.trans ?_⟩
  simp only [joint_cell, List.length_filter_eq_length_iff, decide_eq_true_eq]
  simp [Determines,cell]

/-- An observer obtained by relabeling cannot increase entropy.
    Equality holds precisely when the relabeling is reversible on support. -/
theorem deterministic (g : A → B) :
    mass xs f ≤ mass xs (g ∘ f) ∧
    (mass xs f = mass xs (g ∘ f) ↔ Determines xs (g ∘ f) f) := by
  have h := residual_law xs (g ∘ f) f
  have same : mass xs (joint (g ∘ f) f) = mass xs f := by
    unfold mass
    congr 1
    apply List.map_congr_left
    intro x _
    congr 1
    apply List.filter_congr
    intro y _
    simp [joint]; grind
  simpa only [residual,same] using h

theorem recode (g : A → B) (undo : B → A) (inv : Function.LeftInverse undo g) :
    entropy xs (g ∘ f) = entropy xs f := by
  have h := (deterministic xs f g).2.mpr
    (fun _ _ _ _ e => inv.injective e)
  simp [entropy,h]

-- Exact equality of products of entropy factors, i.e. addition of bits.
theorem chain :
    (entropy xs f).1 * (residual xs f q).1 * (entropy xs (joint f q)).2 =
    (entropy xs f).2 * (residual xs f q).2 * (entropy xs (joint f q)).1 := by
  simp only [entropy,residual]; ac_rfl

/-- Splitting the forgotten history into the requested answer and the
    remaining detail. Joint observations are nested left to right. -/
theorem split_loss :
    (residual xs f q).1 * (residual xs (joint f q) r).1 * (residual xs f (joint q r)).2 =
    (residual xs f q).2 * (residual xs (joint f q) r).2 * (residual xs f (joint q r)).1 := by
  have same : mass xs (joint f (joint q r)) = mass xs (joint (joint f q) r) := by
    unfold mass
    congr 1
    apply List.map_congr_left
    intro x _
    congr 1
    apply List.filter_congr
    intro y _
    simp [joint, and_assoc]
  simp only [residual,same]; ac_rfl

-- The logarithm bridge is parametric in the log-ratio law. In
-- particular take logRatio a b = log₂(a/b) on positive integers.
theorem log_product {L : Type} [Add L] [Zero L] (logRatio : Nat → Nat → L)
    (one : logRatio 1 1 = 0)
    (mul : ∀ a b c d, 0 < a → 0 < b → 0 < c → 0 < d →
      logRatio (a*c) (b*d) = logRatio a b + logRatio c d)
    (rows : List Ω) (a b : Ω → Nat)
    (pos : ∀ x ∈ rows, 0 < a x ∧ 0 < b x) :
    logRatio (rows.map a).prod (rows.map b).prod =
      rows.foldr (fun x tail => logRatio (a x) (b x) + tail) 0 := by
  induction rows with
  | nil => exact one
  | cons x rows ih =>
    obtain ⟨ha,hb⟩ := pos x (by simp)
    have t := fun y hy => pos y (List.mem_cons_of_mem x hy)
    have pa := (product_bound rows a a (fun y hy => ⟨(t y hy).1,Nat.le_refl _⟩)).1
    have pb := (product_bound rows b b (fun y hy => ⟨(t y hy).2,Nat.le_refl _⟩)).1
    simp only [List.map_cons,List.prod_cons,List.foldr_cons]
    rw [mul _ _ _ _ ha hb pa pb, ih t]

theorem conditional_surprisal {L : Type} [Add L] [Zero L] (logRatio : Nat → Nat → L)
    (one : logRatio 1 1 = 0)
    (mul : ∀ a b c d, 0 < a → 0 < b → 0 < c → 0 < d →
      logRatio (a*c) (b*d) = logRatio a b + logRatio c d) :
    logRatio (residual xs f q).1 (residual xs f q).2 =
      xs.foldr (fun x tail =>
        logRatio (cell xs f x).length (cell xs (joint f q) x).length + tail) 0 :=
  log_product logRatio one mul xs _ _
    (fun x hx => ⟨positive xs f x hx,positive xs (joint f q) x hx⟩)

private theorem exchange :
    mass xs (joint (joint f q) r) = mass xs (joint (joint f r) q) := by
    unfold mass
    congr 1
    apply List.map_congr_left
    intro x _
    congr 1
    apply List.filter_congr
    intro y _
    simp [joint]; grind

/-- H(q|f) ≤ H(r|f) + H(q|f,r). After cancelling common positive
    factors, the right side is log₂(mass(f)/mass((f,r),q))/n.
    The bound is strict exactly when (f,q) does not determine r on xs. -/
theorem shortfall :
    mass xs (joint (joint f r) q) ≤ mass xs (joint f q) ∧
    (mass xs (joint (joint f r) q) = mass xs (joint f q) ↔
      Determines xs (joint f q) r) := by
  rw [← exchange]
  exact residual_law xs (joint f q) r

/-- A future query q is recoverable given the old observer f and stored
    extra detail r. Then H(q|f) ≤ H(r|f), with equality precisely when
    the future answer also determines the detail given f. -/
theorem budget (recover : Determines xs (joint f r) q) :
    mass xs (joint f r) ≤ mass xs (joint f q) ∧
    (mass xs (joint f r) = mass xs (joint f q) ↔ Determines xs (joint f q) r) := by
  have h := shortfall xs f q r
  have saved := (residual_law xs (joint f r) q).2.mpr recover
  simp only [residual] at h saved
  rw [saved] at h
  exact h

theorem pair_entropy (x y : Ω) :
    entropy [x,y] f = (4, if f x = f y then 4 else 1) := by
  by_cases h : f x = f y
  · simp [entropy,mass,cell,h]
  · simp [entropy,mass,cell,h,Ne.symm h]

/-- The hypothesis ranges over every pair in the entire input type.
    Agreement on just the pairs in a training sample is insufficient. -/
theorem pair_iff :
    (∀ x y, entropy [x,y] f = entropy [x,y] q) ↔
    (∀ x y, f x = f y ↔ q x = q y) := by
  simp only [pair_entropy, Prod.mk.injEq, true_and]
  constructor
  · intro h x y
    specialize h x y
    split at h <;> split at h <;> simp_all
  · intro h x y; simp [h]

theorem all_samples_iff :
    (∀ ys, entropy ys f = entropy ys q) ↔
    (∀ x y, f x = f y ↔ q x = q y) := by
  constructor
  · exact fun h => (pair_iff f q).mp fun x y => h [x,y]
  · intro same ys
    simp [entropy,mass,cell,same]

/-- Construct the induced bijection only on reachable labels. -/
def ImageOf (view : Ω → A) := {v : A // ∃ x, view x = v}

noncomputable def relabel (f : Ω → A) (q : Ω → B) (a : ImageOf f) : ImageOf q :=
  ⟨q a.property.choose, a.property.choose, rfl⟩

omit [DecidableEq A] [DecidableEq B] in
theorem round_trip (same : ∀ x y, f x = f y ↔ q x = q y) :
    Function.LeftInverse (relabel q f) (relabel f q) := by
  intro a
  apply Subtype.ext
  let b := relabel f q a
  exact ((same b.property.choose a.property.choose).mpr b.property.choose_spec).trans
    a.property.choose_spec

theorem recoverable_iff :
    (∀ ys, (residual ys f q).1 = (residual ys f q).2) ↔
    (∀ x y, f x = f y → q x = q y) := by
  constructor
  · intro h x y
    exact (residual_law [x,y] f q).2.mp (h [x,y]).symm x (by simp) y (by simp)
  · intro h ys
    exact ((residual_law ys f q).2.mpr fun x _ y _ => h x y).symm


/-- Both factors depend on a view only through the pairs of inputs it
    merges. Neither label type need be covered by its view. -/
theorem residual_same {A' : Type} [DecidableEq A'] (f' : Ω → A')
    (same : ∀ x y, f x = f y ↔ f' x = f' y) :
    residual xs f q = residual xs f' q := by
  simp [residual,mass,cell,joint,same]

/-- Re-encoding a view preserves the residual for every question. -/
theorem residual_recode (g : A → C) (undo : C → A) (inv : Function.LeftInverse undo g) :
    residual xs (g ∘ f) q = residual xs f q :=
  residual_same xs (g ∘ f) q f (fun _ _ => ⟨fun h => inv.injective h, congrArg g⟩)

omit [DecidableEq A] [DecidableEq B] in
/-- The part of `canonical_iff` that needs no counting. If T chooses one
    representative per f-class, replacing an input by its representative
    keeps an answer exactly when equal labels force equal answers. -/
theorem safe_iff (t : Ω → Ω) (preserve : ∀ x, f (t x) = f x)
    (canonical : ∀ x y, f x = f y → t x = t y) :
    (∀ x, q (t x) = q x) ↔ ∀ x y, f x = f y → q x = q y :=
  ⟨fun safe x y h => by rw [← safe x, ← safe y, canonical x y h],
   fun r x => r (t x) x (preserve x)⟩

/-- If T chooses one representative per f-class, zero conditional
    entropy under every fair pair characterizes actual rewrite safety.
    Without the canonicalizer hypotheses, recovering an answer from
    a label need not mean that rereading the transformed input works. -/
theorem canonical_iff (t : Ω → Ω) (preserve : ∀ x, f (t x) = f x)
    (canonical : ∀ x y, f x = f y → t x = t y) :
    (∀ x, q (t x) = q x) ↔
    ∀ x y, (residual [x,y] f q).1 = (residual [x,y] f q).2 :=
  (safe_iff f q t preserve canonical).trans
    ⟨fun r x y => (recoverable_iff f q).mpr r [x,y],
     fun h x y => (residual_law [x,y] f q).2.mp (h x y).symm x (by simp) y (by simp)⟩

-- Include the canonical output of each sampled input. This prevents
-- a label observed just once from passing an unsafe replacement.
theorem closed_iff (t : Ω → Ω) (preserve : ∀ x, f (t x) = f x)
    (canonical : ∀ x y, f x = f y → t x = t y) :
    (∀ x ∈ xs, q (t x) = q x) ↔
    let l := residual (xs ++ xs.map t) f q
    l.2 = l.1 := by
  dsimp only
  rw [(residual_law _ f q).2]
  constructor
  · intro safe
    have lifted (x : Ω) (h : x ∈ xs ++ xs.map t) : q (t x) = q x := by
      rcases List.mem_append.mp h with hx | hx
      · exact safe _ hx
      obtain ⟨y,_,rfl⟩ := List.mem_map.mp hx
      rw [canonical (t y) y (preserve y)]
    intro a ha b hb eq
    rw [← lifted a ha, ← lifted b hb, canonical a b eq]
  · intro same x hx
    exact same (t x) (List.mem_append.mpr (.inr (List.mem_map.mpr ⟨x,hx,rfl⟩)))
      x (List.mem_append.mpr (.inl hx)) (preserve x)

omit [DecidableEq A] [DecidableEq B] in
theorem relabel_agrees (same : ∀ x y, f x = f y ↔ q x = q y) (x : Ω) :
    (relabel f q ⟨f x, x, rfl⟩).val = q x :=
  (same _ x).mp (Exists.choose_spec (show ∃ a, f a = f x from ⟨x,rfl⟩))

end Lab.Information
