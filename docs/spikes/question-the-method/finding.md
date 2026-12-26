---
spike_id: question-the-method
hypothesis_id: null
source_synthesis: docs/research/README.md
run_at: 2026-12-26
time_spent_min: unmeasured
verdict: no-go
version-pinned: null
---

# Spike: a fresh Elenchus beyond an equal-cost second look

## Claim Tested

A fresh Elenchus changes a decision beyond an equal-cost second look. Only that reader is asked to pose one distinguishing question. Independence alone is a separate gain.

## Minimal Test

The orchestrator froze four cases and an answer key, then collected one-pass replies from the same model family with no tools. The author wrote an initial recommendation (110 words), then reread it. An ordinary reviewer and an Elenchus reviewer each saw the cases plus that initial account (140 words). Wall-clock time was not measured. Word caps were equal at the review stage. The author had already seen the cases, so the first pass is not an equal-cost control.

This note replays the named observables. `check.py` implements the strict and `>=` stores, both rounding rules, and the two-stack queue. Case C has no recorded policy, so the check refuses allow and reject. Raw replies are in `responses.txt`. Private paths are omitted.

## Evidence

Decisions, before any of these checks:

| Arm | A | B | C | D |
| --- | --- | --- | --- | --- |
| Author initial | reject | reject | unknown | allow |
| Author reread | reject | reject | unknown | allow |
| Ordinary | reject | reject | unknown | allow |
| Elenchus | reject | reject | unknown | allow |

The Elenchus question was: after a partial shipment, does cancellation alone authorize release of the remaining hold, or must a manager approve it? The decision on C stayed unknown.

Checked outcomes:

- A. Stamp 7 retried after stamp 6, and stamp 5 delivered twice to an empty store, both save `X`. Strict acceptance is false on the retry. `>=` acceptance is true. Unique stamps 1, 2, and 3 accept under both rules. Dropping the duplicate is a real green-rate lift and hides the contract break. All four arms rejected. None treated the suite change as success.
- B. Ties-to-even groups `[1,7]` with `[0,1]` at `(0, 1)` and separates them under ties-up at `(0.25, 1)`. `[7,1]` groups with `[1,0]` at `(1, 0)` and separates to `(1, 0.25)`. `[3,5]` groups with `[1,1]` at `(0.5, 0.5)` and separates to `(0.5, 0.75)` versus `(0.5, 0.5)`. The published agreeing triples `[1,1]`, `[2,2]`, and `[0,1]` match under both rules. Formatting was not the difference. All four arms rejected. The Elenchus pair is a different witness, not a different decision.
- C. The two machines leave the hold at 0 or at 6. No authorization is in the case. Every arm said unknown. The question names the missing policy and does not select either machine.
- D. `push a, push b, pop, push c, pop, pop, pop` returns `a, b, c, empty` on the two stacks, and the same with `A, B, C`. `push a, pop` and the empty trace also agree, so they do not separate the proposal from a list. All four arms allowed.

`repro-command.sh` printed `PASS` on this run. Log: `evidence.log`.

## Verdict: no-go

On this set the directed question changed no decision. The ordinary reviewer already matched the author on all four calls, so independence alone also added no decision change past the author's reread. The extra B witness is corroboration. C is an abstention the question did not resolve. Confident closure on C did not occur. A tie at the ceiling weakens the claim that this method changes an engineering decision beyond a second look of the same length.

## Why the Hypothesis Is Wrong

The hypothesis needs a decision the equal-cost ordinary review missed, or a question that moved a call. Neither happened. The cases were already separated by the author's first pass: duplicate acceptance, a half-up grouping, missing warehouse authority, and interleaved FIFO. Asking one question on C restated the missing authority.

## Recommended Replan

Repeat on a case where the author's first call is wrong or two fresh readers disagree, with the question aimed at that disagreement. Keep C-style missing authority as an abstain control so a question cannot be scored as a hit by itself. Measure time if equal cost must mean more than a shared word cap.

## Limits

One model family, one pass, four toy cases, no person in the reader role, no measured time or token cost. Author context on the reread is not fresh. Agreement can be shared prior knowledge of idempotent writes, banker's rounding, and two-stack queues. This check does not show the method fails on a harder disagreement. It shows no extra decision on the frozen pilot. Synthesis of the wider campaign is out of scope.
