import Reflect.RunUntil
import Reflect.Interpreter
import Surface.Read
open Reflect

instance : Inhabited Term := ⟨.var 0⟩

/-- Tail-recursive charge. Stops after `cap + 1` cells. Same statement as
    `ChargeProbe.boundedLenTR`. -/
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

def alwaysOne {α : Type} (_cap : Nat) (_xs : List α) : Nat := 1

/-!
  Same prebuilt `codes` loop, two tables. `arithOps` is the kernel.
  `candOps` replaces operations 7 and 8 with `boundedLenTR`. `cost` stays
  `arithCost`, and `costWithin_eq` is the kernel equality. `runPricedWithin`
  is called on each table. `csimp` rewrites `runPriced`, not this call.
-/

def candCostWithin (n : Nat) (d : Data) (cap : Nat) : Nat :=
  match n, d with
  | 7, .text t => boundedLenTR cap t
  | 8, .text t => boundedLenTR cap t
  | 7, .arr xs => boundedLenTR cap xs
  | 8, .arr xs => boundedLenTR cap xs
  | _, _ => arithCostWithin n d cap

theorem candCostWithin_eq (n : Nat) (d : Data) (cap : Nat) :
    candCostWithin n d cap = min (arithCost n d) (cap + 1) := by
  unfold candCostWithin
  split <;> first
    | (rw [boundedLenTR_eq]; simp [arithCost])
    | rw [arithCostWithin_eq]

instance candOps : Ops where
  op := arith
  cost := arithCost
  costWithin := candCostWithin
  costWithin_eq := candCostWithin_eq
  work := arithWork
  reach := arithReach

def loopCodes : Term :=
  match Surface.read "def loop x =\n  case codes x\n    [] -> loop x\n    _ -> loop x\n\nloop".toUTF8 with
  | .ok t => t
  | .error e => panic! e

def codesTerm (k : Nat) : Term :=
  .app loopCodes (.lit (.text (List.replicate k 'a')))

@[noinline] def runBase (fuel : Nat) (s : State) : State :=
  @runPricedWithin arithOps fuel s

@[noinline] def runCand (fuel : Nat) (s : State) : State :=
  @runPricedWithin candOps fuel s

/-- Walk cheap steps until a step charges more than one. The `codes` loop
    spends several unit steps before the primitive. -/
def seekWork (s : State) : Nat → State
  | 0 => s
  | guard + 1 =>
    match s with
    | .running .. =>
      let c := @stepCost arithOps s
      if c > 1 then s else seekWork (@step arithOps s) guard
    | _ => s

def costOf (s : State) : Nat :=
  @stepCost arithOps s

/-- A charge that ignores the text. Not an `Ops` table: `costWithin_eq` would
    be false for a 4-cell text. -/
@[noinline] def runCheap (fuel : Nat) (s : State) : Nat :=
  let _ := fuel
  match s with
  | .running _ _ stk _ => 1 + stk.length
  | .halted _ => 1
  | .fault => 2

def tag (s : State) : Nat :=
  match s with
  | .halted _ => 1
  | .fault => 2
  | .running _ _ stk _ => 3 + stk.length

/-- Repeat one runner. `anchor` is the prebuilt text length, read each call
    so the list is live for the whole sample. -/
@[noinline] def repeatRun (which reps fuel : Nat) (s : State) (anchor : Nat) : Nat :=
  let rec go (i acc : Nat) : Nat :=
    match i with
    | 0 => acc
    | i + 1 =>
      let s' := if which = 0 then runBase fuel s else runCand fuel s
      go i (acc + tag s' + (anchor - anchor))
  go reps 0

def medianOf (xs : List Nat) : Nat :=
  let ys := xs.mergeSort (· ≤ ·)
  ys[ys.length / 2]?.getD 0

/-- Clock and work in one function so a loop cannot lift the work out. -/
@[noinline] def timeOnce (which fuel reps round : Nat) (s : State) (anchor : Nat) : IO Nat := do
  let t0 ← IO.monoNanosNow
  let acc := repeatRun which reps fuel s (anchor + round - round)
  let t1 ← IO.monoNanosNow
  let expected := reps * (if anchor == 4 then 5 else 6)
  unless acc == expected do
    throw <| IO.userError s!"timed work returned {acc}, expected {expected}"
  pure (t1 - t0)

def sample (which fuel reps rounds : Nat) (s : State) (anchor : Nat) : IO Nat := do
  discard <| timeOnce which fuel reps 0 s anchor
  discard <| timeOnce which fuel reps 1 s anchor
  let mut got : List Nat := []
  for i in [:rounds] do
    let dt ← timeOnce which fuel reps (i + 2) s anchor
    got := dt :: got
  pure (medianOf got)

def check (name : String) (got want : Nat) : IO Bool := do
  if got = want then
    IO.println s!"ok {name} {got}"
    pure true
  else
    IO.println s!"FAIL {name} got={got} want={want}"
    pure false

def main : IO UInt32 := do
  let mut failed := false
  -- Table equality on the operations the runner asks about.
  let tiny := List.replicate 4 'a'
  let edge := List.replicate 16 'a'
  let over := List.replicate 17 'a'
  if !(← check "cand-admit" (candCostWithin 8 (.text tiny) 100) (arithCostWithin 8 (.text tiny) 100)) then failed := true
  if !(← check "cand-boundary" (candCostWithin 8 (.text edge) 16) 17) then failed := true
  if !(← check "cand-over" (candCostWithin 8 (.text over) 16) 17) then failed := true
  if !(← check "kernel-boundary" (arithCostWithin 8 (.text edge) 16) 17) then failed := true
  let cheap := alwaysOne 100 tiny
  if cheap = arithCostWithin 8 (.text tiny) 100 then
    IO.println s!"FAIL control alwaysOne agreed {cheap}"
    failed := true
  else
    IO.println s!"ok control alwaysOne disagreed got={cheap} kernel={arithCostWithin 8 (.text tiny) 100}"
  -- Position each program on its first step whose charge is above one.
  -- That step is `codes`. A budget below the charge refuses it.
  let admitS := seekWork (load (compile (codesTerm 4))) 100000
  let boundS := seekWork (load (compile (codesTerm 16))) 100000
  let bigS := seekWork (load (compile (codesTerm 80000))) 100000
  IO.println s!"sought costs admit={costOf admitS} boundary={costOf boundS} big={costOf bigS}"
  if !(← check "sought-admit-cost" (costOf admitS) 5) then failed := true
  if !(← check "sought-boundary-cost" (costOf boundS) 17) then failed := true
  if !(← check "sought-big-cost" (costOf bigS) 80001) then failed := true
  let baseRefuse := runBase 16 bigS
  let candRefuse := runCand 16 bigS
  let baseBound := runBase 16 boundS
  let candBound := runCand 16 boundS
  -- Budget 4 cannot pay a charge of 5. Budget 5 can, so the state moves.
  let baseHold := runBase 4 admitS
  let candHold := runCand 4 admitS
  let baseStep := runBase 5 admitS
  let candStep := runCand 5 admitS
  if !(← check "tag-refuse" (tag baseRefuse) (tag candRefuse)) then failed := true
  if !(← check "tag-boundary" (tag baseBound) (tag candBound)) then failed := true
  if !(← check "tag-hold" (tag baseHold) (tag candHold)) then failed := true
  if !(← check "tag-step" (tag baseStep) (tag candStep)) then failed := true
  if !(← check "refuse-stays" (costOf baseRefuse) (costOf bigS)) then failed := true
  if !(← check "cand-refuse-stays" (costOf candRefuse) (costOf bigS)) then failed := true
  if !(← check "hold-stays" (costOf baseHold) 5) then failed := true
  if costOf baseStep = 5 then
    IO.println s!"FAIL paid step still charges 5 tag={tag baseStep}"
    failed := true
  else
    IO.println s!"ok paid step moved cost {costOf baseStep} tag {tag baseStep}"
  if tag baseStep ≠ tag candStep then
    failed := true
  let anchorBig := 80000
  let anchorTiny := 4
  let medBaseBig ← sample 0 16 12 5 bigS anchorBig
  let medCandBig ← sample 1 16 12 5 bigS anchorBig
  let medBaseTiny ← sample 0 5 40 5 admitS anchorTiny
  let medCandTiny ← sample 1 5 40 5 admitS anchorTiny
  IO.println s!"runner big-reject base median_ns={medBaseBig} reps=12 rounds=5 budget=16 len=80000"
  IO.println s!"runner big-reject cand median_ns={medCandBig} reps=12 rounds=5 budget=16 len=80000"
  IO.println s!"runner tiny-step base median_ns={medBaseTiny} reps=40 rounds=5 budget=5 len=4"
  IO.println s!"runner tiny-step cand median_ns={medCandTiny} reps=40 rounds=5 budget=5 len=4"
  -- Incorrect control does not return a machine state. Record that it is cheaper
  -- to call and that its answer is not a tag from the real runners.
  let t0 ← IO.monoNanosNow
  let mut bogus := 0
  for _ in [:30] do
    bogus := bogus + runCheap 40 admitS
  let t1 ← IO.monoNanosNow
  IO.println s!"control runCheap reps=30 acc={bogus} ns={t1 - t0}"
  if bogus = tag baseStep * 30 then
    IO.println "FAIL control matched the stepped tag sum"
    failed := true
  else
    IO.println s!"ok control tag-sum differed bogus={bogus} real={tag baseStep * 30}"
  if failed then pure 1 else pure 0

-- Independent verification after benchmarking. This covers the full returned
-- state for any fuel, including cases not distinguishable by the timing tag.
theorem candOps_eq : candOps = arithOps := by
  have h : candCostWithin = arithCostWithin := by
    funext n d cap
    rw [candCostWithin_eq, arithCostWithin_eq]
  unfold candOps arithOps
  simp only [h]

theorem runCand_eq (fuel : Nat) (s : State) : runCand fuel s = runBase fuel s := by
  unfold runCand runBase
  rw [candOps_eq]

#print axioms runCand_eq
