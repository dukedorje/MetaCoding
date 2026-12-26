import Reflect.Arith
import Reflect.Hold
import Reflect.HoldProof

/-!
Sandbox audit. `runSpaceLeft_fst` is applied, so this file does not compile
unless that theorem still says the measured run's first component is
`runSpace`. The executable then separates that agreement from a charge asked
at the wrong cap, from a result-preserving full walk, and from a one-unit
accounting error. Visit counts are this file's model of the text/codes
charge. The kernel runners do not return them.
-/

open Reflect

theorem measuredResult (space : Space) (fuel credit : Nat) (s : State) :
    (runSpaceLeft space fuel credit s).1 = runSpace space fuel credit s :=
  runSpaceLeft_fst space fuel credit s
#print axioms measuredResult

def textPrim (n op : Nat) : State :=
  .running (.prim .done) []
    [.data (.text (List.replicate n 'a')), .data (.nat op)] []

def sp : Space := Space.ledger 1000000

def shape : Ended → Nat
  | .full _ => 1
  | .reached (.halted _) => 2
  | .reached .fault => 3
  | .reached (.running .done _ stk _) => 10 + stk.length
  | .reached (.running (.prim _) _ stk _) => 20 + stk.length
  | .reached (.running _ _ stk _) => 30 + stk.length

def agree (fuel credit : Nat) (s : State) : Bool :=
  shape (runSpace sp fuel credit s) == shape (runSpaceLeft sp fuel credit s).1

/-- Admission test a probe can get wrong: `costWithin` at `cap`, compared
    with `fuel`. The runners pass the fuel itself as the cap. -/
def admits (fuel cap : Nat) (s : State) : Bool :=
  stepCostWithin s cap ≤ fuel

/-- Full length, then cap. Same charge as the early stop when the charge is
    `length + 1`. `visits` is the cells the walk looked at. -/
def chargeFull (cap : Nat) (xs : List Char) : Nat × Nat :=
  let visits := xs.foldl (fun n _ => n+1) 0
  (min (visits + 1) (cap + 1), visits)

def chargeEarly (cap : Nat) (xs : List Char) : Nat × Nat :=
  let rec visit (remaining count : Nat) (items : List Char) : Nat × Nat :=
    match items with
    | [] => (count + 1, count)
    | _ :: more =>
      match remaining with
      | 0 => (cap + 1, count + 1)
      | n + 1 => visit n (count + 1) more
  visit cap 0 xs

def admitsAt (fuel charge : Nat) : Bool := charge ≤ fuel

def check (name : String) (ok : Bool) : IO Bool := do
  if ok then
    IO.println s!"ok {name}"
    return true
  else
    IO.println s!"FAIL {name}"
    return false

def note (name : String) (n : Nat) : IO Unit :=
  IO.println s!"note {name} {n}"

def row (name : String) (ok : Bool) : String :=
  if ok then s!"ok {name}" else s!"FAIL {name}"

def main : IO UInt32 := do
  let p16 := textPrim 16 8
  let p200 := textPrim 200 8
  let pBig := textPrim 200000 8
  let p0 := textPrim 0 8
  let input := List.replicate 200000 'a'
  let full := chargeFull 16 input
  let early := chargeEarly 16 input
  let exact := stepCost p16
  let lines : List String := [
    row "arith-16" (arithCost 8 (.text (List.replicate 16 'a')) == 17),
    row "arith-200" (arithCost 8 (.text (List.replicate 200 'a')) == 201),
    row "step-16" (stepCost p16 == 17),
    row "step-200" (stepCost p200 == 201),
    row "step-big" (stepCost pBig == 200001),
    row "within-cap16-on-200" (stepCostWithin p200 16 == 17),
    row "within-cap17-on-200" (stepCostWithin p200 17 == 18),
    row "within-cap16-on-big" (stepCostWithin pBig 16 == 17),
    row "within-cap17-on-big" (stepCostWithin pBig 17 == 18),
    -- Fixture fault: cap one below the fuel makes the unaffordable step look exact.
    row "wrong-cap-admits-big" (admits 17 16 pBig == true),
    row "fuel-cap-refuses-big" (admits 17 17 pBig == false),
    row "exact-budget-admits" (admits 17 17 p16 == true),
    row "neighbor-refuses" (admits 16 16 p16 == false),
    row "check-refusal-state" (shape (runSpace sp 17 50 pBig) == 22),
    row "check-exact-state" (shape (runSpace sp 17 1000000 p16) == 11),
    row "check-neighbor-state" (shape (runSpace sp 16 1000000 p16) == 22),
    row "bounded-agrees-kernel" (early.1 == stepCostWithin pBig 16),
    row "agree-refuse-big" (agree 17 50 pBig),
    row "agree-exact" (agree 17 1000000 p16),
    row "agree-neighbor" (agree 16 1000000 p16),
    row "agree-empty" (agree 1 1000000 p0),
    row "agree-fuel0" (agree 0 5 p16),
    row "unbounded-same-charge" (full.1 == early.1),
    row "unbounded-more-visits" (full.2 == 200000 && early.2 == 17 && full.2 != early.2),
    -- Result-only control stays green. Visit control goes red on equality.
    row "result-only-misses-unbounded" (full.1 == early.1),
    row "visits-catch-unbounded" (full.2 != early.2),
    row "unit-low-long-both-refuse" (!(admitsAt 16 (stepCost pBig)) && !(admitsAt 16 (stepCost pBig - 1))),
    row "unit-low-exact-both-admit" (admitsAt 17 exact && admitsAt 17 (exact - 1)),
    row "unit-low-neighbor-detected" (!admitsAt 16 exact && admitsAt 16 (exact - 1)),
    row "unit-high-exact-detected" (admitsAt 17 exact && !admitsAt 17 (exact + 1))
  ]
  for line in lines do
    IO.println line
  note "shape-big-17" (shape (runSpace sp 17 50 pBig))
  note "shape-left-big-17" (shape (runSpaceLeft sp 17 50 pBig).1)
  note "credit-left-big" (runSpaceLeft sp 17 50 pBig).2
  note "shape-exact" (shape (runSpace sp 17 1000000 p16))
  note "shape-left-exact" (shape (runSpaceLeft sp 17 1000000 p16).1)
  note "credit-left-exact" (runSpaceLeft sp 17 1000000 p16).2
  note "shape-neighbor" (shape (runSpace sp 16 1000000 p16))
  note "shape-empty" (shape (runSpace sp 1 1000000 p0))
  note "credit-left-empty" (runSpaceLeft sp 1 1000000 p0).2
  if lines.any (fun line => line.startsWith "FAIL") then return 1 else return 0
