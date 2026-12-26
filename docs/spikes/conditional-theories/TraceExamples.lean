-- A tie on a lower rank is irrelevant. Both writes lose to the incumbent.
example : traceOf .payload false (2,7) [(1,4), (1,9)] = [7,7] ∧
          traceOf .payload true  (2,7) [(1,4), (1,9)] = [7,7] := by decide

-- Same final payload, different prefix. A trace guard would be too strong
-- for an observer that only reads the end.
example : traceOf .payload false (1,7) [(1,9), (2,4)] = [7,4] ∧
          traceOf .payload true  (1,7) [(1,9), (2,4)] = [9,4] := by decide

-- Replaying exactly the same event preserves payload but changes acceptance.
example : traceOf .accepted false (1,7) [(1,7)] = [0] ∧
          traceOf .accepted true  (1,7) [(1,7)] = [1] := by decide
