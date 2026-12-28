import EntropyExamples

namespace Lab.EntropyReport
open Lean Transform Information EntropyExamples

-- Closure can double the sample to 256 rows. Use the leading 53 bits
-- of each positive factor so converting to Float cannot overflow.
private def logBits (x : Nat) : Float :=
  let shift := x.log2 - 52
  (x >>> shift).toFloat.log2 + shift.toFloat

private def measure (n : Nat) (v : Nat × Nat) : Json :=
  Json.mkObj [("ratio",toJson v), ("exactZero", toJson (v.1 == v.2)),
    ("bits",toJson ((logBits v.1 - logBits v.2) / n.toFloat))]

-- Duplicate rows change probabilities, but do not challenge a summary
-- with a different history. Count unordered pairs after deduplication.
private def coverage {A : Type} [DecidableEq A]
    (distinct : List (List Op)) (f : List Op → A) : Json :=
  let twice := (distinct.map fun x => (cell distinct f x).length - 1).sum
  Json.mkObj [("distinctInputs", toJson distinct.length),
    ("collidingPairs", toJson (twice/2)),
    ("noDistinctCollision", toJson (twice == 0))]

private def test {A B : Type} [DecidableEq A] [DecidableEq B]
    (xs : List (List Op)) (f : List Op → A) (q : List Op → B) : Json := Id.run do
  let loss := residual xs f q
  let result := measure xs.length loss
  if loss.1 == loss.2 then return result
  let rows := xs.zipIdx
  for (x,i) in rows do
    for (y,j) in rows do
      if f x = f y ∧ q x ≠ q y then
        return result.setObjVal! "conflict" (toJson (i,j))
  return result

-- A test of the actual rewrite, even when its output was never sampled.
private def compare [DecidableEq A] [ToJson A] (xs : List (List Op))
    (q : List Op → A) : Json := Id.run do
  for (p,i) in xs.zipIdx do
    let a := q p
    let b := q (compress p)
    if a ≠ b then
      return Json.mkObj [("row",toJson i), ("before",toJson a), ("after",toJson b),
        ("replacement", toJson (spelling (compress p)))]
  return Json.null

def report (xs : List (List Op)) (opening : Nat) : Except String Json := do
  if xs.isEmpty || xs.length > 128 then throw "use 1..128 histories"
  let now := fun p => History.first p opening
  let next := fun p => History.first p (opening+1)
  let forecast := fun p => History.first (p ++ [.sub 1]) opening
  let n := xs.length
  let distinct := xs.eraseDups
  let closed := xs ++ xs.map compress
  return Json.mkObj [
    ("rows",toJson n), ("opening",toJson opening),
    ("coverage",Json.mkObj [
      ("givenSummary",coverage distinct summarize),
      ("givenSummaryAndFirst",coverage distinct (joint summarize now))]),
    ("rewriteWitness",Json.mkObj [
      ("final",compare xs (fun p => execute p opening)),
      ("decline",compare xs (fun p => Boundary.decline p opening)),
      ("first",compare xs now), ("nextOpening",compare xs next),
      ("afterWithdrawal",compare xs forecast)]),
    ("rewriteClosed", Json.mkObj [
      ("final",test closed summarize (fun ops => execute ops opening)),
      ("decline",test closed summarize (fun ops => Boundary.decline ops opening)),
      ("first",test closed summarize now), ("nextOpening",test closed summarize next),
      ("afterWithdrawal",test closed summarize forecast)]),
    ("entropy",Json.mkObj [
      ("syntax", measure n (entropy xs id)),
      ("summary", measure n (entropy xs summarize)),
      ("canonical", measure n (entropy xs compress))]),
    ("givenSummary", Json.mkObj [
      ("syntax",test xs summarize id),
      ("final",test xs summarize (fun ops => execute ops opening)),
      ("decline",test xs summarize (fun ops => Boundary.decline ops opening)),
      ("first",test xs summarize now),
      ("nextOpening",test xs summarize next),
      ("both",test xs summarize (joint now next)),
      ("afterWithdrawal",test xs summarize forecast)]),
    ("givenSummaryAndFirst", Json.mkObj [
      ("nextOpening",test xs (joint summarize now) next),
      ("afterWithdrawal",test xs (joint summarize now) forecast)])]

end Lab.EntropyReport
