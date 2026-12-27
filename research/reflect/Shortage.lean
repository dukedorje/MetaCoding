import Runner
import Transform.History
import Reflect.Space

open Transform

namespace Lab
open Reflect Lean

private def historyData (ops : List Op) : Data :=
  .arr (ops.map fun
    | .add n => .arr [.nat 0, .nat n]
    | .sub n => .arr [.nat 1, .nat n])

-- Encode the signed total by its positive and negative parts. Keep it and
-- the length for composition, even though a single lookup needs neither.
private def profileData (p : History.Profile) : Data :=
  .arr [.nat p.len, .nat p.total.toNat, .nat (-p.total).toNat,
    .arr (p.records.map fun (d, i) => .arr [.nat d, .nat i])]

private def readRecords : List Data → Option (List (Nat × Nat))
  | [] => some []
  | .arr [.nat d, .nat i] :: more => ((d, i) :: ·) <$> readRecords more
  | _ => none

def readProfile : Data → Option History.Profile
  | .arr [.nat n, .nat pos, .nat neg, .arr rs] =>
      (fun records => ⟨n, (pos : Int) - neg, records⟩) <$> readRecords rs
  | _ => none

private theorem readRecords_encode (rs : List (Nat × Nat)) :
    readRecords (rs.map fun (d, i) => .arr [.nat d, .nat i]) = some rs := by
  induction rs with
  | nil => rfl
  | cons p ps ih => simp [readRecords, ih]

def checkHistory (ops : List Op) (data : Data) : Bool :=
  Data.same data (profileData (History.summarize ops))

/-- The entire accepted tree, including the fields needed for composition,
    decodes to the mathematical profile. Its Lean lookup works at any opening. -/
theorem checkHistory_sound (ops : List Op) (data : Data) (h : checkHistory ops data) :
    readProfile data = some (History.summarize ops) ∧
    ∀ x, (readProfile data).map (fun p => History.query p x) = some (History.first ops x) := by
  have roundtrip (p : History.Profile) : readProfile (profileData p) = some p := by
    have signed : (p.total.toNat : Int) - (-p.total).toNat = p.total := by omega
    simp only [readProfile, profileData, readRecords_encode, signed]
    rfl
  rw [(Data.same_iff _ _).mp h, roundtrip]
  simp [History.query_correct]

-- Same totals, length and deepest deficit. Both run short at opening zero.
-- Moving that first shortage by one step must still be caught.
example : checkHistory [.sub 4, .add 4, .add 0]
    (profileData (History.summarize [.add 0, .sub 4, .add 4])) = false := by
  apply Bool.eq_false_iff.mpr
  intro h
  have bad : some (some 2) = some (some 1) := (checkHistory_sound _ _ h).2 0
  contradiction

-- The query against this block alone cannot detect a wrong closing total.
-- Appending a withdrawal would expose it. Keep that field checked too.
example : checkHistory [.add 1] (profileData (History.summarize [.add 2])) = false := by
  apply Bool.eq_false_iff.mpr
  intro h
  have bad : some (2 : Int) = some 1 := congrArg (Option.map History.Profile.total)
    (checkHistory_sound _ _ h).1
  contradiction

private def runHistory (source : String) (arg : Data) : Except String (Data × Nat) := do
  call (← Surface.read source.toUTF8) arg 5000000

/-- Compare two guest executions on this exact input. The Lean proof concerns
    the mathematical profile. Here we check both its full guest encoding and
    the results of two independently implemented guest queries at runtime. -/
def shortageReport (ops : List Op) (x : Nat) : Except String Json := do
  let raw := historyData ops
  let first := History.first ops x
  let (built, buildFuel) ← runHistory (include_str "shortage-build.hom") raw
  unless checkHistory ops built do throw "guest profile mismatch"
  let some profile := readProfile built | throw "malformed guest profile"
  unless History.query profile x == first do throw "Lean shortage mismatch"
  let (a, rawFuel) ← runHistory (include_str "shortage-raw.hom") (.arr [.nat x, raw])
  let (b, queryFuel) ← runHistory (include_str "shortage-query.hom") (.arr [.nat x, built])
  let expected := Data.nat (first.getD 0)
  unless Data.same a expected do throw "raw guest shortage mismatch"
  unless Data.same b expected do throw "profile guest shortage mismatch"
  return Json.mkObj [
    ("status", "checked-first-shortage"), ("opening", toJson x), ("first", toJson first),
    ("length", toJson profile.len), ("total", toJson profile.total),
    ("records", toJson profile.records), ("rawCells", toJson raw.cells),
    ("profileCells", toJson built.cells), ("buildFuel", toJson buildFuel),
    ("rawFuel", toJson rawFuel), ("queryFuel", toJson queryFuel)]

end Lab
