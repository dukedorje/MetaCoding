/-
Same obligation as `docs/spikes/compare-antt/src/Lib.antt`.
A history of natural-number ranks. Empty stays distinct from rank 0.
`batch` is the right fold of `observe`. `stream` is the left fold from `none`.
The sentinel `Nat` (0 = empty, `n + 1` = rank `n`) implements that join by `Nat.max`.
Decoding the sentinel fold is the reference. `@[csimp]` installs that equality
as the compiled body of `reference`. `referencePlain` is the same source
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
