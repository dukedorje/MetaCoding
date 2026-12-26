---
spike_id: discover-operations
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
verdict: go
version-pinned: null
---

# Spike: live kernel selectors and profile buckets separate under generated probes

## Claim Tested

Running the live kernel selectors and the Python and TypeScript profile bucket functions on generated inputs yields a separating continuation for equal values, a rounding witness, an alias-based match, and a rejected near miss. A rank-only reading can agree while the chosen payload does not.

## Minimal Test

Probes live under this directory and import `pickLatest`, `LwwRegister`, `pickEarliest`, `GuardedFirstWrite`, `compareHlc`, and `profileBucketKey`. Python `profile_bucket_key` is taken by AST extraction of `_l1_normalize`, `_discretize`, and `profile_bucket_key` from `ctkr/ctkr/label_roles.py`, then executed. A self-contained Rust file calls `Iterator::max_by_key` via `rustc`. The Rust file is an idiom probe, not a reading of any sibling repository. No kernel file was edited. Sources of the probes are checked in, so there is no separate `evidence.code` copy.

The four selectors are the manual shortlist from seven `compareHlc` callers (orchestrator: `fold.compare`, `fww.pickEarliest` / `set`, `gset.entries`, `hlcEqual`, `lww.pickLatest` / `set`). This spike did not re-run graph retrieval and does not claim unsupervised retrieval.

## Evidence

Command, from the repo root: `bash docs/spikes/discover-operations/repro-command.sh`. Captured log: `evidence.log`.

Kernel classes on the generated histories, grouped by output and not by name:

- `pickLatest` with `LwwRegister` replay
- `pickEarliest` with `GuardedFirstWrite` replay
- biased control (prefer replica `A` on a tied physical time)
- near miss (`compareHlc >= 0`, so an equal stamp overwrites)

Equal current value `7` at stamps `10:0:A` and `10:1:A`. Bounded search (physical 9..11, logical 0..2, replicas A and B) found continuation `10:0:B`: the earlier register accepts it and becomes `9`; the later register rejects it and stays `7`.

The test uses aliases to group outputs. On the 26 histories with distinct stamps, the register matches both `cand_alpha` (strict latest) and `cand_beta` (allow replacement on equality). A replica-biased candidate and an always-first control fail there. With two conflicting histories added, only `cand_alpha` matches. Shortest near-miss witness has length 2: same stamp `5:0:A`, payloads `1` then `2`. Last-writer-wins keeps `1`. The near miss keeps `2`.

Full HLC duplicate: `compareHlc` returns `0`, and the two orders keep payloads `1` and `2`. The kernel comment says ties are impossible for distinct events because `replicaId` finishes a total order, and `pickLatest` replaces only on a strict follow. Two events with one stamp and different payloads break that unique-stamp convention. The winner is then arrival order. That is outside the convention the comparator is written for.

Rust `max_by_key` on rank, tied ranks, distinct payloads. Hand history: rank `2` in both orders; identity `(3, 30)` forward and `(2, 20)` reversed. Generated 64 length-4 histories: rank agrees on all 64 reversals; identity agrees on 26; 38 have a tied maximum. `max_by_key` keeps the last maximum. Rank-only observation does not determine the payload.

Buckets: 2D counts on `0..8` (81 vectors, `C(81,2) = 3240` pairs), default `k = 4`. Co-membership is computed inside each language. Python co-members 735 pairs, TypeScript 660. Disagreement is 75 pairs, all Python-only. Pair witness `(0,1)` with `(1,7)`: Python same key, TypeScript not. Numeric rounding witness `(1,7)`: Python `0.000000|1.000000`, TypeScript `0.25|1` (`1/8 * 4 = 0.5`; Python half-even goes to 0, `Math.round` goes to 1). 77 further key strings differ only by Python's `f"{v:.6f}"` format and are not counted as rounding. Using a separate `floor(x + 0.5)` control on this grid drops the co-membership gap to 0. Replacing it with truncation moves the gap from 75 to 626, so the count is not a constant pasted into the test. The claim that the two languages always co-member the same pairs fails.

## Verdict: go

The acceptance checks ran. A continuation separates equal register values. A length-2 history rejects the near miss while the real folder is accepted under an alias. Pair search found 75 disagreements out of 3240 without that fraction being written in ahead of the run. Rank-only agreement does not pin the payload, in the kernel duplicate-stamp case and in the Rust tie case.

## Limitations

The aliases hide names from the grouping function. The author chose the candidates and contrast cases, so this is not an independent holdout. The continuation grid and the history set are bounded constructed inputs, not production logs. Cross-language bucket strings are not interchangeable even when the numeric buckets match, because of the 6-decimal format. The Rust binary is written to `mktemp` and removed on exit. Nothing here changes kernel behavior or says the idiom is how another project behaves.


## What the controls rule out

An independent review found that a separate maximum computation could mask a wrong Rust selector. The replay now reads both rank and identity from one selected event and checks it against the last input at the greatest rank. Both reversing the selector’s iteration and substituting `min_by_key` fail that check. The continuation search reads the actual register after each trial write. No prediction from an external comparator decides which write separates the states.
