---
spike_id: reflect
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26T00:00:00Z
time_spent_min: 30
verdict: go
version-pinned: homoiconic@3122521938cc8c953b0915eb0a52740af8a836f3, leanprover/lean4:v4.35.0
---

# Spike: cap the text and codes charge without changing it

## Claim Tested

For `text` and `codes` (operations 7 and 8) in homoiconic `3122521938cc8c953b0915eb0a52740af8a836f3`, `arithCostWithin` returns `min (length + 1) (cap + 1)` but the compiled function still walks the whole list. A count that stops after `cap + 1` cells returns the same charge. On a list of 200,000 cells and a cap of 16, that stop is cheaper than `List.length` when both are actually called. Agreeing about the charge is a separate fact from the cost of finding it.

## Minimal Test

`ChargeProbe.lean` imports `Reflect.Arith` from a `git archive` of that commit. It proves `boundedLenCharge` and a tail-recursive `boundedLenTR` equal `min (length + 1) (cap + 1)`, then rewrites with the kernel theorem `arithCostWithin_eq` so the equality is about `arithCostWithin` for operations 7 and 8 on both texts and arrays. A control, `alwaysOne`, is checked and must disagree on a 4-cell text. The executable builds a 200,000-cell list at run time and times 20 calls. Separately, the archive's `reflectCostBench` runs the compiled `runPriced` path. `lake build` finished on Lean 4.35.0. Generated C for that bench calls `runPricedWithin` from `main`, and that calls `arithCostWithin`. For a non-`equal` operation the C calls `arithCost`, which calls `List.lengthTR`.

## Evidence

Kernel source at the pin:

- `kernel/Reflect/Arith.lean`: operations 7 and 8 cost `t.length + 1` or `xs.length + 1`. `arithCostWithin` uses `minWeightGo` only for operation 5. Every other operation is `min (arithCost n d) (cap + 1)`.
- `kernel/Reflect/RunUntil.lean`: `@[csimp] theorem runPriced_eq_within` replaces `runPriced` with `runPricedWithin`. That theorem is about the returned state, not about how many cells the charge reads.

Probe checks, all from one run: admitted length 4 at cap 100 returns 5; length 8 at cap 8 returns 9; length 9 at cap 8 returns 9; length 200,000 at cap 16 returns 17. The same 17 comes from `arithCostWithin 8` on that text. An array of four numbers at cap 3 returns 4. `alwaysOne` returned 1 against the kernel's 5.

Cell visits of the recursive counter: length 8 at cap 8 visits 8 (the whole list); length 9 at cap 8 visits 9 (the whole list, because `cap + 1` cells is the whole list); length 200,000 at cap 16 visits 17 against a full length of 200,000. Saving starts only when the list is longer than `cap + 1`. On the boundary, the bounded count and `List.length` look at the same cells.

Direct timings of 20 queries on the 200,000-cell list, cap 16, same accumulator 340. First run: kernel `arithCostWithin` 5,417,958 ns; tail-recursive stop 865,625 ns. Second run of the same binary: kernel 5,432,333 ns; tail-recursive 901,625 ns; the non-tail recursion 1,292 ns. Two thousand queries on a 4-cell list, cap 1000, accumulator 10,000. First run: kernel 31,625 ns; tail-recursive 18,333 ns. Second run: kernel 32,708 ns; tail-recursive 18,833 ns. The process resident set for the whole probe, including building the list, was 17,235,968 bytes. This is not an allocator profile of the kernel.

`reflectCostBench` prints `ended=budget` both when fuel is spent by cheap steps and when one step is refused, because a refusal returns the same `.running` state. At 2,000,000 cells the coarse clock reported 9 ms for `codes-text` at budget 20, 9 ms for `codes-text` at budget 3, 9 ms for `equal-text` at budget 20, and 9 ms for `equal-text` at budget 3. `text-arr` at 2,000,000 and budget 20 reported 11 ms. Dropping the budget and switching to `equal` did not change that millisecond. A 16-cell `codes-text` at budget 20 reported 0 ms and 839.6 ns/unit. These whole-program numbers do not isolate the charge query. The bench builds the literal before the clock, and something inside `runPriced` still takes one pass that grows with the text for both operations.

The structural recursion's 1,167 ns reject time is not used as a speed claim. It is the same function as the visit counter, and the visit count is the evidence that it stops. The tail-recursive loop is the timing comparison, because its C is a `goto` that returns when the remaining cap hits zero.

## Verdict: go

`boundedLenTR` is a checked replacement for the text and codes *charge*: the proof is about `arithCostWithin`, the executable agrees on admit, exact boundary, one-past boundary, and a large refusal, and the direct call is faster on the large refusal in this run (about 5.42 ms versus 0.87 ms for 20 queries). It does not make `reflectCostBench` faster. The csimp proof that `runPriced` equals `runPricedWithin` does not say the charge is cheap to compute. A stored length on `Data.text` was not built. Patching `arithCostWithin` inside homoiconic was out of scope, so the runner still walks the list.

## Limits

- One machine, one run of each timed case. The bench clock is whole milliseconds, so the 9 ms figures are coarse.
- No separate allocation trace of `List.length` versus the early stop. The resident-set numbers include the whole process.
- `equal`'s `minWeightGo` is already bounded in source, but this bench did not show a cheaper whole-program refusal. The extra linear pass was not identified.
- The probe's list is a Lean `List Char` passed straight to `arithCostWithin`. It is not a timed run of the surface parser, the compiler, or `runPriced`.
- Naive recursion that is not tail-recursive is a bad replacement even though its answers match: the tight comparison is `boundedLenTR` against `List.lengthTR`.
