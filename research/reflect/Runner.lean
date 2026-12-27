import Transform.Receipt
import Discovery
import Transform.Composition
import Experiment
import Transform.Meter
import Surface.Read

open Transform

namespace Lab
open Reflect Lean

-- The proposal is a Reflect program. The proof checker for its proposals
-- doesn't depend on this particular program, or on its method of search.
def guestText := include_str "condense.hom"

-- The inputs to the synthesized Reflect lambda are bound, f(0), f(bound).
-- They occupy stack indices 2, 1, 0 respectively. Its output is [debit,credit].
private def emitExpr : Discovery.Expr → Reflect.Term
  | .bound => .var 2
  | .first => .var 1
  | .last => .var 0
  | .add a b => .prim (.lit (.nat 0)) (.cons (emitExpr a) (.cons (emitExpr b) (.lit (.arr []))))
  | .sub a b => .prim (.lit (.nat 1)) (.cons (emitExpr a) (.cons (emitExpr b) (.lit (.arr []))))

def parseGuestFrom (source : String) : Except String Reflect.Term := do
  let some (debit, credit) := Discovery.selected | throw "no fitting expression pair"
  let pair := Reflect.Term.cons (emitExpr debit) (.cons (emitExpr credit) (.lit (.arr [])))
  let infer := Reflect.Term.lam (.lam (.lam pair))
  return .app (← Surface.read source.toUTF8) infer

def parseGuest := parseGuestFrom guestText

def call (term : Reflect.Term) (arg : Data) (fuel : Nat) : Except String (Data × Nat) := do
  match metered fuel (load (Reflect.compile (.app term (.lit arg)))) with
  | (.halted (.value (.data d)), used) => return (d, used)
  | (.running .., used) => throw s!"budget exhausted ({used}/{fuel} charged)"
  | (.halted _, _) => throw "unexpected result, expected data"
  | (.fault, _) => throw "machine fault"

def observe (ops : List Op) (x : Nat) : Except String (Nat × Nat) := do
  let (.nat y, cost) ← call (program ops) (.nat x) 5000000
    | throw "expected a numeric observation"
  return (y, cost)

def spelling (ops : List Op) := ops.map fun
  | .add n => s!"+{n}"
  | .sub n => s!"-{n}"

partial def codeJson : Data → Json
  | .nat n => toJson n
  | .arr ds => Json.arr (ds.map codeJson).toArray
  | _ => Json.null -- unreachable for a decoded balance program

def comparePrograms (src dst : List Op) : Except String Json := do
  let data := reify (program dst)
  let b := max (withdrawals src) (withdrawals dst)
  if (certify src data).isSome then
    return Json.mkObj [("status", "equivalent"), ("tested", toJson [0,b])]
  let x := if execute src 0 != execute dst 0 then 0 else b
  let (y, _) ← observe src x
  let (z, _) ← observe dst x
  if y == z then throw "internal error: no witness for rejection"
  return Json.mkObj [("status", "different"), ("input", toJson x),
    ("source", toJson y), ("proposal", toJson z)]

def optimize (ops : List Op) (samples : List Nat) (fuel : Nat := 5000000) :
    Except String Json := do
  let guest ← parseGuest
  let input := reify (program ops)
  let (.arr [proposal, .nat bound, .nat lo, .nat hi], overhead) ← call guest input fuel
    | throw "guest protocol error"
  let some result := checkReceipt input (.arr [proposal, .nat bound, .nat lo, .nat hi])
    | throw "rejected untrusted code"
  unless certify ops proposal == some result do throw "independent equivalence check failed"
  -- A semantically correct but long program does not earn a minimality claim.
  unless result == compress ops do throw "proposal differs from the shortest normal form"
  unless bound == withdrawals ops && lo == execute ops 0 && hi == execute ops bound do
    throw "guest supplied an invalid observation record"
  let costs ← samples.mapM fun x => do
    let (a, before) ← observe ops x
    let (b, after) ← observe result x
    unless a == b && a == execute ops x do throw "execution mismatch"
    return Json.mkObj [("input", toJson x), ("output", toJson a),
      ("before", toJson before), ("after", toJson after)]
  return Json.mkObj [
    ("status", "certified-final-balance"), ("source", toJson (spelling ops)),
    ("replacement", toJson (spelling result)), ("reflectData", codeJson proposal),
    ("probes", toJson (if bound == 0 then [(0,lo)] else [(0,lo),(bound,hi)])),
    ("totalChange", toJson (ledger ops).total), ("lowestPrefix", toJson (ledger ops).low),
    ("guestFuel", toJson overhead), ("runs", toJson costs)]

-- Ask only at the supplied inputs. In particular, never execute a
-- requestOnly suggestion. Supply the hidden function separately.
def investigate (p : Packet) (oracle : Nat → Except String (Nat × Nat))
    (budget : Nat) (ascending := false) : Except String Json := do
  let mut ms := survivors p
  let mut trace := #[]
  let mut obs := p.observations
  for _ in [:budget] do
    if ms.length ≤ 1 then break
    let some x := nextQuestion p ms ascending | break
    let (y,cost) ← oracle x
    let next := Inquiry.retain ms Summary.apply x y
    obs := (x,y) :: obs
    let derived := if next.isEmpty then [] else p.menu.filter fun i =>
      !Inquiry.unanimous ms Summary.apply i && Inquiry.unanimous next Summary.apply i && i != x
    trace := trace.push <| Json.mkObj [
      ("asked", toJson x), ("answer", toJson y), ("fuel", toJson cost),
      ("before", toJson ms.length), ("after", toJson next.length), ("newlySettled", toJson derived)]
    ms := next
  return Json.mkObj [("steps", Json.arr trace), ("remaining", toJson (ms.map summaryJson)),
    ("frontier", advise {p with observations := obs} ascending)]

end Lab
