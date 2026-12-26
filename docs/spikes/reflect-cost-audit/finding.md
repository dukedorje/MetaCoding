---
spike_id: reflect-cost-audit
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 15
verdict: go
version-pinned: homoiconic@3122521938cc8c953b0915eb0a52740af8a836f3, python3, lean toolchain not invoked
---

# Spike: measuring Reflect can change the conclusion

## Claim Tested

The act of measuring a Reflect charge can change what a later reader concludes, even when the returned value matches. Output and fuel exhaustion are separate from cells visited, storage, and time. A result-preserving full walk and a one-unit accounting error are different faults. Each is invisible to at least one meter.

## Minimal Test

`audit.py` is a fixture, not a homoiconic binary. No lake build. Text and codes in the pinned kernel charge `length + 1`, or `cap + 1` when that is smaller (`arithCost` / `arithCostWithin` at `3122521938cc8c953b0915eb0a52740af8a836f3`). The fixture uses that shape on a flat list.

Ordinary `bounded` stops after `cap + 1` cells. `hidden_full` walks every cell and then returns the same capped charge. `decide` takes a step when `charge + skew <= fuel`. Skew 0 is ordinary. Skew 1 refuses the case `charge == fuel` and leaves the walk unchanged.

The pin check reads `HoldProof.lean` and `RunUntil.lean` from that commit with `git show`. It checks that `runSpaceLeft_fst` equates `(runSpaceLeft ...).1` with `runSpace`, and that `runPriced_eq_within` is present. It does not compile them.

Timing protocol, fixture only: two warmup calls dropped, then the median of seven `perf_counter_ns` samples. The clock and the call sit in one function. List length 200000, cap 16, exact fuel 17. Identity is two ordinary samples. A hidden-full median under five times the ordinary median fails the run. The two decisions must disagree, and their median ratio must stay under 10. That bound is a negative control for "the timer separated a comparison," not a claim that the times are equal.

## Evidence

From one run of `sh docs/spikes/reflect-cost-audit/repro-command.sh` (`evidence.log`):

- Bounded charge 17, 17 cells. Hidden-full charge 17, 200000 cells.
- Fuel 17 takes under skew 0 and refuses under skew 1. Fuel 18 still takes with the skew. Fuel 16 still refuses without it. The short list (length 4) still charges 5 and visits 4.
- Two ordinary samples: charge 17, 17 visits, median 416 ns both times (ranges 375–500 ns and 375–417 ns).
- Hidden-full median 4,498,875 ns (range 4,431,041–4,883,583 ns), same charge 17, 200000 visits.
- Decisions: take at 125 ns, refuse at 84 ns, ratio 1.49. Both sit near the clock. The timer did not separate them.
- Pin check printed the commit and the two theorem names.

`runSpaceLeft_fst` says the measured run's first component is `runSpace`. The cell count is the second component of `runSpaceLeft` and is not that equality. `runPriced_eq_within` equates the two runners after `stepCostWithin_eq`. A slower `costWithin` that still returns `min(cost, cap+1)` keeps that equality and changes the walk. A comparison that refuses when the charge equals the fuel changes the state the theorem is about.

Prior runner evidence in `docs/spikes/reflect/` (commit `8335c4e`) is a different executable. This spike does not rerun it and does not change those files.

## Verdict: go

On this fixture the two faults split the meters. Charge agreement and the projection's first component accept the full walk and reject the one-unit skew. The visit count does the opposite. The fixture timer separated the full walk (about 4.5 ms against 416 ns) and did not separate the skew (125 ns against 84 ns). A conclusion that used only one of those meters would miss one fault. That is the sense in which measuring changes the conclusion.

No performance conclusion about the pinned kernel. This process did not compile it, so the binary's provenance is unknown. The 416 ns and 4.5 ms figures are the fixture. They are not `reflectCostBench` and not `runPricedWithin`.

## Undetected here

- Storage. Neither fault allocates a structure this script measures. A resident-set reading would not name them.
- The visit count misses the skew. The charge misses the full walk.
- The decision timer misses the skew. The ratio 1.49 is inside the control bound and both samples are tens of nanoseconds.
- `runSpaceLeft_fst` and `runPriced_eq_within`, as checked, do not mention cells or time. They do not catch the full walk. They would be the wrong tool for a "measurement is free" reading.
- A one-cell change that is not exactly at the fuel, and a walk that stops at the same bound, are outside the two seeded faults. The under-budget and over-budget checks only show those neighbours still agree.

## Limits

- One machine, one process, seven rounds. The identity medians matched. That is not a calibration of the clock below a few hundred nanoseconds.
- The fixture is Python over a list. It does not import `Reflect.Hold`, build a `State`, or run Lean 4.35. The theorem text is from `git show` of the pin.
- No fresh reader was asked in this process. The two faults are the ones named in the node: a hidden full charge, and an off-by-one at exact budget. An independent reader is still the orchestrator's.
- Scheduling against other Reflect benchmarks was by not launching a kernel build or `runnerBench`. It was not a measurement of machine load.
