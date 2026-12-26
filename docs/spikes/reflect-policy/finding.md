---
spike_id: reflect-policy
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 11
verdict: no-go
version-pinned: homoiconic host/out/run --interp=0 (binary present, build provenance not checked); host policy.py frozen
---

# Spike: a data policy does not improve its own experiment

## Claim Tested

Can a program represented as data improve its own choice of experiment without moving the goal?

The measured claim is narrower than that sentence. Policy data is only a permutation of the eight probes `[1,2,4,8,16,32,64,128]`. A fixed host may emit two successors. The judge, the training masks, and the revision rule stay outside the permutation.

## Minimal Test

Start from `[1,2,4,8,16,32,64,128]`. On the 23 published training masks, generation `g` keeps the first `g` probes and counts how often each later probe meets a mask the prefix missed. Every match counts, including matches after the first hit. The host moves the highest count to slot `g`. Ties keep the earlier position. The judge charges the number of probes tried through the first hit, or 8 when none hit. Malformed permutations are rejected.

`repro-command.sh` reruns `policy.py`, writes `orders.json` and `results.json` only in fresh scratch, compares the orders to the freeze, and checks rejection plus a rebuild of generation 2. It does not open a holdout. `judge.py holdout.json` is the hook for a later reader. The holdout commitment recorded here is `f4093879972499bac6362b9e252089f3b90fc9909e39167dac62009a9bb14c09`. This run did not read those cases.

`examples/code.hom` at homoiconic `3122521938cc8c953b0915eb0a52740af8a836f3` is the three-line quote/interpret program whose SHA-256 is `a045b05eed113890b517cff860942e2a351bec6d23a07f1df224a584dd7dae47`. This follow-up does run a quoted promoter. No Lean process was started. The judge and the training masks stay in the Python host. The choice of which probe moves is a Reflect term.

## Evidence

Lineage (`orders.json`):

| generation | order | training charge |
| --- | --- | --- |
| frozen | 1, 2, 4, 8, 16, 32, 64, 128 | 104 |
| successor | 64, 1, 2, 4, 8, 16, 32, 128 | 78 |
| second | 64, 16, 1, 2, 4, 8, 32, 128 | 63 |

Generation-0 counts on all 23 masks: 1→1, 2→1, 4→5, 8→5, 16→8, 32→9, 64→10, 128→4. The host promotes 64. Generation-1 counts on the 13 masks that miss 64: 1→1, 2→1, 4→3, 8→2, 16→6, 32→3, 128→2. The host promotes 16. Match tests: 184 then 91, 275 in total. Eligible sets: 23 then 13.

Controls on the same 23 masks:

| account | charge |
| --- | --- |
| reversed start | 75 |
| static promotion of the two best generation-0 counts, no recomputation: 64, 32, 1, 2, 4, 8, 16, 128 | 75 |
| exact-case cache (not a permutation) | 30 |
| best permutation found by checking all 40320 orders | 63, and 720 orders share it |

The second order is one of those 720 training optima. The first successor, at 78, is worse than both the reversed order and the static promotion. Training charges fall 104 > 78 > 63, and only the second order beats reverse and static. That is one split.

Search and check time on this run: proposing generation 1 took about 2e-5 s, generation 2 about 1e-5 s, rescoring the lineage about 3e-5 s, the four controls about 4e-5 s, and the 40320-order enumeration 0.42 s. There is no separate compile step. These are host timings, not Reflect kernel charges.

Counterexamples and limits:

- Rebuilding generation 2 from generation 1 matches the emitted order. Duplicate, short, and foreign-bit permutations are rejected. The original order is accepted.
- Dropping training mask 0 leaves the frozen order unchanged and cuts its charge from 104 to 96. A cheaper score can be a change of the measured set.
- Training without the ten masks that meet bit 64 promotes 16 first, not 64. The successor depends on which cases the host was allowed to count.
- Counting only the judge's first hit, instead of every match, ranks the probes differently from the two-highest static rule (`first_hit_only_differs` is true). The revision rule is part of the result.
- Charging until the second hit, a different meter, still orders the three charges 160, 154, 149. The gaps shrink. The goal was not held fixed under that meter.
- The cache charge 30 is below every permutation, including the training optimum 63. Memorizing the mask is not a legal policy, and it would not transfer to an unseen mask with a new bit pattern.
- The permutation does not contain the revision rule, the judge, or the training list. A later Reflect run, below, does contain the revision rule as a quoted function. The permutation alone still does not choose.
- Prerequisites still bound the reading. `8335c4e` equates priced-runner state, not a search gain. `c660a3d` keeps the meter outside the successor. `f7158f5` checks one pooling law, not a general advantage. `e621cca` found no decision gain on four already-correct cases. This spike does not reopen those claims.
- Holdout utility is unmeasured. The narrow bar was strictly decreasing charges that beat reverse and static on both splits. One split is missing, so that bar is not met.

## Reflect execution

`reflect/promote.hom` quotes a three-argument chooser. The host does not pick the index. It only supplies the coverage lists already implied by the published masks: generation 0 is `[1,1,5,5,8,9,10,4]` over 23 masks, and generation 1 is `[1,1,3,2,6,3,2]` over the 13 masks that miss bit 64. The program splices the retained prefix and the remaining probes in as data (`[2, d]`) outside the quotation, interprets that code, unwraps `[0, [1, order]]`, and interprets a second successor built from the first order. `reflect/check.py` recomputes those counts, refuses a drifted literal, and compares the runner's list with `orders.json`.

One run of `host/out/run --interp=0 reflect/promote.hom 5000000` printed:

`[[64, 1, 2, 4, 8, 16, 32, 128], [64, 16, 1, 2, 4, 8, 32, 128], [1, 2, 4], [2, 1, 4], [4, 1, 2], [16, 1, 2, 4, 8, 32, 64, 128]]`

The first two lists are generations 1 and 2 of the frozen file. `[1, 2, 4]` is an all-tie input and keeps the earliest probe. `[2, 1, 4]` moves a strictly later maximum. `[4, 1, 2]` is the same tie under a walker that treats equality as a reason to move, so the stable rule is doing the work. `[16, 1, 2, 4, 8, 32, 64, 128]` is the generation-0 choice on the 13 masks that do not meet bit 64 (`[1,1,3,2,6,3,0,2]`). SHA-256 of `promote.hom` for that run was `1961ab4f75db4ae880991bdb595fa932ee90cb94bf0edf12ae20588c3c89f045`. Process wall time was about 0.03 s. The runner did not report fuel used. The budget 5000000 is a ceiling, not a measured kernel charge. Candidate examinations visible in the source are the tail lengths 8 and 7. That is not a separate meter.

The quoted chooser reproduces the frozen lineage. It does not change the training charges 104, 78, 63, and it was not shown the holdout. Generation 1 still loses to reverse and to static promotion on the training split. No improvement claim is added.

## Verdict: no-go

A fixed host can rewrite a probe permutation so that, on the masks it counted, the second order costs 63 instead of 104 and matches an enumerated training optimum. That is not a program improving its own choice of experiment. The chooser stayed outside the data, the first rewrite lost to reverse and to a no-recompute promotion, and the gain is untested on the committed holdout. No improvement claim is made.

## Why the Hypothesis Is Wrong

Moving the chooser into a quoted function does not make the permutation the agent. The function still receives counts from a host that saw the training masks, and a different count list promotes 16 instead of 64. The same orders still fail the narrow bar: charges fall on the training split, generation 1 does not beat reverse or static, and the holdout was not read. A gain that needs that host, that slice, and an unseen split is not yet an improvement of the experiment.

## Recommended Replan

After `orders.json` is frozen, run `python3 judge.py` on the committed holdout and publish those three charges next to 104, 78, and 63. Keep the original order in the file. If the second order fails to beat reverse and static on that split, or the charges stop falling, leave the training optimum as a counterexample to transfer. The Reflect promoter now matches that frozen file. It does not replace the holdout reading. The host runner's provenance was not checked, and this run did not meter kernel fuel.
