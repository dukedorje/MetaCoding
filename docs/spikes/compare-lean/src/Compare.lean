/-
Same obligation as `docs/spikes/compare-antt/src/Lib.antt`.
A history of natural-number ranks. Empty stays distinct from rank 0.
`batch` is the right fold of `observe`. `stream` is the left fold from `none`.
The sentinel `Nat` (0 = empty, `n + 1` = rank `n`) implements that join by `Nat.max`.
Decoding the sentinel fold is the reference. `@[csimp]` uses that equality
to rewrite calls to `reference`. `referencePlain` is the same source
without the attribute.
-/

def join : Option Nat → Option Nat → Option Nat
  | none, p => p
  | some a, none => some a
  | some a, some b => some (Nat.max a b)

def observe (o : Option Nat) (n : Nat) : Option Nat :=
  join o (some n)

/-- Right fold. `[]` stays `none`, not `some 0`. -/
def batch : List Nat → Option Nat
  | [] => none
  | x :: xs => observe (batch xs) x

/-- Left fold from empty. -/
def stream (xs : List Nat) : Option Nat :=
  xs.foldl observe none

theorem join_none_right (o : Option Nat) : join o none = o := by
  cases o <;> rfl

theorem join_comm (o p : Option Nat) : join o p = join p o := by
  cases o <;> cases p <;> simp only [join, Nat.max_comm]

theorem join_assoc (o p q : Option Nat) :
    join (join o p) q = join o (join p q) := by
  cases o <;> cases p <;> cases q <;> simp only [join, Nat.max_assoc]

theorem foldl_join (o : Option Nat) (xs : List Nat) :
    xs.foldl observe o = join o (batch xs) := by
  induction xs generalizing o with
  | nil =>
    rw [List.foldl_nil, batch, join_none_right]
  | cons x xs ih =>
    rw [List.foldl_cons, ih, observe, join_assoc, join_comm (some x) (batch xs), batch, observe]

theorem stream_batch (xs : List Nat) : stream xs = batch xs := by
  rw [stream, foldl_join, join]

theorem sample_stream : stream [1, 0, 2] = some 2 := rfl

theorem sample_batch : batch [1, 0, 2] = some 2 := rfl

def toSent : Option Nat → Nat
  | none => 0
  | some n => n + 1

def fromSent : Nat → Option Nat
  | 0 => none
  | n + 1 => some n

theorem to_from (n : Nat) : toSent (fromSent n) = n := by
  cases n <;> rfl

theorem from_to (o : Option Nat) : fromSent (toSent o) = o := by
  cases o <;> rfl

theorem max_toSent (o p : Option Nat) :
    Nat.max (toSent o) (toSent p) = toSent (join o p) := by
  cases o <;> cases p <;>
    simp only [toSent, join, Nat.zero_max, Nat.max_zero, Nat.succ_max_succ]

/-- One sentinel step: empty or a rank, then a new rank, combined by `Nat.max`. -/
def step (acc rank : Nat) : Nat :=
  Nat.max acc (rank + 1)

theorem step_observe (o : Option Nat) (n : Nat) :
    step (toSent o) n = toSent (observe o n) := by
  rw [step, observe, ← max_toSent, toSent]

def streamSent (xs : List Nat) : Nat :=
  xs.foldl step 0

theorem foldl_step (o : Option Nat) (xs : List Nat) :
    xs.foldl step (toSent o) = toSent (xs.foldl observe o) := by
  induction xs generalizing o with
  | nil => rfl
  | cons x xs ih =>
    rw [List.foldl_cons, List.foldl_cons, step_observe, ih]

/-- Decoding `Nat.max` over `rank + 1`, started at 0, is the reference fold. -/
theorem decode_stream (xs : List Nat) : fromSent (streamSent xs) = stream xs := by
  have h : xs.foldl step (toSent none) = toSent (xs.foldl observe none) :=
    foldl_step none xs
  rw [toSent] at h
  rw [streamSent, h, stream, from_to]

/-- `max` from 0 identifies no events with one event of rank 0. -/
def collapse (xs : List Nat) : Nat :=
  xs.foldl Nat.max 0

theorem collapse_confuses : collapse [] = collapse [0] := rfl

theorem batch_separates : batch [] ≠ batch [0] := by
  intro h
  cases h

theorem sent_separates : toSent (batch []) ≠ toSent (batch [0]) := by
  intro h
  cases h

/-
Compiled shapes. `noinline` keeps the calls in generated C.
`reference` is proved equal to the sentinel decode and marked `csimp`.
`referencePlain` is the same definition with no `csimp` theorem.
-/

@[noinline] def streamBody (xs : List Nat) : Option Nat :=
  stream xs

@[noinline] def sentBody (xs : List Nat) : Option Nat :=
  fromSent (streamSent xs)

@[noinline] def reference (xs : List Nat) : Option Nat :=
  streamBody xs

@[noinline] def referencePlain (xs : List Nat) : Option Nat :=
  streamBody xs

theorem reference_pointwise (xs : List Nat) : reference xs = sentBody xs := by
  rw [reference, streamBody, sentBody, decode_stream]

theorem reference_csimp_proof : reference = sentBody :=
  funext reference_pointwise

attribute [csimp] reference_csimp_proof

@[noinline] def caller (xs : List Nat) : Option Nat :=
  reference xs

@[noinline] def callerPlain (xs : List Nat) : Option Nat :=
  referencePlain xs

#print axioms stream_batch
#print axioms decode_stream
#print axioms collapse_confuses
#print axioms batch_separates
#print axioms sent_separates
#print axioms reference_pointwise
#print axioms reference_csimp_proof

/-
Added for the atlas (openspec change add-atlas). Named starts, reads and
the sentinel join, so each obligation of the mapping has a declaration.
-/
def startRank : Option Nat := none

def startSent : Nat := 0

theorem start_sent : toSent startRank = startSent := rfl

/-- The caller reads the rank fold's state as it is. -/
def readRank (o : Option Nat) : Option Nat := o

theorem read_sent (o : Option Nat) : readRank o = fromSent (toSent o) := by
  rw [readRank, from_to]

def joinSent (a b : Nat) : Nat := Nat.max a b

theorem join_sent (o p : Option Nat) :
    toSent (join o p) = joinSent (toSent o) (toSent p) := by
  rw [joinSent, max_toSent]

/-
The raw machine keeps the greatest rank and starts at 0. It is what
`collapse` folds. `toRaw` drops the `+ 1` of `toSent`.
-/
def toRaw : Option Nat → Nat
  | none => 0
  | some n => n

def startRaw : Nat := 0

def stepRaw (acc rank : Nat) : Nat := Nat.max acc rank

def joinRaw (a b : Nat) : Nat := Nat.max a b

def readRaw (n : Nat) : Nat := n

theorem start_raw : toRaw startRank = startRaw := rfl

theorem join_raw (o p : Option Nat) :
    toRaw (join o p) = joinRaw (toRaw o) (toRaw p) := by
  cases o <;> cases p <;> simp only [toRaw, join, joinRaw, Nat.zero_max, Nat.max_zero]

theorem step_raw (o : Option Nat) (n : Nat) :
    toRaw (observe o n) = stepRaw (toRaw o) n := by
  rw [observe, join_raw, stepRaw, joinRaw, toRaw]

theorem read_raw (o : Option Nat) : readRaw (toRaw o) = toRaw (readRank o) := rfl

/-- Every raw state is reached. -/
theorem raw_covers (n : Nat) : toRaw (some n) = n := rfl

/-- Empty and rank 0 share a raw state. -/
theorem raw_merges : toRaw none = toRaw (some 0) := rfl

/-- They are different states of the rank fold. -/
theorem raw_merged_distinct : (none : Option Nat) ≠ some 0 := by
  intro h
  cases h

/-- `toRaw` sends two different states to one, so no mapping undoes it. -/
theorem raw_not_injective : toRaw none = toRaw (some 0) ∧ (none : Option Nat) ≠ some 0 :=
  ⟨rfl, raw_merged_distinct⟩

/-- `toSent` is not a mapping onto the raw machine: it does not keep the step. -/
theorem sent_not_raw : toSent (observe none 0) ≠ stepRaw (toSent none) 0 := by
  decide
