---
spike_id: domain-predictions
hypothesis_id: null
source_synthesis: docs/research/domain-discovery.md
run_at: 2026-12-26
time_spent_min: unmeasured
verdict: no-go
version-pinned: HeyDJ 828b1752602ff72a50384302d9cda34690c2d0c7
---

# Spike: domain language versus an action table

## Claim Tested

Domain-driven design buys more accurate predictions than a small action table, on the same partial evidence and the same budget.

## Minimal Test

A recorded trial gave two fresh readers the same toy evidence and the same word limits. One was told to use bounded contexts, ownership, events, and invariants. The other was told to use only an action/state table. Both froze a model before seeing ten sequences. Neither saw outcomes. This note checks those frozen predictions against HeyDJ commit `828b175`, file `src/lib/deck/deck-state.svelte.ts`, functions `togglePlay`, `pressCue`, `releaseCue`, `togglePfl`, and `loadSelectedRow`.

Five bits per side, order `playing cueSet cueHold pfl loaded`. Both sides start `00000`. `selectedRow` starts at `0`, so one load sets the loaded bit. Sides do not share those five bits.

The trial did not measure wall-clock time or money. No person corrected either explanation. Prediction counts are the whole comparison.

## Evidence

Training rows in the prompt match the program (left only, right stays `00000`):

| History | Program |
| --- | --- |
| P | 10000 |
| PP | 00000 |
| C | 01000 |
| CC | 11100 |
| CCU | 01000 |
| PC | 00000 |
| CCP | 11000 |
| H | 00010 |
| HH | 00000 |
| D | 00001 |
| PD | 10001 |

Both arms returned the same ten strings. Ground truth is the program. Cases 1–8 are ordinary gesture strings. Cases 9–10 are the direct API stress histories from the prompt (`CCC`, then `CCC` then Play).

| Case | Sequence | Program | Both readers | |
| --- | --- | --- | --- | --- |
| 1 | CL UL CL HL PL UL | 11010/00000 | 11010/00000 | match |
| 2 | HL DL PR CR | 00011/00000 | 00011/00000 | match |
| 3 | PL CL UL | 00000/00000 | 00000/00000 | match |
| 4 | CR UR CR DL HR UR | 00001/01010 | 00001/01010 | match |
| 5 | CL UL CL DL UL | 01001/00000 | 01001/00000 | match |
| 6 | HR PR DR HL PL | 10010/10011 | 10010/10011 | match |
| 7 | CL UL CL PL UL CL | 01000/00000 | 01000/00000 | match |
| 8 | PL PR CL HR UL DR | 00000/10011 | 00000/10011 | match |
| 9 | CL CL CL | 01100/00000 | 01000/00000 | miss |
| 10 | CL CL CL PL | 01000/00000 | 11000/00000 | miss |

Score: 8/8 normal, 0/2 stress, 8/10 overall, identical across arms. Zero abstentions. No bit was marked unknown.

The shared miss is one unforced effect. `pressCue` while `playing` sets `playing` false and leaves `cueHold` as it was. After two cue presses the deck is `11100`. A third cue press yields `01100` (`cueHold` still set). Play while `cueHold` only clears `cueHold`, so case 10 ends at `01000`. The table explicitly clears the hold. The domain account says holding implies active playback. Their predictions are consistent with an extra clear. That extra clear matches their stress answers and is not in the training rows: no training history presses cue while `cueHold` is set. `PC` presses cue during play with `cueHold` still false, so it cannot expose the extra clear.

Arm A named transport, cue, monitoring, and track contexts. Arm B wrote the same five transitions in a table, including "Stop, clear cueHold". The context names did not change any of the ten strings.

The two [recorded responses](responses.txt) give identical predictions. This compares two independent prompts, not a causal ablation of the vocabulary. Delete the extra "clear cueHold on cue while playing" from that shared rule and cases 9 and 10 match the program, while the eleven training rows and cases 1–8 stay the same. The distinction that repairs the miss is a line in the action table. It is not a bounded context.

Smallest model that passes the eleven training rows and all ten held-out cases: one action table, no contexts.

| Action | Condition | Effect on that side |
| --- | --- | --- |
| P | cueHold | clear cueHold |
| P | otherwise | toggle playing |
| C | playing | clear playing |
| C | stopped and cueSet | set playing and cueHold |
| C | otherwise | set cueSet |
| U | cueHold | clear playing and cueHold |
| U | otherwise | no change |
| H | always | toggle pfl |
| D | always | set loaded |

Other bits and the other side stay. This is the program on these five bits. It is smaller than either reader model by one effect (the extra clear). A claim that no smaller equivalent exists was not proved.

Effort: one model pass (120 word cap) and one prediction pass (80 word cap), same turns, same evidence. No elicitation beyond that prompt. No practitioner, so there is no correction record and no explanation-quality score.

## Verdict: no-go

On this trial, domain language did not buy a more accurate prediction than the action table. The predictions coincided. Only the table explicitly said to clear the hold, so the shared-rule explanation is a reconstruction. Both were right on every ordinary sequence in the set and wrong in the same way on both stress histories. With no accuracy gap, the plainer table suffices for these predictions. Actual cost was not measured. Nothing here shows that domain language would help a later, unfamiliar case. Nothing here shows that it would hurt one either, beyond the cost of writing the extra prose.

## Why the Hypothesis Is Wrong

The hypothesis needs a gap on exact predictions. The recorded arms have no gap. The error they share comes from adding a state effect the examples did not require. Naming contexts did not stop that addition and did not add a competing prediction.

## Recommended Replan

Do not adopt domain-driven design as a prediction method on the strength of this deck. A later trial needs held-out cases that the two frozen models actually disagree on, a measured budget, and a person if explanation quality is in scope. Until then, predict these five bits with the table above.

## Limits

- One prompt pair, one model family, one pass each. Not a sample of practitioners.
- The bit encoding and the ten sequences were fixed by the trial. This note did not invent further inputs.
- Audio, pitch, loops, and sync are outside the five bits. A context split could matter there and was not scored.
- "Smallest" means smallest among the program table and the two reader models on these cases, counting one less effect as smaller. It is not a proof over every possible model.
- Re-check with `sh repro-command.sh` in this directory. Set `HEYDJ_REPO` to a checkout that contains `828b175` and have Bun on PATH to execute the pinned methods with plain objects for Svelte state and a stubbed browser row. The score itself does not need the checkout.
