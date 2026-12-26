---
spike_id: reflect
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26T00:00:00Z
time_spent_min: unmeasured
verdict: go
version-pinned: homoiconic@3122521938cc8c953b0915eb0a52740af8a836f3, leanprover/lean4:v4.35.0
---

# Spike: the codes charge can stop early inside the runner

## Claim Tested

For `text` and `codes` (operations 7 and 8) in homoiconic `3122521938cc8c953b0915eb0a52740af8a836f3`, `arithCostWithin` is `min (length + 1) (cap + 1)` and the compiled charge still walks the list. A count that stops after `cap + 1` cells is the same charge. Calling that count from `runPricedWithin` on a `codes` step, through an `Ops` table whose `cost` is still `arithCost`, is cheaper on a long text the budget cannot pay for. A short text the budget can pay for does not show that gap. Agreeing about the charge is separate from the time to find it.

## Minimal Test

`ChargeProbe.lean` proves `boundedLenTR` and `boundedCounted`'s visit count. The visit count is `min length (cap + 1)`. The executable returns 1 if any check prints `FAIL`.

`RunnerBench.lean` builds the same `codes` loop the kernel bench uses, with the text already in the loaded state. `seekWork` steps with `arithOps` until `stepCost` is above 1. That step's charge is 5 for length 4, 17 for length 16, and 80001 for length 80000. `candOps` uses `boundedLenTR` for operations 7 and 8 and `arithCostWithin` otherwise. `candCostWithin_eq` rewrites with `boundedLenTR_eq` and `arithCostWithin_eq`. Both runners are `@runPricedWithin` on that table. `csimp` rewrites `runPriced`, not this call.

The clock sits in `timeOnce` with the call. An earlier loop timed a ref swap because the pure call was lifted out; those zeros are not measurements. Two warmup calls are dropped. The reported figure is the median of five rounds. The same loaded state is passed on every call.

## Evidence

Checks that passed, from `evidence.log`:

- Charges agree on a 4-cell admit (5), a list as long as the cap (9 at cap 8), one past it (9), and a 200,000-cell refusal (17). An array of four numbers at cap 3 returns 4.
- `alwaysOne` returns 1 against the kernel's 5.
- Visit counts: 8 of 8 at the boundary, 9 of 9 one past it, 17 of 200,000 on the refusal. `boundedCounted_visits` is the general statement.
- On the loaded `codes` step, both tables refuse budget 16 when the charge is 80001 or 17, and both leave that charge in place. Budget 4 on a charge of 5 also stays. Budget 5 takes the step: the next charge is 1, and both tables land on tag 5.
- Direct charge, 20 queries, 200,000 cells, cap 16, accumulator 340: kernel `arithCostWithin` 5,588,500 ns; `boundedLenTR` 667 ns. The non-tail recursion printed 1,167 ns. That figure is not a speed claim. Its C is not the loop under test.
- Runner, median of five, length 80000, budget 16, 12 refusals of the sought `codes` step: kernel table 1,246,417 ns; candidate table 500 ns. Length 4, budget 5, 40 paid steps: kernel 7,500 ns; candidate 7,291 ns.
- `runCheap` returned a different accumulator (120 against 150) in 1,375 ns for 30 calls. It is not an `Ops` table. `costWithin_eq` would be false for it.
- Generated C for this executable: `runCand`'s `stepCostWithin` calls `candCostWithin`, and that calls `boundedLenTR` on a text and on an array for operations 7 and 8.

## Verdict: go

On this `codes` step, the candidate table matches the kernel table on admit, on an exact boundary refusal, on a one-cell-past refusal, and on an 80,000-cell refusal, and the refusal itself is cheaper in this run (about 1.25 ms versus 500 ns for 12 calls). The paid 4-cell step is not cheaper. The proof that the charges agree does not by itself make the runner faster. The stock `reflectCostBench` executable still calls the original table, so it was not used as the comparison.

## Limits

- One machine. Five timed rounds after two warmups. The 500 ns candidate sample is twelve early stops and sits near the clock noise. The kernel sample, 1.25 ms, is the stable side of the comparison.
- No allocation trace. The resident set of the charge probe includes building the list.
- The timed state is the loaded machine sitting on `codes`, not a cold start and not `reflectCostBench`'s whole loop from the first instruction. Seeking to that step uses the kernel charge once, before the clock.
- Runtime tests sample tags and charges. The independent Lean theorem below covers equality of returned states.
- `boundedLenTR` lives in this spike's table. homoiconic is unchanged. Nothing here is a gain for the rest of the host.
- The non-tail recursive timer in `ChargeProbe.lean` can print a tiny number. Ignore it. The tail-recursive function and `runCand` are the comparison.


## Independent check and correction

`runCand_eq` in [RunnerBench.lean](RunnerBench.lean) proves equality of
the full runner result for **every state and fuel** in this model.
The cost functions agree at every argument. The two operation tables
therefore agree by function extensionality and proof irrelevance.
Lean 4.35.0 reports `propext` and `Quot.sound`. This is separate from
the timing claim and from correctness of compiled machine code.

A reader found that the original direct helper timing charged the last
candidate for freeing the list. The replay now consumes both lists
after the timers, and checks each timed runner accumulator. The recorded
figures use the corrected build. The large refusal demonstrates an
opportunity to avoid a linear walk. The sample near clock resolution
cannot support a precise multiplier or a whole-application claim.

Run `sh docs/spikes/reflect/repro-command.sh` from the repo root with
a sibling homoiconic clone containing the pin, or set `HOMOICONIC` to its
path. The runner builds in scratch from the pin.
