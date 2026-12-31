-- Source meaning (not proved here): a scheduler phase in {0,1,2,3}.
-- tick advances one step and wraps; reset returns to 0; due is true only at 0.
-- Settings: modulus fixed at 4; the caller observation is due, not the phase.
-- This file is the proof model. It does not read another implementation.

inductive Phase where
  | p0 | p1 | p2 | p3
  deriving DecidableEq

def tick : Phase → Phase
  | .p0 => .p1
  | .p1 => .p2
  | .p2 => .p3
  | .p3 => .p0

def reset : Phase → Phase
  | _ => .p0

def due : Phase → Bool
  | .p0 => true
  | _ => false

def code : Phase → Nat
  | .p0 => 0
  | .p1 => 1
  | .p2 => 2
  | .p3 => 3

/-- Bit pair, high bit first: value = 2*hi + lo. -/
def toBits : Phase → Bool × Bool
  | .p0 => (false, false)
  | .p1 => (false, true)
  | .p2 => (true, false)
  | .p3 => (true, true)

def fromBits : Bool × Bool → Phase
  | (false, false) => .p0
  | (false, true) => .p1
  | (true, false) => .p2
  | (true, true) => .p3

def tickB : Bool × Bool → Bool × Bool
  | (false, false) => (false, true)
  | (false, true) => (true, false)
  | (true, false) => (true, true)
  | (true, true) => (false, false)

def resetB : Bool × Bool → Bool × Bool
  | _ => (false, false)

def dueB : Bool × Bool → Bool
  | (false, false) => true
  | _ => false

theorem round_to (p : Phase) : fromBits (toBits p) = p := by
  cases p <;> rfl

theorem round_from (b : Bool × Bool) : toBits (fromBits b) = b := by
  cases b with
  | mk hi lo => cases hi <;> cases lo <;> rfl

theorem tick_comm (p : Phase) : toBits (tick p) = tickB (toBits p) := by
  cases p <;> rfl

theorem reset_comm (p : Phase) : toBits (reset p) = resetB (toBits p) := by
  cases p <;> rfl

theorem due_comm (p : Phase) : due p = dueB (toBits p) := by
  cases p <;> rfl

/-- Empty start, a reset, and four ticks share the final due bit. -/
theorem stories_same_due :
    due .p0 = true ∧ due (reset .p2) = true ∧ due (tick (tick (tick (tick .p0)))) = true := by
  decide

/-- Reset always yields due. One tick from phase 1 does not. -/
theorem reset_always_due (p : Phase) : due (reset p) = true := by
  cases p <;> rfl

theorem tick_from_p1_not_due : due (tick .p1) = false := rfl

/-- Same due bit, different next phase. due-equality does not give tick-equality. -/
theorem hidden_same_due : due .p1 = due .p2 := rfl

theorem hidden_tick_differs : code (tick .p1) ≠ code (tick .p2) := by
  decide

/-- Wrong translation: swap bit weights, keep the bit-machine tick. -/
def toSwap (p : Phase) : Bool × Bool :=
  let (hi, lo) := toBits p
  (lo, hi)

theorem wrong_translation_fails : toSwap (tick .p0) ≠ tickB (toSwap .p0) := by
  decide

/-- What a caller runs: due after one tick, written on bits. -/
@[noinline] def stepBits (p : Phase) : Bool :=
  dueB (tickB (toBits p))

/-- Same body with no csimp theorem, so the plain caller keeps it. -/
@[noinline] def stepBitsPlain (p : Phase) : Bool :=
  dueB (tickB (toBits p))

/-- Same observation, written on the phase. -/
@[noinline] def stepPhase (p : Phase) : Bool :=
  due (tick p)

theorem step_agree : stepBits = stepPhase := by
  funext p
  cases p <;> rfl

attribute [csimp] step_agree

@[noinline] def caller (p : Phase) : Bool :=
  stepBits p

@[noinline] def callerPlain (p : Phase) : Bool :=
  stepBitsPlain p

#print axioms tick_comm
#print axioms step_agree
#print axioms wrong_translation_fails
#print axioms hidden_tick_differs

-- Showing distinct phase numbers is weaker than finding a visible
-- distinction for a client who can ask only "due?".
theorem due_separates_after_two :
    due (tick .p1) = due (tick .p2) ∧
    due (tick (tick .p1)) ≠ due (tick (tick .p2)) := by decide
#print axioms due_separates_after_two

-- Added for the atlas (openspec change add-atlas). The spike had no named
-- start and never stated that the mapping sends start to start.
def start : Phase := .p0

def startB : Bool × Bool := (false, false)

theorem start_comm : toBits start = startB := rfl
