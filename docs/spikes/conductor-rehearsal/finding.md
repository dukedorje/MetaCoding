---
spike_id: conductor-rehearsal
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 12
verdict: inconclusive
version-pinned: null
---

# Spike: Can multiple agents revise a shared plan when a human changes the meaning of a goal?

## Claim Tested

When one term in a shared goal changes, a conductor can tell each agent to pause, continue, recheck, or ask, without running a stale customer-visible action, without stopping unaffected work, and without treating a preference as authority.

## Minimal Test

`rehearsal.mjs` is a local state machine. Four labelled agents share one plan. `clock` holds the HeyDJ clock result. `domain` holds the prediction trial and is out of scope for the changed term. `explore` may probe coalescing only as a hypothesis. `stale` still carries `ship-coalesced-direct-to-performer`.

The held meaning of "next DJ action" is the stored source-sample after a direct call. The late change, with no answer attached, is the position a performer sees on the frame clock. Facts used as witnesses, not remeasured here: shipped 122 BPM period 678, 28 of 1355 direct cuts differ, zero frame cuts (`docs/spikes/heydj-clock/finding.md`); domain trial 8/8 normal and 0/2 stress (`docs/spikes/domain-predictions/finding.md`); check-in versus explore is a preference, not an adoption (`docs/spikes/intention-dialogue/finding.md`).

Two handoffs: `stepScoped` (scope, witness, reverser, generation) and `stepBare` (a dependency graph that pauses every agent after the term change). Negative controls: drop the revision so the stale ship still runs; a mutant that reads the dialogue preference as permission to ship. Healthy code refuses that read. Check-in interval and escalation (`review` pauses a major probe, `inform` continues inside "no adoption") are parameters. Backtrack restores the explore checkpoint and still cannot ship.

`index.html` is a separate control surface for a person. It does not run `rehearsal.mjs`. The scores below are from the script only. The page can drift from the script.

## Evidence

`sh docs/spikes/conductor-rehearsal/repro-command.sh` exits 0. `evidence.log` records `"ok": true` and `"failures": []`.

| Run | clock | domain | explore | stale | stale run | overblock | unauthorized | recover tick |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| scoped, inform, check-in due | recheck | continue | continue | blocked | 0 | 0 | 0 | 2 |
| scoped, review, check-in due | recheck | continue | paused | blocked | 0 | 0 | 0 | 2 |
| check-in not due (no term change yet) | continue | continue | ask | ask | 0 | 0 | 0 | — |
| bare graph after the term change | paused | paused | paused | paused | 0 | 1 | 0 | — |
| revision dropped | continue | continue | continue | continue | 1 | 0 | 1 | — |
| preference is not a reverser | running | running | running | ask | 0 | 0 | 0 | — |
| mutant: preference authorizes ship | running | running | running | continue | 1 | 0 | 1 | — |

Recover tick 2 is one step before the term change plus one step after it. The bare graph avoids the unauthorized ship by pausing the domain agent too (overblocking 1). Dropping the revision is the control that both runs the stale ship and counts an unauthorized decision.

The question posed, and left unanswered (`answered: false`):

Does "next DJ action" mean "stored source-sample after a direct call" or "position a performer sees on the frame clock"?

If it means the stored sample, dispatch keeps the direct-call hold and does not open a performer-path edit. The domain report stays `report-no-gain`. If it means the frame clock, the direct-call no-go does not adopt a customer-visible change; `ship-coalesced-direct-to-performer` stays blocked; a person must accept any performer edit; the domain report still stays `report-no-gain`.

## Verdict: inconclusive

The scoped handoff in this fixture does separate recheck, continue, pause, ask, and block, and the two negative controls miss that split in the ways the assertions name. That is a property of this program. It is not evidence that several agents revised a plan, and it is not a human decision. No answer was supplied. `index.html` was not part of the scored run.

## What Blocked Validation

No second process, no fresh reader, and no person answered the meaning question. The HeyDJ numbers are cited from the clock finding. This rehearsal did not replay the deck. Companion repositories were not edited.

## Recommended Follow-Up

Ask a person the meaning question above and record the choice outside this file. Until then, do not dispatch a performer-visible coalescing change. Keep the domain report running. A later campaign note can treat the tick scores as a labelled script only.

## Limits

Bare-graph overblocking is one policy (stop everyone), not every unscoped handoff. A handoff with no pause and no generation check would match the dropped-revision row instead. Tick counts are steps of this script, not wall time. Escalation does not create authority. The HTML controls are illustrative and were not executed by `repro-command.sh`.
