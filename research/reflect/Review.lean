import Transform.History
import Runner

open Transform

namespace Lab
open Lean

-- Check an actual counterexample under signed replay. Keep the extra
-- transaction visible so it cannot be mistaken for an original observation.
private def difference (a b tail : List Op) (x : Nat) : Except String Json := do
  let l := History.first (a ++ tail) x
  let r := History.first (b ++ tail) x
  if l == r then throw "invalid first-shortage counterexample"
  return Json.mkObj [("status","different"), ("opening",toJson x),
    ("append",toJson (spelling tail)), ("source",toJson l), ("proposal",toJson r)]

/-- Changing which observations matter can change the verdict even with
    both programs fixed. Each judgment is evaluated independently. -/
def review (a b : List Op) : Except String Json := do
  let final ← comparePrograms a b
  let left := History.summarize a
  let right := History.summarize b
  let equal := Json.mkObj [("status","equivalent")]
  let closed ← if left.records == right.records then pure equal else do
    let some x := History.closedWitness a b | throw "missing closed witness"
    difference a b [] x
  let future ← if decide (left = right) then pure equal
    else if left.records != right.records then pure closed
    else do
      let x := max (summarize a).debit (summarize b).debit
      let n := History.closingProbe a b x
      difference a b [.sub n] x
  return Json.mkObj [("finalBalance",final), ("firstShortage",closed),
    ("firstShortageWithContinuations",future)]

end Lab
