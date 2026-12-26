import Composition

/- Signed balances may become negative. A shortage starts at the first
   strictly negative balance, so zero is safe. Step numbers start at one. -/
namespace Lab.History

structure Profile where
  len : Nat
  total : Int
  /-- Positive magnitudes of strict record lows, paired with step numbers. -/
  records : List (Nat × Nat)
  deriving Repr, DecidableEq

-- Independent reference traversal, with an actual signed opening balance.
def replay : List Op → Int → Nat → Option Nat
  | [], _, _ => none
  | op :: ops, balance, i =>
    let next := balance + delta op
    if next < 0 then some (i+1) else replay ops next (i+1)

def first (ops : List Op) (x : Nat) := replay ops x 0

-- Scan once, ignoring ties because we want the earliest step.
def scan : List Op → Int → Int → Nat → List (Nat × Nat)
  | [], _, _, _ => []
  | op :: ops, balance, low, i =>
    let next := balance + delta op
    let rest := scan ops next (min low next) (i+1)
    if next < low then ((-next).toNat, i+1) :: rest else rest

def summarize (ops : List Op) : Profile :=
  ⟨ops.length, (ledger ops).total, scan ops 0 0 0⟩

def lookup (x : Nat) : List (Nat × Nat) → Option Nat
  | [] => none
  | (d, i) :: rs => if x < d then some i else lookup x rs

def query (p : Profile) (x : Nat) := lookup x p.records

private theorem scan_lookup (ops : List Op) (bal lo : Int) (i x : Nat)
    (h : 0 ≤ x + lo) :
    lookup x (scan ops bal lo i) = replay ops (x + bal) i := by
  induction ops generalizing bal lo i with
  | nil => rfl
  | cons op ops ih =>
    simp only [scan, replay, Int.add_assoc]
    split
    · rw [lookup]
      split
      · rw [ite_eq_left (by omega)]
      · rw [ite_eq_right (by omega)]
        exact ih _ _ _ (by omega)
    · rw [ite_eq_right (by omega)]
      exact ih _ _ _ (by omega)

theorem query_correct (ops : List Op) (x : Nat) :
    query (summarize ops) x = first ops x := by
  simpa [query, summarize, first] using scan_lookup ops 0 0 0 x (by omega)

private def lastLow (lo : Int) : List (Nat × Nat) → Int
  | [] => lo
  | (d, _) :: rs => lastLow (-(d : Int)) rs

private theorem nonpositive (ops : List Op) : (ledger ops).low ≤ 0 := by
  rw [ledger_eq]; simp [Summary.toLedger]

private theorem lastLow_scan (ops : List Op) (bal lo : Int) (i : Nat)
    (hl : lo ≤ 0) (hb : lo ≤ bal) :
    lastLow lo (scan ops bal lo i) = min lo (bal + (ledger ops).low) := by
  induction ops generalizing bal lo i with
  | nil => simp [lastLow, scan, ledger]; omega
  | cons op ops ih =>
    have hlo := nonpositive ops
    simp only [scan, ledger]
    have step := ih (bal + delta op) (min lo (bal + delta op)) (i+1) (by omega) (by omega)
    split
    · rw [lastLow, show -((-(bal + delta op)).toNat : Int) = min lo (bal + delta op) by omega,
          step]
      omega
    · conv => lhs; arg 1; rw [show lo = min lo (bal + delta op) by omega]
      rw [step]
      omega

-- The first block can only hide records of the second block. Shift
-- the retained balances by its total and the positions by its length.
private def shift (offset floor : Int) (len : Nat) : List (Nat × Nat) → List (Nat × Nat)
  | [] => []
  | (d,i) :: rs =>
    let rest := shift offset floor len rs
    if offset - d < floor then ((d - offset).toNat, len+i) :: rest else rest

def combine (a b : Profile) : Profile :=
  ⟨a.len + b.len, a.total + b.total,
    a.records ++ shift a.total (lastLow 0 a.records) a.len b.records⟩

private theorem scan_shift (ops : List Op) (bal lo offset floor : Int) (i len : Nat)
    (hl : lo ≤ 0) :
    scan ops (offset + bal) (min floor (offset + lo)) (len+i) =
      shift offset floor len (scan ops bal lo i) := by
  induction ops generalizing bal lo i with
  | nil => rfl
  | cons op ops ih =>
    simp only [scan, Int.add_assoc, Nat.add_assoc]
    rw [show min (min floor (offset + lo)) (offset + (bal + delta op)) =
            min floor (offset + min lo (bal + delta op)) by omega, ih _ _ _ (by omega)]
    by_cases h : bal + delta op < lo
    · rw [ite_eq_left h, shift]
      split <;> split <;> first | rfl | omega | congr 3 <;> omega
    · rw [ite_eq_right h, ite_eq_right (by omega)]

private theorem scan_append (a b : List Op) (bal lo : Int) (i : Nat) (hb : lo ≤ bal) :
    scan (a ++ b) bal lo i = scan a bal lo i ++
      scan b (bal + (ledger a).total) (min lo (bal + (ledger a).low)) (i + a.length) := by
  induction a generalizing bal lo i with
  | nil => simp [ledger, scan, Int.min_eq_left hb]
  | cons op ops ih =>
    have hlo := nonpositive ops
    simp only [List.cons_append, scan, ledger, List.length_cons]
    rw [ih _ _ _ (by omega), Int.add_assoc,
      show min (min lo (bal + delta op)) (bal + delta op + (ledger ops).low) =
        min lo (bal + min 0 (delta op + (ledger ops).low)) by omega,
      show i + 1 + ops.length = i + (ops.length + 1) by omega]
    split <;> rfl

theorem summarize_append (a b : List Op) :
    summarize (a ++ b) = combine (summarize a) (summarize b) := by
  have low : (ledger a).low ≤ 0 := by rw [ledger_eq]; simp [Summary.toLedger]
  have total : (ledger a).low ≤ (ledger a).total := by
    rw [ledger_eq]; simp [Summary.toLedger]; omega
  have aux := scan_shift b 0 0 (ledger a).total (ledger a).low 0 a.length (by omega)
  simp only [Int.add_zero, Nat.add_zero, Int.min_eq_left total] at aux
  simp only [summarize, combine, List.length_append, ledger_append, Ledger.combine,
    lastLow_scan a 0 0 0 (by omega) (by omega), scan_append a b 0 0 0 (by omega),
    Int.zero_add, Nat.zero_add, Int.min_eq_right low, aux]


private theorem later (ops : List Op) (bal : Int) (i j : Nat)
    (h : replay ops bal i = some j) : i < j := by
  induction ops generalizing bal i with
  | nil => contradiction
  | cons op ops ih =>
    rw [replay] at h
    split at h
    · cases h; omega
    · have := ih _ _ h
      omega

private theorem scan_witness (ops : List Op) (bal lo : Int) (i d j : Nat)
    (hl : lo ≤ 0) (h : (d,j) ∈ scan ops bal lo i) :
    -(d : Int) < lo ∧ replay ops (↑(d - 1) + bal) i = some j ∧
      replay ops (d + bal) i ≠ some j := by
  induction ops generalizing bal lo i with
  | nil => contradiction
  | cons op ops ih =>
    have step := ih (bal + delta op) (min lo (bal + delta op)) (i+1) (by omega)
    simp only [replay, Int.add_assoc]
    have tail (ht : (d,j) ∈ scan ops (bal + delta op) (min lo (bal + delta op)) (i+1)) :
        -(d : Int) < lo ∧
        (if ↑(d - 1) + (bal + delta op) < 0 then some (i+1)
         else replay ops (↑(d - 1) + (bal + delta op)) (i+1)) = some j ∧
        (if d + (bal + delta op) < 0 then some (i+1)
         else replay ops (d + (bal + delta op)) (i+1)) ≠ some j := by
      obtain ⟨lt,yes,no⟩ := step ht
      rw [ite_eq_right (by omega), ite_eq_right (by omega)]
      exact ⟨by omega,yes,no⟩
    rw [scan] at h
    split at h
    · rcases List.mem_cons.mp h with h | h
      · cases h
        rw [ite_eq_left (by omega), ite_eq_right (by omega)]
        exact ⟨by omega, rfl, fun he => Nat.lt_irrefl _ (later _ _ _ _ he)⟩
      · exact tail h
    · exact tail h

/-- Every retained pair names an observable change at adjacent openings. -/
theorem record_witness (ops : List Op) (d j : Nat)
    (h : (d,j) ∈ (summarize ops).records) :
    0 < d ∧ first ops (d-1) = some j ∧ first ops d ≠ some j := by
  obtain ⟨lt,yes,no⟩ := scan_witness ops 0 0 0 d j (by omega) h
  exact ⟨by omega, by simpa [first] using yes, by simpa [first] using no⟩

private theorem required (table : List (Nat × Nat)) (d j : Nat)
    (pos : 0 < d) (yes : lookup (d-1) table = some j) (no : lookup d table ≠ some j) :
    (d,j) ∈ table := by
  induction table with
  | nil => contradiction
  | cons head rest ih =>
    obtain ⟨k,t⟩ := head
    rw [lookup] at yes no
    split at yes
    · split at no
      · contradiction
      · cases yes
        exact List.mem_cons.mpr (.inl (by congr; omega))
    · rw [ite_eq_right (by omega)] at no
      exact List.mem_cons.mpr (.inr (ih yes no))

/-- Even an unordered table using the same lookup rule must include that
    pair. This does not lower-bound encodings using another decoder. -/
theorem records_necessary (ops : List Op) (table : List (Nat × Nat))
    (correct : ∀ x, lookup x table = first ops x) :
    (summarize ops).records ⊆ table := by
  rintro ⟨d,j⟩ h
  obtain ⟨pos,yes,no⟩ := record_witness ops d j h
  rw [← correct] at yes no
  exact required table d j pos yes no

private theorem ordered (ops : List Op) (bal lo : Int) (i : Nat) (hl : lo ≤ 0) :
    (scan ops bal lo i).Pairwise (fun a b => a.1 < b.1) := by
  induction ops generalizing bal lo i with
  | nil => exact .nil
  | cons op ops ih =>
    have orderedTail := ih (bal + delta op) (min lo (bal + delta op)) (i+1) (by omega)
    rw [scan]
    split
    · refine List.pairwise_cons.mpr ⟨?_,orderedTail⟩
      rintro ⟨d,j⟩ h
      have := (scan_witness ops (bal + delta op) (min lo (bal + delta op))
        (i+1) d j (by omega) h).1
      dsimp
      omega
    · exact orderedTail

private theorem records_ext (a b : List Op)
    (ab : (summarize a).records ⊆ (summarize b).records)
    (ba : (summarize b).records ⊆ (summarize a).records) :
    (summarize a).records = (summarize b).records := by
  have ord (ops : List Op) :
      (summarize ops).records.Pairwise (fun x y => x.1 < y.1) :=
    ordered ops 0 0 0 (by omega)
  have unique (ops : List Op) : (summarize ops).records.Nodup :=
    (ord ops).imp (by intro x y lt eq; subst y; omega)
  apply List.Perm.eq_of_pairwise (fun _ _ _ _ lt gt => by omega) (ord a) (ord b)
  exact (List.perm_ext_iff_of_nodup (unique a) (unique b)).mpr fun _ => ⟨@ab _, @ba _⟩

/-- The ordered table alone captures exactly the distinctions available
    from the completed history, with no further transactions. -/
theorem records_eq_iff (a b : List Op) :
    (summarize a).records = (summarize b).records ↔ ∀ x, first a x = first b x := by
  constructor
  · intro h x
    rw [← query_correct, ← query_correct, query, query, h]
  · intro h
    have ab := records_necessary a (summarize b).records
      (fun x => (query_correct b x).trans (h x).symm)
    have ba := records_necessary b (summarize a).records
      (fun x => (query_correct a x).trans (h x))
    exact records_ext a b ab ba

private def probes (ops : List Op) :=
  (summarize ops).records.flatMap fun r => [r.1 - 1, r.1]

private theorem records_subset (a b : List Op)
    (h : ∀ x ∈ probes a, first a x = first b x) :
    (summarize a).records ⊆ (summarize b).records := by
  rintro ⟨d,j⟩ hmem
  obtain ⟨pos,yes,no⟩ := record_witness a d j hmem
  have below := h (d-1) (List.mem_flatMap.mpr ⟨(d,j),hmem,by simp⟩)
  have atD := h d (List.mem_flatMap.mpr ⟨(d,j),hmem,by simp⟩)
  rw [below, ← query_correct] at yes
  rw [atD, ← query_correct] at no
  exact required _ _ _ pos yes no

/-- Test adjacent openings at every change on either side. -/
def closedWitness (a b : List Op) : Option Nat :=
  (probes a ++ probes b).find? fun x => first a x != first b x

theorem closedWitness_sound (a b : List Op) (x : Nat)
    (h : closedWitness a b = some x) : first a x ≠ first b x := by
  unfold closedWitness at h
  simpa using List.find?_some h

theorem closedWitness_none_iff (a b : List Op) :
    closedWitness a b = none ↔ ∀ x, first a x = first b x := by
  simp [closedWitness, List.find?_eq_none]
  constructor
  · intro h
    apply (records_eq_iff a b).mp
    exact records_ext a b (records_subset a b h.1)
      (records_subset b a fun x hx => (h.2 x hx).symm)
  · exact fun h => ⟨fun x _ => h x, fun x _ => h x⟩

-- If the opening covers the entire block, one more withdrawal reveals
-- either the next step number or a lower bound on the closing balance.
private theorem replay_withdraw (ops : List Op) (bal : Int) (i n : Nat)
    (h : 0 ≤ bal + (ledger ops).low) :
    replay (ops ++ [.sub n]) bal i =
      if bal + (ledger ops).total < n then some (i + ops.length + 1) else none := by
  induction ops generalizing bal i with
  | nil =>
    change (if bal + -(n : Int) < 0 then some (i + 1) else none) =
      if bal + 0 < n then some (i + 1) else none
    rw [Int.add_zero]
    by_cases h : bal < n
    · rw [ite_eq_left (by omega), ite_eq_left h]
    · rw [ite_eq_right (by omega), ite_eq_right h]
  | cons op ops ih =>
    simp only [ledger] at h
    have := nonpositive ops
    rw [List.cons_append, replay, ite_eq_right (by omega), ih _ _ (by omega)]
    simp only [ledger, List.length_cons, Int.add_assoc]
    rw [show i + 1 + ops.length = i + (ops.length + 1) by omega]
    rfl

/-- One more withdrawal exposes length and total, assuming the opening
    covers both histories. Exceed the smaller closing balance by one. -/
def closingProbe (a b : List Op) (x : Nat) :=
  ((x : Int) + min (ledger a).total (ledger b).total).toNat + 1

theorem closingProbe_iff (a b : List Op) (x : Nat)
    (ha : (Lab.summarize a).debit ≤ x) (hb : (Lab.summarize b).debit ≤ x) :
    first (a ++ [.sub (closingProbe a b x)]) x =
      first (b ++ [.sub (closingProbe a b x)]) x ↔
      a.length = b.length ∧ (ledger a).total = (ledger b).total := by
  have enough (ops : List Op) (h : (Lab.summarize ops).debit ≤ x) :
      0 ≤ (x : Int) + (ledger ops).low ∧ 0 ≤ (x : Int) + (ledger ops).total := by
    rw [ledger_eq]
    simp [Summary.toLedger]
    omega
  obtain ⟨la,ta⟩ := enough a ha
  obtain ⟨lb,tb⟩ := enough b hb
  unfold first closingProbe
  rw [replay_withdraw _ _ _ _ la, replay_withdraw _ _ _ _ lb]
  split <;> split <;> simp <;> omega

/-- Agreement on every opening and every continuation is exactly equality
    of profiles. No further history can be forgotten by a summary that
    answers these questions and supports appending future transactions. -/
theorem profile_eq_iff (a b : List Op) :
    summarize a = summarize b ↔
      ∀ (tail : List Op) (x : Nat), first (a ++ tail) x = first (b ++ tail) x := by
  constructor
  · intro eq tail x
    rw [← query_correct, ← query_correct, summarize_append, summarize_append, eq]
  · intro h
    have records := (records_eq_iff a b).mpr (by simpa using h [])
    let x := max (Lab.summarize a).debit (Lab.summarize b).debit
    obtain ⟨len,total⟩ :=
      (closingProbe_iff a b x (Nat.le_max_left _ _) (Nat.le_max_right _ _)).mp (h _ _)
    simp only [summarize, len, total] at records ⊢
    rw [records]

end Lab.History
