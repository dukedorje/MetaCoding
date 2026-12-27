import Transform.History
import Lean.Data.Json

open Transform

/- An empty register machine. Candidates see two numbers, not their semantic
   names. Scoring uses signed replay, never a target register or table. -/
namespace Lab.Synthesis
open Lean

abbrev Rows := List (Nat × Nat)

inductive Cmp where
  | lt | le | gt | ge
  deriving DecidableEq, Repr, ToJson

def Cmp.test : Cmp → Int → Int → Bool
  | .lt, a, b => a < b
  | .le, a, b => a ≤ b
  | .gt, a, b => a > b
  | .ge, a, b => a ≥ b

inductive Source where
  | old | next | zero
  deriving DecidableEq, Repr, ToJson

def Source.eval : Source → Int → Int → Int
  | .old, s, _ => s
  | .next, _, n => n
  | .zero, _, _ => 0

structure Update where
  guard : Cmp
  yes : Source
  no : Source
  deriving DecidableEq, Repr, ToJson

def sources := [Source.old, .next, .zero]
def comparisons := [Cmp.lt, .le, .gt, .ge]

def updates := comparisons.flatMap fun cmp =>
  sources.flatMap fun a => sources.map fun b => Update.mk cmp a b

/-- Start at zero. One branch appends a candidate row. Both branches
    independently select the next value stored in the auxiliary register. -/
def run (u : Update) : List Op → Int → Int → Nat → Rows
  | [], _, _, _ => []
  | op :: ops, bal, s, i =>
    let n := bal + delta op
    if u.guard.test n s then
      ((-n).toNat,i+1) :: run u ops n (u.yes.eval s n) (i+1)
    else run u ops n (u.no.eval s n) (i+1)

def build (u : Update) (ops : List Op) : History.Profile :=
  ⟨ops.length, (ops.map delta).sum, run u ops 0 0 0⟩

-- The right block has local row coordinates. Learn how to place them
-- relative to the left block, and which to include.
inductive Deficit where
  | localOnly | plus | flip | minus
  deriving DecidableEq, Repr, ToJson

def Deficit.eval : Deficit → Int → Int → Int
  | .localOnly, d, _ => d
  | .plus, d, t => d + t
  | .flip, d, t => t - d
  | .minus, d, t => d - t

inductive Position where
  | localOnly | left | flip | minus | plus
  deriving DecidableEq, Repr, ToJson

def Position.eval : Position → Nat → Nat → Nat
  | .localOnly, j, _ => j
  | .left, _, k => k
  | .flip, j, k => k - j
  | .minus, j, k => j - k
  | .plus, j, k => k + j

inductive Anchor where
  | zero | total | last
  deriving DecidableEq, Repr, ToJson

def Anchor.eval : Anchor → History.Profile → Int
  | .zero, _ => 0
  | .total, p => p.total
  | .last, p => History.lastLow 0 p.records

structure Merge where
  deficit : Deficit
  position : Position
  anchor : Anchor
  guard : Cmp
  deriving DecidableEq, Repr, ToJson

def merges := [Deficit.localOnly,.plus,.flip,.minus].flatMap fun d =>
  [Position.localOnly,.left,.flip,.minus,.plus].flatMap fun j =>
    [Anchor.zero,.total,.last].flatMap fun a =>
      comparisons.map fun g => Merge.mk d j a g

def place (m : Merge) (total s : Int) (len : Nat) : Rows → Rows
  | [] => []
  | (d,j) :: rs =>
    let t := m.deficit.eval d total
    let tail := place m total s len rs
    if m.guard.test (-t) s then (t.toNat, m.position.eval j len) :: tail else tail

def append (m : Merge) (a b : History.Profile) : History.Profile :=
  ⟨a.len + b.len, a.total + b.total,
    a.records ++ place m a.total (m.anchor.eval a) a.len b.records⟩

def training : List (List Op) :=
  [[.sub 2, .add 1, .sub 1, .sub 1],
   [.add 2, .sub 1, .sub 3],
   [.sub 1, .sub 1, .add 2, .sub 1]]

def openings := [0,1,2,3,4]

structure Task where
  expected : List (Option Nat)
  a : History.Profile
  b : History.Profile

def answers (ops : List Op) := openings.map (History.first ops)

def tasks (u : Update) := training.flatMap fun ops =>
  (List.range (ops.length + 1)).map fun k =>
    Task.mk (answers ops) (build u (ops.take k)) (build u (ops.drop k))

def fits (profile : History.Profile) (expected : List (Option Nat)) :=
  openings.map (History.query profile) == expected

def score {α : Type} (tests : List α)
    (evaluate : α → History.Profile) (target : α → List (Option Nat)) : Option Nat := do
  let mut cost := 0
  for t in tests do
    let p := evaluate t
    if !fits p (target t) then return ← none
    cost := cost + p.records.length
  return cost

def updateScore (u : Update) := score training (build u) answers

def mergeScore (cases : List Task) (m : Merge) :=
  score cases (fun t => append m t.a t.b) Task.expected

def rank {α : Type} (xs : List α) (f : α → Option Nat) :=
  xs.filterMap fun x => (f x).map fun n => (x,n)

def best {α : Type} : List (α × Nat) → Option (α × Nat)
  | [] => none
  | x :: xs =>
    match best xs with
    | none => some x
    | some y => some (if x.2 ≤ y.2 then x else y)

def learnedUpdate := best (rank updates updateScore)
def learnedMerge (u : Update) := best (rank merges (mergeScore (tasks u)))

def learned : Option (Update × Merge) := do
  let (u,_) ← learnedUpdate
  let (m,_) ← learnedMerge u
  return (u,m)

private def selectedUpdate : Update := ⟨.lt,.next,.old⟩
private def selectedMerge : Merge := ⟨.minus,.plus,.last,.lt⟩

set_option maxHeartbeats 2000000 in
theorem selection : learned = some (selectedUpdate,selectedMerge) := by rfl


-- Until the first shortage, every source for the register is safe for
-- this opening. A new negative balance must lie below that register.
private theorem safe (v : Source) (s n : Int) (x : Nat)
    (hs : 0 ≤ x + s) (hn : 0 ≤ x + n) : 0 ≤ x + v.eval s n := by
  cases v <;> simp only [Source.eval] <;> omega

private theorem lookup_run (u : Update) (h : u.guard = .lt ∨ u.guard = .le)
    (ops : List Op) (bal s : Int) (i x : Nat) (hs : 0 ≤ x + s) :
    History.lookup x (run u ops bal s i) = History.replay ops (x + bal) i := by
  induction ops generalizing bal s i with
  | nil => rfl
  | cons op ops ih =>
    rw [run, History.replay, Int.add_assoc]
    by_cases neg : x + (bal + delta op) < 0
    · have fires : u.guard.test (bal + delta op) s = true := by
        rcases h with h | h <;> simp only [h, Cmp.test, decide_eq_true_eq] <;> omega
      rw [ite_eq_left fires, History.lookup, ite_eq_left (by omega), ite_eq_left neg]
    · rw [ite_eq_right neg]
      split
      · rw [History.lookup, ite_eq_right (by omega)]
        exact ih _ _ _ (safe _ _ _ _ hs (by omega))
      · exact ih _ _ _ (safe _ _ _ _ hs (by omega))

/-- Exactly the two downward guards survive, independently of both
    assignments. This is an exhaustive computation over the grammar. -/
theorem fits_iff (u : Update) :
    (updateScore u).isSome = true ↔ u.guard = .lt ∨ u.guard = .le := by
  obtain ⟨g,y,n⟩ := u
  cases g <;> cases y <;> cases n <;> decide

/-- Even an oracle over *all* completed histories and openings cannot
    distinguish the 18 survivors by their first-shortage answers. -/
theorem all_fits_correct (u : Update) (h : (updateScore u).isSome = true)
    (ops : List Op) (x : Nat) :
    History.query (build u ops) x = History.first ops x := by
  simpa [History.query, build, History.first] using
    lookup_run u ((fits_iff u).mp h) ops 0 0 0 x (by omega)

/-- Only the cost criterion singles out the running-minimum update. -/
theorem uniquely_cheapest :
    (rank updates updateScore).filter (fun p => p.2 ≤ 5) = [(⟨.lt,.next,.old⟩,5)] := by
  rfl

private theorem run_scan (ops : List Op) (bal s : Int) (i : Nat) :
    run selectedUpdate ops bal s i = History.scan ops bal s i := by
  induction ops generalizing bal s i with
  | nil => rfl
  | cons op ops ih =>
    simp only [selectedUpdate, run, History.scan, Cmp.test, decide_eq_true_eq,
      Source.eval] at *
    split
    · rename_i h; rw [Int.min_eq_right (by omega), ih]
    · rename_i h; rw [Int.min_eq_left (by omega), ih]

private theorem agree (ops : List Op) :
    build selectedUpdate ops = History.summarize ops := by
  have total : (ops.map delta).sum = (ledger ops).total := by
    induction ops with
    | nil => rfl
    | cons op ops ih => simp [ledger, ih]
  rw [build, History.summarize, total, run_scan]

private theorem place_shift (total s : Int) (len : Nat) (rs : Rows) :
    place selectedMerge total s len rs = History.shift total s len rs := by
  induction rs with
  | nil => rfl
  | cons p rs ih =>
    obtain ⟨d,j⟩ := p
    rw [place, History.shift, ih]
    simp only [selectedMerge, Deficit.eval, Position.eval, Cmp.test,
      decide_eq_true_eq, show -((d : Int) - total) = total - d by omega]

private theorem append_eq (a b : History.Profile) :
    append selectedMerge a b = History.combine a b := by
  rw [append, History.combine, place_shift]
  rfl

/-- Every split produces the same profile as running the learned scan
    on the entire input, exactly equal to the established profile. -/
theorem append_correct (a b : List Op) :
    learned.map (fun (u,m) => append m (build u a) (build u b)) =
      some (History.summarize (a ++ b)) := by
  rw [selection]
  simp only [Option.map_some, append_eq, agree, History.summarize_append]

theorem lookup_correct (ops : List Op) (x : Nat) :
    learned.map (fun (u,_) => History.query (build u ops) x) =
      some (History.first ops x) := by
  rw [selection]
  simp only [Option.map_some, agree, History.query_correct]

theorem append_law (a b : List Op) :
    learned.map (fun (u,m) => append m (build u a) (build u b)) =
      learned.map (fun (u,_) => build u (a ++ b)) := by
  rw [append_correct, selection]
  simp only [Option.map_some, agree]

theorem split_lookup (a b : List Op) (x : Nat) :
    learned.map (fun (u,m) => History.query (append m (build u a) (build u b)) x) =
      some (History.first (a ++ b) x) := by
  simpa [Function.comp_def, History.query_correct] using
    congrArg (Option.map (fun p => History.query p x)) (append_correct a b)


/-- Return all survivors and scores so alternative policies remain visible.
    Length and total are supplied fields, outside the cost being minimized. -/
private def stage {α : Type} [ToJson α] (all : List α)
    (scored : List (α × Nat)) : Json := Id.run do
  let top := best scored
  return Json.mkObj [
    ("candidates",toJson all.length),
    ("fits",toJson scored.length),
    ("survivors",toJson scored),
    ("winner",toJson (top.map Prod.fst)),
    ("rows",toJson (top.map Prod.snd)),
    ("tied",toJson (scored.filter fun p => top.map Prod.snd == some p.2).length)]

def report : Json := Id.run do
  let scored := rank updates updateScore
  let some (u,_) := best scored | return Json.mkObj [("error","no update")]
  let ts := tasks u
  let mergeFits := rank merges (mergeScore ts)
  let some (m,_) := mergeFits.head? | return Json.mkObj [("error","no merge")]
  let a := build u [.sub 1]
  let b := build u [.add 1]
  let left := append m (append m a b) a
  let right := append m a (append m b a)
  return Json.mkObj [
    ("firstFitGrouping",Json.mkObj [("blocks",toJson ([[-1],[1],[-1]] : List (List Int))),
      ("rule",toJson m), ("left",toJson left.records), ("right",toJson right.records)]),
    ("training",toJson (training.map fun ops => ops.map delta)),
    ("openings",toJson openings), ("splits",toJson ts.length),
    ("update", stage updates scored), ("merge", stage merges mergeFits)]

private def visited (x : Nat) : Rows → Nat
  | [] => 0
  | (d,_) :: rs => if x < d then 1 else 1 + visited x rs

def check (ops : List Op) (split x : Nat) : Except String Json := do
  if split > ops.length then throw "split beyond history length"
  let some (u,m) := learned | throw "no update and merge fit the training observations"
  let a := build u (ops.take split)
  let b := build u (ops.drop split)
  let joined := append m a b
  let answer := History.query joined x
  unless decide (joined = build u ops) do throw "learned append disagrees with learned scan"
  unless decide (joined = History.summarize ops) do throw "profile mismatch"
  unless answer == History.first ops x do throw "first shortage mismatch"
  return Json.mkObj [
    ("split",toJson split), ("opening",toJson x), ("first",toJson answer),
    ("length",toJson joined.len), ("total",toJson joined.total),
    ("records",toJson joined.records),
    ("leftRecords",toJson a.records), ("rightRecords",toJson b.records),
    ("rowsVisited",toJson (visited x joined.records)),
    ("replaySteps",toJson (answer.getD ops.length))]

/-- Reachable profiles give equal rows under either grouping. -/
theorem grouping (a b c : List Op) :
    learned.map (fun (u,m) => append m (append m (build u a) (build u b)) (build u c)) =
    learned.map (fun (u,m) => append m (build u a) (append m (build u b) (build u c))) := by
  rw [selection]
  simp only [Option.map_some, append_eq, agree, ← History.summarize_append, List.append_assoc]

private def firstFit : Merge := ⟨.minus,.plus,.zero,.lt⟩

set_option maxHeartbeats 2000000 in
theorem fits_training : (rank merges (mergeScore (tasks selectedUpdate))).head? =
    some (firstFit,26) := by rfl

/-- This fitting merge records a duplicate under one grouping. The two
    groupings even agree on all first-shortage answers for this history. -/
theorem grouping_lost :
    let a := build selectedUpdate [.sub 1]
    let b := build selectedUpdate [.add 1]
    let l := append firstFit (append firstFit a b) a
    let r := append firstFit a (append firstFit b a)
    l.records = [(1,1),(1,3)] ∧ r.records = [(1,1)] ∧
       ∀ x, History.query l x = History.query r x := by
  refine ⟨rfl,rfl,?_⟩
  intro x
  change History.lookup x [(1,1),(1,3)] = History.lookup x [(1,1)]
  by_cases h : x = 0 <;> simp [History.lookup,h]

end Lab.Synthesis
