-- The runner assembles this search program in scratch. Certificates are
-- separate Lean files without any of the search implementation.
def main (args : List String) : IO Unit := do
  let [op] := args | throw <| IO.userError "expected operator"
  let defs ← IO.FS.readFile "Definitions.lean"
  IO.FS.writeFile (op ++ ".lean") (defs ++ (← Folds.emit op))
  if op != "max" then return
  IO.FS.writeFile "Characterization.lean" (← Folds.requirements)
  IO.FS.writeFile "Order.lean" ((← Actions.emit) ++ (← IO.FS.readFile "Examples.lean"))
  Guards.checkOracle "observations"
  let traces ← Guards.run (← IO.FS.lines "guide.txt").toList
  IO.FS.writeFile "Traces.lean"
    ((← IO.FS.readFile "Model.lean") ++ traces ++ (← IO.FS.readFile "TraceExamples.lean"))
