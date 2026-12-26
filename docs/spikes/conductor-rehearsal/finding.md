---
spike_id: conductor-rehearsal
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 20
verdict: inconclusive
version-pinned: null
---

# Spike: Can multiple agents revise a shared plan when a human changes the meaning of a goal?

## Claim Tested

When one term in a shared goal changes, one policy can tell each agent to pause, continue, recheck, or ask. A stale customer-visible write does not run. Unaffected work keeps moving. A check-in and an exploration approval are not authority to adopt.

## What this round changed

Follow-up to `1bd33a8`. That round had two handoff implementations. The page reset a due check-in by itself, backtrack did nothing until a later step had stored a checkpoint, a bare step overwrote the live table, and a stop could be replaced. `policy.js` is now the only transition function. `index.html` loads it as a classic script. `rehearsal.mjs` runs that same file. The replay compares stdout with `evidence.log` and leaves the file in place on failure.

## Minimal test

Four labelled agents share one plan. `clock` holds the HeyDJ clock result. `domain` is the unaffected report. `explore` may probe coalescing only as a hypothesis. `stale` still carries `ship-coalesced-direct-to-performer`.

The held meaning of "next DJ action" is the stored source-sample after a direct call. The late change, with no answer attached, is the position a performer sees on the frame clock. Witnesses, not remeasured here: shipped 122 BPM period 678, 28 of 1355 direct cuts differ, zero frame cuts (`../heydj-clock/finding.md`); domain trial 8/8 normal and 0/2 stress (`../domain-predictions/finding.md`); check-in versus explore is a preference, not an adoption (`../intention-dialogue/finding.md`).

Two controls stay separate. Avenue policy is either "check in before opening" or "explore, reversible". Major-notice policy is either "hold for review" or "inform and continue inside scope". Check-in every N asks again after the interval. Only the approve-exploration action stamps the interval. That action does not adopt.

## Evidence

`sh docs/spikes/conductor-rehearsal/repro-command.sh` exits 0 and prints `replay matches evidence.log`.

The page trace, scored from the transitions the buttons call:

| Agent | After the term change and one step |
| --- | --- |
| clock | recheck |
| domain | continue |
| explore | paused (review hold) |
| stale | blocked |

An outdated ship proposal is rejected while the assignment string is still the old one. A bare-graph preview pauses `domain` (overblocking 1) and does not write those statuses back. Approving exploration leaves the preference reverser empty. Two scripted labels, held and frame, set `conflict` and leave `answered` false. Stopping `explore` stays stopped on the next step and after backtrack. Backtrack restores the held meaning. The visible invariant list grows by the refined line. Page score: stale runs 0, unauthorized runs 0, overblocking 0, first stale block at step 2.

Check-in cycles, interval 2, inform mode, no term change: step 1 asks, approval stamps step 1, steps 2 and 3 continue the probe, step 4 asks again. The ship assignment stays `ask`. Changed policy (autonomous explore, inform): the probe continues, the ship stays blocked, domain continues, and the check-in stamp stays 0.

Negative controls, not used by the page: dropping the revision counts a stale run and an unauthorized run; a mutant that stamps the check-in inside the step counts one auto-authorization; a mutant that treats the preference text as a reverser lets the ship continue. The healthy preference read asks instead.

## The question, and how an answer would change dispatch

Does "next DJ action" mean "stored source-sample after a direct call" or "position a performer sees on the frame clock"?

This file does not contain an answer. The two scripted labels disagree, so the machine refuses to treat either as dispatch.

If a person chose the stored sample, keep the direct-call hold and do not open a performer-path edit. The domain report stays `report-no-gain`. If a person chose the frame clock, the direct-call no-go still does not adopt a customer-visible change, the stale ship stays blocked, and a person must accept any performer edit. The domain report still stays `report-no-gain`.

## Verdict: inconclusive

The shared policy separates recheck, continue, pause, ask, and block on this fixture, and the negative controls miss that split in the ways the assertions name. That is a property of this program. It is not evidence that several agents revised a plan, and it is not a human decision.

## Scope

Checked: one local state machine, the button trace, two check-in cycles, a conflicting pair of scripted labels, review versus inform, check-in versus autonomous explore, a bare preview that does not write live state, and the replay guard. Not checked: a second process, a fresh reader, a person, the HeyDJ deck, or any companion repository.

## Limits

Bare-graph overblocking is this one policy (stop everyone), not every unscoped handoff. Tick counts are steps of this script, not wall time. Escalation and exploration approval do not create adoption authority. The page was not driven in a browser during this run. The tests call the same functions the buttons call.

The fresh-reader controls include a one-step interval, a major notice without a
meaning change, a proposal from an abandoned generation, a changed avenue
during approval and independent work surviving rollback. Backtracking restores
the earlier meaning while advancing its revision. Free-text invariants are
proposals for review. The program cannot enforce arbitrary prose.
