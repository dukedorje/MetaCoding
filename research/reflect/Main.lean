import Runner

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
  for (x,y) in p.observations do
    unless (← observe target x).1 == y do throw "seed conflicts with supplied target"
  let oracle := observe target
  -- All plans receive the same packet. The target is visible only through
  -- the observation callback until after the three traces are determined.
  let plain ← investigate {p with prefer := []} oracle budget
  let guided ← investigate p oracle budget
  let ascending ← investigate p oracle budget true
  let audit := summarize target
  return Json.mkObj [("plain",plain), ("guided",guided), ("ascending",ascending),
    ("audit",summaryJson audit), ("seedFits", toJson (survivors p).length)]

private def dispatch (args : List String) (stdin : String) : Except String Json := do
  match args with
  | ["ask"] => return advise (← packet (← Json.parse stdin))
  | ["trial"] => trials (← Json.parse stdin)
  | "compare" :: rest =>
    let [src, dst] := rest.splitOn "--" | throw "separate the two programs with --"
    comparePrograms (← opsOf src) (← opsOf dst)
  | "run" :: x :: rest =>
    let (y,used) ← observe (← opsOf rest) (← natArg x)
    return Json.mkObj [("output",toJson y), ("fuel",toJson used)]
  | "optimize" :: rest =>
    let ops ← opsOf rest
    optimize ops [0, 1, 3, 7, 12, 100]
  | _ => throw "expected optimize OPS, compare OPS -- OPS, run INPUT OPS, ask or trial"

def main (args : List String) : IO UInt32 := do
  let input ← if args == ["ask"] || args == ["trial"] then
    (← IO.getStdin).readToEnd else pure ""
  match dispatch args input with
  | .ok result => IO.println result.compress; return 0
  | .error err => IO.eprintln err; return 1
