import Overlap
import EntropyReport
import Winner
import Boundary
import Generate
import Inspector
import Diagnostic
import Runner
import Revision
import Retention
import Review
import Shortage
import Routine
import Caller
import Lineage
import Synthesis

open Transform

open Lab Lean

private def natArg (s : String) : Except String Nat := do
  let some n := s.toNat? | throw s!"expected a natural number, got '{s}'"
  return n

private def opsOf (args : List String) : Except String (List Op) := do
  if args.length > 128 then throw "maximum 128 operations per program"
  args.mapM fun arg => do
    match arg.toList with
    | '+' :: ds => return .add (← natArg (String.ofList ds))
    | '-' :: ds => return .sub (← natArg (String.ofList ds))
    | _ => throw s!"expected +N or -N, got '{arg}'"

private def packet (j : Json) : Except String Packet := do
  let fields ← j.getObj?
  let p : Packet ← fromJson? (if fields.contains "prefer" then j else j.setObjVal! "prefer" (toJson (#[] : Array Nat)))
  if p.bound > 32 || p.menu.length > 128 || p.prefer.length > 128 ||
      p.observations.length > 256 then throw "enumeration limits exceeded"
  return {p with menu := p.menu.eraseDups.mergeSort}

private def trials (j : Json) : Except String Json := do
  let p ← packet j
  let target ← opsOf (← j.getObjValAs? (List String) "target")
  let budget ← j.getObjValAs? Nat "budget"
  if budget > 128 then throw "observation budget exceeds 128"
  let mut seedFuel := 0
  for (x,y) in p.observations do
    let (z,cost) ← observe target x
    unless z == y do throw "seed conflicts with supplied target"
    seedFuel := seedFuel + cost
  let oracle := observe target
  -- All plans receive the same packet. The target is visible only through
  -- the observation callback until after the three traces are determined.
  let plain ← investigate {p with prefer := []} oracle budget
  let guided ← investigate p oracle budget
  let ascending ← investigate p oracle budget true
  let audit := summarize target
  return Json.mkObj [("plain",plain), ("guided",guided), ("ascending",ascending),
    ("audit",summaryJson audit), ("inFamily",toJson (audit.debit ≤ p.bound && audit.credit ≤ p.bound)),
    ("seedFuel", toJson seedFuel), ("seedFits", toJson (survivors p).length)]

-- Decode a JSON tree of natural numbers and arrays, the complete encoding
-- for this fragment. Never evaluate arbitrary submitted code.
private def readCode : Nat → Json → Except String Reflect.Data
  | 0, _ => throw "code nesting limit"
  | n+1, .arr xs => return .arr (← xs.toList.mapM (readCode n))
  | _+1, x => return .nat (← x.getNat?)

private def batch (measure : List Op → Except String Json) (stdin : String) : Except String Json := do
    let cases ← (← Json.parse stdin).getArr?
    if cases.size > 128 then throw "maximum 128 cases"
    return Json.arr (← cases.mapM fun item => do
      let ops ← opsOf (← fromJson? item)
      match measure ops with
      | .ok r => pure r
      | .error e => pure (Json.mkObj [("error",toJson e),("source",item)]))

private def dispatch (args : List String) (stdin : String) : Except String Json := do
  match args with
  | ["discover"] => return toJson discoveryReport
  | ["overlap"] => Overlap.report (← fromJson? (← Json.parse stdin))
  | ["entropy", opening] => do
    let inputs ← (← Json.parse stdin).getArr?
    if inputs.size > 128 then throw "use 1..128 histories"
    let xs ← inputs.toList.mapM fun item => do opsOf (← fromJson? item)
    EntropyReport.report xs (← natArg opening)
  | ["controls"] => Diagnostic.controls
  | ["diagnose"] => Diagnostic.diagnose false
  | ["inspect", d] => Inspector.report (← natArg d)
  | ["inspect-successor"] => Inspector.successor ()
  | ["generate"] => Generate.report
  | ["verify-winner"] => Winner.verify ()
  | "run-winner" :: ops => Winner.reuse (← readCode 512 (← Json.parse stdin)) (← opsOf ops)
  | ["generated-code"] => Generate.generateCode
  | "generated" :: ops => Generate.probe (← opsOf ops)
  | ["generated-batch"] => batch Generate.probe stdin
  | ["alternative-batch"] => batch Generate.alternative stdin
  | "boundary" :: x :: ops => return Boundary.report (← opsOf ops) (← natArg x)
  | ["payload", n] => Inspector.payload (← natArg n)
  | ["successor"] => Diagnostic.diagnose true
  | "reuse" :: rest => Diagnostic.reuse (← readCode 512 (← Json.parse stdin)) (← opsOf rest)
  | "improve" :: rest => Diagnostic.compare (← opsOf rest)
  | "stress" :: rest => Diagnostic.stress (← opsOf rest)
  | ["retention"] => return History.report
  | ["routine"] => routineReport
  | ["caller"] => Caller.report
  | ["caller", q] => Caller.probe q
  | "trace" :: rest => Lineage.report (← opsOf rest) (← Json.parse stdin)
  | ["synthesis"] => return Synthesis.report
  | "synthesize" :: split :: x :: rest =>
    Synthesis.check (← opsOf rest) (← natArg split) (← natArg x)
  | ["calculator"] => Routine.context none
  | ["calculator", q] => Routine.context (some q)
  | "shortage" :: x :: rest => shortageReport (← opsOf rest) (← natArg x)
  | "review" :: rest =>
    let [src, dst] := rest.splitOn "--" | throw "separate the two programs with --"
    review (← opsOf src) (← opsOf dst)
  | ["revise", bound] =>
    let j ← Json.parse stdin
    let p ← packet j
    let b ← natArg bound
    let extra ← j.getObjValAs? (List (Nat × Nat)) "extra"
    if b < p.bound || b > 32 || p.observations.length + extra.length > 256 then
      throw "revise requires the same or larger bound through 32 and at most 256 observations"
    return Revision.report p b extra
  | ["challenge", bound] =>
    let p ← packet (← Json.parse stdin)
    let wider ← natArg bound
    if wider ≤ p.bound || wider > 32 then throw "challenge needs a larger bound at most 32"
    -- Retrospective policy. Prefer questions that also split the wider
    -- family well, but keep the original constraints and stopping rule.
    let alt := {p with bound := wider}
    let rivals := survivors alt
    let scores := p.menu.map fun x =>
      Inquiry.Score.mk (Inquiry.worst rivals Summary.apply x) (p.prefer.idxOf x) x
    let order := (scores.mergeSort fun a b => decide (a.le b)).map (·.input)
    return Json.mkObj [("original", advise p), ("alternative", advise alt),
      ("widerTieBreak", advise {p with prefer := order})]
  | ["ask"] => return advise (← packet (← Json.parse stdin))
  | ["trial"] => trials (← Json.parse stdin)
  | "certify" :: rest =>
    let source ← opsOf rest
    let data ← readCode 512 (← Json.parse stdin)
    let some candidate := certify source data
      | throw "rejected: outside the program fragment or disagrees with the source"
    if candidate.length > 128 then throw "maximum 128 operations per program"
    return Json.mkObj [("status", "certified-final-balance"), ("replacement", toJson (spelling candidate))]
  | "compare" :: rest =>
    let [src, dst] := rest.splitOn "--" | throw "separate the two programs with --"
    comparePrograms (← opsOf src) (← opsOf dst)
  | "run" :: x :: rest =>
    let (y,used) ← observe (← opsOf rest) (← natArg x)
    return Json.mkObj [("output",toJson y), ("fuel",toJson used)]
  | "optimize" :: rest =>
    let ops ← opsOf rest
    optimize ops [0, 1, 3, 7, 12, 100]
  | _ => throw "unknown command, see ./lab.sh --help"

-- Timing is observational. Keep it out of deterministic evidence snapshots.
private def benchmark : IO Json := do
  let mut rows := #[]
  for i in [:10] do
    let modes := ["before", "after", "search"].rotateLeft (i % 3)
    for mode in modes do
      let count := if mode == "search" then 8 else 160
      let start ← IO.monoNanosNow
      let mut total := 0
      for j in [:count] do
        let cost ← IO.ofExcept (Routine.bench mode (j+i))
        total := total + cost
      let elapsed := (← IO.monoNanosNow) - start
      if i != 0 then
        rows := rows.push <| Json.mkObj [("mode",toJson mode), ("batches",toJson count),
          ("fuel",toJson total), ("nanoseconds", toJson elapsed)]
  return Json.arr rows

def main (args : List String) : IO UInt32 := do
  if args == ["inspection-time"] then
    IO.println (← Inspector.benchmark 9).compress
    return 0
  if args == ["benchmark"] then
    IO.println (← benchmark).compress
    return 0
  let input ← if ["ask", "trial", "challenge", "revise", "certify", "trace", "reuse", "generated-batch","alternative-batch","run-winner","entropy","overlap"].contains (args.headD "") then
    (← IO.getStdin).readToEnd else pure ""
  match dispatch args input with
  | .ok result => IO.println result.compress; return 0
  | .error err => IO.eprintln err; return 1
