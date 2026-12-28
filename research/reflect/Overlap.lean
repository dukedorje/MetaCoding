import EntropyReport

/- Empirical information in paired observations. Finite support and
   association are different tests. Never infer an architectural rule
   from a small value or a successful sample join. -/
namespace Lab.Overlap
open Information Lean
variable {Ω A B C : Type} [DecidableEq A] [DecidableEq B] [DecidableEq C]

-- For N rows, this ratio is 2^(N I(a;b|c)). Use the same rows
-- on both sides. A constant context gives ordinary mutual information.
def shared (xs : List Ω) (c : Ω → C) (a : Ω → A) (b : Ω → B) :=
  let before := residual xs c a
  let after := residual xs (joint c b) a
  (before.1 * after.2, before.2 * after.1)

theorem symmetry (xs : List Ω) (c : Ω → C) (a : Ω → A) (b : Ω → B) :
    shared xs c a b = shared xs c b a := by
  have h : mass xs (joint (joint c b) a) = mass xs (joint (joint c a) b) := by
    unfold mass
    congr 1
    apply List.map_congr_left
    intro x _
    congr 1
    apply List.filter_congr
    intro y _
    simp [joint]; grind
  simp [shared,residual,h,Nat.mul_comm]

-- With the retained view s fixed, a proposed extra signal b contributes
-- no further answer information if s already determines b.
theorem redundant (xs : List Ω) (s : Ω → C) (q : Ω → A) (b : Ω → B)
    (hb : Determines xs s b) :
    residual xs (joint s b) q = residual xs s q := by
  apply Prod.ext
  · exact (residual_law xs s b).2.mpr hb
  · unfold residual
    simp only
    unfold mass
    congr 1
    apply List.map_congr_left
    intro x hx
    congr 1
    apply List.filter_congr
    intro y hy
    have := hb x hx y hy
    simp [joint]; grind

-- If the full observation suffices, removing b is safe for q on this
-- support exactly when its conditional information about q is zero.
theorem drop_iff (xs : List Ω) (s : Ω → C) (q : Ω → A) (b : Ω → B)
    (full : Determines xs (joint s b) q) :
    (shared xs s q b).1 = (shared xs s q b).2 ↔ Determines xs s q := by
  have h := (residual_law xs (joint s b) q).2.mpr full
  unfold shared
  simp only [h]
  constructor
  · intro eq
    exact (residual_law xs s q).2.mp (Nat.mul_right_cancel (mass_pos xs (joint s b)) eq.symm)
  · intro det
    rw [(residual_law xs s q).2.mpr det]

-- Support of projections (c,a) and (c,b) joined on c. Only the set of
-- triples is at stake here, not frequencies, IDs or answers.
omit [DecidableEq A] [DecidableEq B] [DecidableEq C] in
def closes (xs : List Ω) (c : Ω → C) (a : Ω → A) (b : Ω → B) :=
  ∀ x ∈ xs, ∀ y ∈ xs, c x = c y →
    ∃ z ∈ xs, c z = c x ∧ a z = a x ∧ b z = b y

omit [DecidableEq A] [DecidableEq B] [DecidableEq C] in
theorem key_closes (xs : List Ω) (c : Ω → C) (a : Ω → A) (b : Ω → B)
    (h : Determines xs c a) : closes xs c a b := by
  intro x hx y hy same
  exact ⟨y,hy,same.symm,(h x hx y hy same).symm,rfl⟩

-- If all recombinations within context occur, anything independently
-- recoverable from EACH side must already follow from context alone.
-- This uses support only. It does not assume independent frequencies.
omit [DecidableEq A] [DecidableEq B] [DecidableEq C] in
theorem common_iff {D : Type} (xs : List Ω) (c : Ω → C)
    (a : Ω → A) (b : Ω → B) (q : Ω → D) (complete : closes xs c a b) :
    (Determines xs (joint c a) q ∧ Determines xs (joint c b) q) ↔
      Determines xs c q := by
  constructor
  · rintro ⟨ha,hb⟩ x hx y hy h
    obtain ⟨z,hz,hc,haz,hbz⟩ := complete x hx y hy h
    exact (ha x hx z hz (Prod.ext hc.symm haz.symm)).trans
      (hb z hz y hy (Prod.ext (hc.trans h) hbz))
  · intro h
    exact ⟨fun x hx y hy e => h x hx y hy (congrArg Prod.fst e),
      fun x hx y hy e => h x hx y hy (congrArg Prod.fst e)⟩

-- Conditional independence in counts. Include crossed cells of count
-- zero. A product of two positive margins cannot equal a zero cell.
def crossed (xs : List Ω) (c : Ω → C) (a : Ω → A) (b : Ω → B) (x y : Ω) :=
  xs.filter fun z => decide (c z = c x ∧ a z = a x ∧ b z = b y)

theorem factorization_closes (xs : List Ω) (c : Ω → C) (a : Ω → A) (b : Ω → B)
    (h : ∀ x ∈ xs, ∀ y ∈ xs, c x = c y →
      (cell xs (joint c a) x).length * (cell xs (joint c b) y).length =
        (cell xs c x).length * (crossed xs c a b x y).length) :
    closes xs c a b := by
  intro x hx y hy same
  have p := Nat.mul_pos (positive xs (joint c a) x hx) (positive xs (joint c b) y hy)
  rw [h x hx y hy same] at p
  have ne : crossed xs c a b x y ≠ [] := by
    intro e
    simp [e] at p
  obtain ⟨z,hz⟩ := List.exists_mem_of_ne_nil _ ne
  exact ⟨z,by simpa [crossed] using hz⟩

-- A common context can explain ALL of the measured association.
theorem copy_control :
    shared [false,true] (fun _ => ()) id id = (4,1) ∧
    shared [false,true] id id id = (1,1) := by decide

-- A joint decision can depend on two bits while each in isolation
-- gives exactly zero information about the decision.
def square := [(false,false),(false,true),(true,false),(true,true)]
def parity (p : Bool × Bool) := xor p.1 p.2

theorem interaction_control :
    let plain := fun _ : Bool × Bool => ()
    shared square plain parity Prod.fst = (256,256) ∧
    shared square plain parity Prod.snd = (256,256) ∧
    shared square Prod.fst parity Prod.snd = (16,1) ∧
    residual square id parity = (1,1) := by decide


-- One row is a single aligned event, not a Cartesian product of traces.
structure Row where
  id : String
  context : String
  left : String
  right : String
  answer : String
  deriving FromJson

open Row

private def key (x : Row) := (x.context,x.left,x.right)

private def gap {S : Type} [DecidableEq S]
    (xs : List Row) (view : Row → S) (target : Row → String) : Json := Id.run do
  let m := EntropyReport.measure xs.length (residual xs view target)
  let mut witness : Option (String × String) := none
  let mut matched := 0
  for (x,i) in xs.zipIdx do
    for y in xs.drop (i+1) do
      if view x = view y then
        matched := matched+1
        if target x != target y && witness.isNone then witness := some (x.id,y.id)
  let status := if matched == 0 then "no-matched-pairs"
    else if witness.isSome then "conflict" else "agrees-on-matches"
  return Json.mkObj [("matchingPairs",toJson matched),("conflict",toJson witness),
    ("status",toJson status)] |>.mergeObj m

private def joinTest (xs : List Row) : Json := Id.run do
  let triples := (xs.map key).eraseDups
  let mut combinations := 0
  let mut missing := Json.null
  let mut bothVary := 0
  let mut leftChanges := 0
  let mut rightChanges := 0
  for c in (xs.map context).eraseDups do
    let block := xs.filter (·.context == c)
    let a := (block.map left).eraseDups
    let b := (block.map right).eraseDups
    if a.length > 1 && b.length > 1 then bothVary := bothVary + 1
    combinations := combinations + a.length*b.length
    -- Number of distinct alternative labels beyond the first per key.
    let actual := (block.map key).eraseDups.length
    leftChanges := leftChanges + (actual - b.length)
    rightChanges := rightChanges + (actual - a.length)
    if missing == Json.null && actual < a.length*b.length then
      for x in block do
        for y in block do
          if missing == Json.null && !triples.contains (c,x.left,y.right) then
            missing := Json.mkObj [("context",toJson c),("left",toJson x.left),
              ("right",toJson y.right),("from",toJson [x.id,y.id])]
  return Json.mkObj [("observedTriples",toJson triples.length),
    ("joinedTriples",toJson combinations),("missingExample",missing),
    ("extraLeftLabels",toJson leftChanges),("extraRightLabels",toJson rightChanges),
    ("contextsWhereBothVary",toJson bothVary)]

def report (xs : List Row) : Except String Json := do
  let n := xs.length
  if n == 0 || n > 128 then throw "use 1..128 aligned observations"
  if (xs.map Row.id).eraseDups.length != n then throw "duplicate observation id"
  for row in xs do
    for s in [row.id,row.context,row.left,row.right,row.answer] do
      if s.trimAscii.isEmpty then throw "empty observation label"
  let info := fun (r : Nat × Nat) => EntropyReport.measure n r
  let c := Row.context
  let a := Row.left
  let b := Row.right
  let q := Row.answer
  let constant := fun _ : Row => ()
  return Json.mkObj [
    ("rows",toJson n),("contexts",toJson (xs.map c).eraseDups.length),
    ("left",info (entropy xs a)), ("right",info (entropy xs b)),
    ("leftGivenContext",info (residual xs c a)),
    ("rightGivenContext",info (residual xs c b)),
    ("shared",info (shared xs constant a b)),
    ("sharedGivenContext",info (shared xs c a b)),
    ("leftGivenContextAndRight",gap xs (joint c b) a),
    ("rightGivenContextAndLeft",gap xs (joint c a) b),
    ("answerGivenContext",gap xs c q),
    ("answerGivenContextAndLeft",gap xs (joint c a) q),
    ("answerGivenContextAndRight",gap xs (joint c b) q),
    ("answerGivenAll",gap xs key q),
    ("leftContribution",info (shared xs (joint c b) q a)),
    ("rightContribution",info (shared xs (joint c a) q b)),
    ("joinOnContext",joinTest xs)]

end Lab.Overlap
