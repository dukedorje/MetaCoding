import Bridge
import Normal

namespace Lab
open Reflect

-- The outermost primitive is the last operation. Prepending it while
-- descending yields the original execution order without repeated append.
private def readBody : Term → List Op → Option (List Op)
  | .var 0, ops => some ops
  | .prim (.lit (.nat 0)) (.cons prev (.lit (.arr [.nat n]))), ops =>
      readBody prev (.add n :: ops)
  | .prim (.lit (.nat 1)) (.cons prev (.lit (.arr [.nat n]))), ops =>
      readBody prev (.sub n :: ops)
  | _, _ => none

private theorem readBody_fold (ops : List Op) (prev : Term) (tail : List Op) :
    readBody (ops.foldl lower prev) tail = readBody prev (ops ++ tail) := by
  induction ops generalizing prev with
  | nil => rfl
  | cons op ops ih =>
    rw [List.foldl_cons, ih]
    cases op <;> rfl

private def parseProgram (data : Data) : Option (List Op) :=
  match unreify data with
  | some (.lam t) => readBody t []
  | _ => none

/-- Accept only the exact data representation of a lowered balance program.
    No proposed code runs during decoding or certification. -/
def decode (data : Data) : Option (List Op) :=
  match parseProgram data with
  | some ops => if Data.same data (reify (program ops)) then some ops else none
  | none => none

theorem decode_sound {data : Data} {ops : List Op} (h : decode data = some ops) :
    data = reify (program ops) := by
  unfold decode at h
  split at h
  · split at h
    · rename_i same
      cases h
      exact (Data.same_iff _ _).mp same
    · contradiction
  · contradiction

theorem decode_complete (ops : List Op) : decode (reify (program ops)) = some ops := by
  have h : parseProgram (reify (program ops)) = some ops := by
    unfold parseProgram
    rw [unreify_reify]
    change readBody (ops.foldl lower (.var 0)) [] = some ops
    rw [readBody_fold, List.append_nil]
    rfl
  rw [decode, h]
  simp [Data.same_iff]

/-- The untrusted proposal determines its own withdrawal bound. Use the
    larger of the two bounds. Agreement below it could hide a later split. -/
def certify (source : List Op) (proposal : Data) : Option (List Op) :=
  match decode proposal with
  | none => none
  | some candidate =>
    let b := max (withdrawals source) (withdrawals candidate)
    if execute source 0 = execute candidate 0 ∧ execute source b = execute candidate b
    then some candidate else none

theorem certify_iff {source candidate : List Op} {proposal : Data} :
    certify source proposal = some candidate ↔
      proposal = reify (program candidate) ∧ ∀ x, execute source x = execute candidate x := by
  constructor
  · intro h
    unfold certify at h
    split at h
    · contradiction
    · rename_i ops hd
      dsimp only at h
      split at h
      · rename_i tests
        cases h
        exact ⟨decode_sound hd, two_questions _ _ _
          (Nat.le_trans (debit_le_withdrawals _) (Nat.le_max_left _ _))
          (Nat.le_trans (debit_le_withdrawals _) (Nat.le_max_right _ _)) tests.1 tests.2⟩
      · contradiction
  · rintro ⟨rfl, eq⟩
    simp [certify, decode_complete, eq]

theorem certify_complete {source candidate : List Op}
    (eq : ∀ x, execute source x = execute candidate x) :
    certify source (reify (program candidate)) = some candidate :=
  certify_iff.mpr ⟨rfl, eq⟩

/-- Acceptance binds the proof to the exact proposed Reflect data.
    The promise covers final outcomes on natural arguments at any level. -/
theorem certify_sound {source candidate : List Op} {proposal : Data}
    (h : certify source proposal = some candidate) :
    proposal = reify (program candidate) ∧
    ∀ (x k : Nat) (o : Outcome),
      Direct [] (level k (.app (program source) (.lit (.nat x)))) o ↔
      Direct [] (level k (.app (program candidate) (.lit (.nat x)))) o := by
  obtain ⟨code, eq⟩ := certify_iff.mp h
  refine ⟨code, ?_⟩
  intro x k o
  rw [program_level, program_level, eq]

/-- For each input and interpreter depth there is a common sufficient
    budget. A smaller budget may exhaust on only one side. -/
theorem certify_priced {source candidate : List Op} {proposal : Data}
    (h : certify source proposal = some candidate) (x k : Nat) :
    ∃ bound, ∀ fuel ≥ bound, ∃ a b,
      runPricedWithin fuel (load (compile (level k (.app (program source) (.lit (.nat x)))))) =
        .halted a ∧
      runPricedWithin fuel (load (compile (level k (.app (program candidate) (.lit (.nat x)))))) =
        .halted b ∧
      readOutcome a = readOutcome b := by
  obtain ⟨i, hi⟩ := program_priced source x k
  obtain ⟨j, hj⟩ := program_priced candidate x k
  refine ⟨max i j, ?_⟩
  intro f hf
  obtain ⟨a, ha, ra⟩ := hi f (by omega)
  obtain ⟨b, hb, rb⟩ := hj f (by omega)
  refine ⟨a, b, ha, hb, ?_⟩
  rw [ra, rb, (certify_iff.mp h).2 x]

-- The source's own bound alone would miss the first change. A test at
-- the joint bound alone would miss the second. A successor program with
-- the right answers but outside the proved grammar stays uncertified.
example : certify [.sub 1] (reify (program [.sub 2])) = none := by
  simp only [certify, decode_complete]; decide

example : certify [] (reify (program [.sub 3, .add 3])) = none := by
  simp only [certify, decode_complete]; decide

example : certify [.add 1] (reify (.lam (.succ (.var 0)))) = none := by decide

end Lab
