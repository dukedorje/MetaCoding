import Reflect.Arith
open Reflect

/-!
  Candidate for ops 7 (`text`) and 8 (`codes`): the charge is still
  `min (length + 1) (cap + 1)`, but a rejected list stops after `cap + 1`
  cells. `arithCostWithin` for these ops is `min (arithCost n d) (cap + 1)`,
  and `arithCost` is `List.length`, so the checked function walks the whole
  list before capping. This file proves the answers agree and times both.
-/

def boundedLenCharge {α : Type} : Nat → List α → Nat
  | _, [] => 1
  | 0, _ :: _ => 1
  | cap + 1, _ :: ys =>
    let r := boundedLenCharge cap ys
    if r = cap + 1 then cap + 2 else r + 1

def boundedCounted {α : Type} : Nat → List α → Nat × Nat
  | _, [] => (1, 0)
  | 0, _ :: _ => (1, 1)
  | cap + 1, _ :: ys =>
    let (r, v) := boundedCounted cap ys
    if r = cap + 1 then (cap + 2, v + 1) else (r + 1, v + 1)

/-- A replacement that ignores the list. It matches the empty list and fails
    as soon as the text has a cell the budget can pay for. -/
def alwaysOne {α : Type} (_cap : Nat) (_xs : List α) : Nat := 1

theorem boundedLenCharge_eq {α : Type} (cap : Nat) (xs : List α) :
    boundedLenCharge cap xs = min (xs.length + 1) (cap + 1) := by
  induction xs generalizing cap with
  | nil =>
    rw [boundedLenCharge, List.length_nil, Nat.min_eq_left (by omega : (1 : Nat) ≤ cap + 1)]
  | cons _ ys ih =>
    cases cap with
    | zero =>
      rw [boundedLenCharge, List.length_cons,
        Nat.min_eq_right (by omega : (1 : Nat) ≤ ys.length + 1 + 1)]
    | succ cap =>
      rw [boundedLenCharge, ih cap, List.length_cons]
      by_cases h : ys.length < cap
      · have hne : min (ys.length + 1) (cap + 1) ≠ cap + 1 := by omega
        rw [if_neg hne, Nat.min_eq_left (by omega : ys.length + 1 ≤ cap + 1),
          Nat.min_eq_left (by omega : ys.length + 2 ≤ cap + 2)]
      · have heq : min (ys.length + 1) (cap + 1) = cap + 1 :=
          Nat.min_eq_right (by omega : cap + 1 ≤ ys.length + 1)
        rw [heq, if_pos rfl, Nat.min_eq_right (by omega : cap + 2 ≤ ys.length + 2)]

theorem bounded_agrees_codes_text (cap : Nat) (xs : List Char) :
    boundedLenCharge cap xs = arithCostWithin 8 (.text xs) cap := by
  rw [boundedLenCharge_eq, arithCostWithin_eq]
  simp [arithCost]

theorem bounded_agrees_text_op (cap : Nat) (xs : List Char) :
    boundedLenCharge cap xs = arithCostWithin 7 (.text xs) cap := by
  rw [boundedLenCharge_eq, arithCostWithin_eq]
  simp [arithCost]

theorem bounded_agrees_codes_arr (cap : Nat) (xs : List Data) :
    boundedLenCharge cap xs = arithCostWithin 8 (.arr xs) cap := by
  rw [boundedLenCharge_eq, arithCostWithin_eq]
  simp [arithCost]

theorem bounded_agrees_text_arr (cap : Nat) (xs : List Data) :
    boundedLenCharge cap xs = arithCostWithin 7 (.arr xs) cap := by
  rw [boundedLenCharge_eq, arithCostWithin_eq]
  simp [arithCost]

/-- Counting cells does not change the charge the proof talks about. -/
theorem counted_charge {α : Type} (cap : Nat) (xs : List α) :
    (boundedCounted cap xs).1 = boundedLenCharge cap xs := by
  induction xs generalizing cap with
  | nil => simp [boundedCounted, boundedLenCharge]
  | cons _ ys ih =>
    cases cap with
    | zero => simp [boundedCounted, boundedLenCharge]
    | succ cap =>
      simp only [boundedCounted, boundedLenCharge, ih]
      split <;> rfl

def fullLenCharge {α : Type} (cap : Nat) (xs : List α) : Nat :=
  min (xs.length + 1) (cap + 1)

theorem full_agrees (cap : Nat) (xs : List Char) :
    fullLenCharge cap xs = arithCostWithin 8 (.text xs) cap := by
  unfold fullLenCharge
  rw [arithCostWithin_eq]
  simp [arithCost]

@[noinline] def runBounded (cap : Nat) (xs : List Char) : Nat :=
  boundedLenCharge cap xs

@[noinline] def runFull (cap : Nat) (xs : List Char) : Nat :=
  arithCostWithin 8 (.text xs) cap

@[noinline] def runAlwaysOne (cap : Nat) (xs : List Char) : Nat :=
  alwaysOne cap xs

def check (name : String) (got want : Nat) : IO Bool := do
  if got = want then
    IO.println s!"ok {name} {got}"
    pure true
  else
    IO.println s!"FAIL {name} got={got} want={want}"
    pure false

/-- Cells read by `boundedCounted`: the whole list when it is no longer than
    `cap + 1`, and `cap + 1` cells when it is longer. -/
theorem boundedCounted_visits {α : Type} (cap : Nat) (xs : List α) :
    (boundedCounted cap xs).2 = min xs.length (cap + 1) := by
  induction xs generalizing cap with
  | nil => simp [boundedCounted, List.length_nil]
  | cons _ ys ih =>
    cases cap with
    | zero => simp [boundedCounted, List.length_cons]
    | succ cap =>
      have hv := ih cap
      have hcharge : (boundedCounted cap ys).1 = min (ys.length + 1) (cap + 1) := by
        rw [counted_charge, boundedLenCharge_eq]
      simp only [boundedCounted, List.length_cons]
      by_cases h : (boundedCounted cap ys).1 = cap + 1
      · have heq : min (ys.length + 1) (cap + 1) = cap + 1 := by
          rw [← hcharge]; exact h
        rw [ite_eq_left h, hv]
        omega
      · have hne : min (ys.length + 1) (cap + 1) ≠ cap + 1 := by
          rw [← hcharge]; exact h
        rw [ite_eq_right h, hv]
        omega

/-- Tail-recursive charge. Stops after `cap + 1` cells. Same answer as
    `boundedLenCharge`, in the shape of `List.length`. -/
def boundedLenTR {α : Type} (cap : Nat) (xs : List α) : Nat :=
  let rec go (left seen : Nat) (ys : List α) : Nat :=
    match ys with
    | [] => seen + 1
    | _ :: zs =>
      match left with
      | 0 => seen + 1
      | left + 1 => go left (seen + 1) zs
  go cap 0 xs

theorem boundedLenTR_go {α : Type} (left seen : Nat) (ys : List α) :
    boundedLenTR.go left seen ys = seen + min (ys.length + 1) (left + 1) := by
  induction ys generalizing left seen with
  | nil =>
    rw [boundedLenTR.go, List.length_nil, Nat.min_eq_left (by omega : (1 : Nat) ≤ left + 1)]
  | cons _ zs ih =>
    cases left with
    | zero =>
      rw [boundedLenTR.go, List.length_cons, Nat.min_eq_right (by omega : (1 : Nat) ≤ zs.length + 1 + 1)]
    | succ left =>
      rw [boundedLenTR.go, ih left (seen + 1), List.length_cons]
      by_cases h : zs.length < left
      · rw [Nat.min_eq_left (by omega : zs.length + 1 ≤ left + 1),
          Nat.min_eq_left (by omega : zs.length + 2 ≤ left + 2)]
        omega
      · rw [Nat.min_eq_right (by omega : left + 1 ≤ zs.length + 1),
          Nat.min_eq_right (by omega : left + 2 ≤ zs.length + 2)]
        omega

theorem boundedLenTR_eq {α : Type} (cap : Nat) (xs : List α) :
    boundedLenTR cap xs = min (xs.length + 1) (cap + 1) := by
  simpa [boundedLenTR] using boundedLenTR_go cap 0 xs

theorem tr_agrees (cap : Nat) (xs : List Char) :
    boundedLenTR cap xs = arithCostWithin 8 (.text xs) cap := by
  rw [boundedLenTR_eq, arithCostWithin_eq]
  simp [arithCost]

/-- One query. `salt` is unused except to stop a caller from treating the
    result as independent of the iteration. `mode` 0 is the kernel charge,
    1 is the proved recursion, 2 is the tail-recursive loop. -/
@[noinline] def oneCharge (mode : Nat) (cap salt : Nat) (xs : List Char) : Nat :=
  let c :=
    match mode with
    | 0 => runFull cap xs
    | 1 => runBounded cap xs
    | _ => boundedLenTR cap xs
  (c + salt) - salt

@[noinline] def repeatCharge (reps cap mode : Nat) (xs : List Char) : Nat :=
  let rec go (i acc : Nat) : Nat :=
    match i with
    | 0 => acc
    | i + 1 => go i (acc + oneCharge mode cap i xs)
  go reps 0

def main : IO UInt32 := do
  -- Functional checks, including a control that must fail.
  let tiny := List.replicate 4 'a'
  let edge := List.replicate 8 'a'
  let over := List.replicate 9 'a'
  let big := List.replicate 200000 'a'
  let mut failed := false
  if !(← check "admit" (runBounded 100 tiny) (runFull 100 tiny)) then failed := true
  if !(← check "edge-len=cap" (runBounded 8 edge) (runFull 8 edge)) then failed := true
  if !(← check "over-by-one" (runBounded 8 over) (runFull 8 over)) then failed := true
  if !(← check "reject" (runBounded 16 big) (runFull 16 big)) then failed := true
  if !(← check "kernel-admit" (arithCostWithin 8 (.text tiny) 100) 5) then failed := true
  if !(← check "kernel-reject" (arithCostWithin 8 (.text big) 16) 17) then failed := true
  if !(← check "codes-arr" (boundedLenCharge 3 [Data.nat 1, Data.nat 2, Data.nat 3, Data.nat 4])
    (arithCostWithin 8 (.arr [Data.nat 1, Data.nat 2, Data.nat 3, Data.nat 4]) 3)) then failed := true
  let bad := runAlwaysOne 100 tiny
  let good := runFull 100 tiny
  if bad = good then
    IO.println s!"FAIL control alwaysOne unexpectedly agreed {bad}"
    failed := true
  else IO.println s!"ok control alwaysOne disagreed got={bad} kernel={good}"
  let (cEdge, vEdge) := boundedCounted 8 edge
  let (cOver, vOver) := boundedCounted 8 over
  let (cBig, vBig) := boundedCounted 16 big
  if !(← check "visits-edge" vEdge (min edge.length (8 + 1))) then failed := true
  if !(← check "visits-over" vOver (min over.length (8 + 1))) then failed := true
  if !(← check "visits-reject" vBig (min big.length (16 + 1))) then failed := true
  IO.println s!"visits edge charge={cEdge} cells={vEdge} fullCells={edge.length}"
  IO.println s!"visits over charge={cOver} cells={vOver} fullCells={over.length}"
  IO.println s!"visits reject charge={cBig} cells={vBig} fullCells={big.length}"
  -- Build the timed list with IO so it is not a compile-time `replicate`.
  let mut built : List Char := []
  for _ in [:200000] do
    built := 'a' :: built
  let t0 ← IO.monoNanosNow
  let fullReject := repeatCharge 20 16 0 built
  let t1 ← IO.monoNanosNow
  let boundedReject := repeatCharge 20 16 1 built
  let t2 ← IO.monoNanosNow
  let trReject := repeatCharge 20 16 2 built
  let t3 ← IO.monoNanosNow
  if built.length ≠ 200000 then return 1
  let mut small : List Char := []
  for _ in [:4] do
    small := 'a' :: small
  let t4 ← IO.monoNanosNow
  let fullAdmit := repeatCharge 2000 1000 0 small
  let t5 ← IO.monoNanosNow
  let trAdmit := repeatCharge 2000 1000 2 small
  let t6 ← IO.monoNanosNow
  if small.length ≠ 4 then return 1
  IO.println s!"time full-reject reps=20 acc={fullReject} ns={t1 - t0}"
  IO.println s!"time recur-reject reps=20 acc={boundedReject} ns={t2 - t1}"
  IO.println s!"time tr-reject reps=20 acc={trReject} ns={t3 - t2}"
  IO.println s!"time full-admit reps=2000 acc={fullAdmit} ns={t5 - t4}"
  IO.println s!"time tr-admit reps=2000 acc={trAdmit} ns={t6 - t5}"
  if fullReject = boundedReject ∧ boundedReject = trReject ∧ fullAdmit = trAdmit then
    IO.println "ok timed charges agree"
  else
    IO.println s!"FAIL timed charges full={fullReject} recur={boundedReject} tr={trReject} admit={fullAdmit}/{trAdmit}"
    failed := true
  if failed then pure 1 else pure 0
