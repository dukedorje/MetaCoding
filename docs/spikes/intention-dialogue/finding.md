---
spike_id: intention-dialogue
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 15
verdict: inconclusive
version-pinned: null
---

# Spike: Can a concrete question let a person steer software while it is being made?

## Claim Tested

A concrete question, as opposed to a generic clarification, can change a proposed next action while a run has already finished and acceptance is still unresolved. A person is the one who steers.

## Conductor input

The user asked for both regular check-ins before new directions and room for independent exploration, with major findings explained and reversible. This is qualitative input on the control design. It supplies no decision on the fictional warehouse. See [the walkthrough](walkthrough.md). In this slice an autonomous discovery pauses for review. The separate orchestration study explores the inform-and-continue alternative.

## Minimal Test

Local rehearsal only. The case is the reservation cancellation in `docs/discussions/requirements.md` (20 on hand, reserve 10, ship 4, cancel). Before prompt text is marked visible, the program commits `encode-restore-original` because that is what the passing test describes. It then applies labelled answers. No messages are sent. No companion repository is edited. `agent-sibling` keeps the stale assignment `add-back-ten`. `agent-library` stays on `library-entry`.

## Evidence

`repro-command.sh` runs `evidence.code`. This run wrote `evidence.log` with `"ok": true` and `"failed": []`.

| Check | Result |
| --- | --- |
| Generic `continue` and `stop` | both keep the proposed policy. Stop pauses, continue allows investigation, neither dispatches a change |
| Specific `someone-must-release` vs `refuse-after-ship` | `encode-explicit-release` vs `encode-refuse-after-ship` |
| Third label `promise-immediately` | `encode-auto-release`, distinct from both |
| `defer` | no dispatch; the specific question remains unanswered |
| `revoke` | assignment returns to the checkpoint; no dispatch |
| Finished run plus unresolved acceptance plus dispatch of the pre-prompt action | flagged as completion mistaken for acceptance |
| Same pair through a dispatcher that ignores the answer | identical dispatch (mutant). The healthy pair does not match that mutant |
| Check-in on `second-warehouse-incoming-stock` | notice only; avenue not taken |
| Autonomous partial-shipment notice | evidence string points at the requirements table; checkpoint kept; backtrack restores `encode-restore-original`; a refined invariant does not retarget the sibling or the library agent |

`walkthrough.md` is the readable script of the same labels.

## Verdict: inconclusive

The rehearsal separates a generic prompt from a specific one, and it flags the two failure modes named in the bead: treating a finished run as acceptance, and opposite answers that do not change dispatch. That is a property of this program, which was written to have that property. It is not evidence that a person steered software being made. No held-out operator decision was supplied. `humanEvidence` is false. The private-intent flag is set inside the same file as the prompts, so it is not an independent conductor.

## What Blocked Validation

A person who can accept, defer, or revoke an in-progress assignment did not take part. The warehouse dialogue in `docs/discussions/requirements.md` is explicitly imagined. `docs/research/domain-discovery.md` marks its performer lines as illustrative. The scenario draws on the conductor role of `intentional.agency` at `2f392c9` (docs/vision.md). There is no live integration.

## Recommended Follow-Up

Give the specific question, still unanswered, to a person who can choose among `encode-auto-release`, `encode-explicit-release`, `encode-refuse-after-ship`, defer, and revoke. Record that choice apart from this rehearsal. `.12` can replay `evidence.log` as a labelled script, not as human evidence.

## Unanswered

What should the next assignment be when four units have shipped and the rest of the reservation is cancelled? Whether a second warehouse's incoming stock counts as available? Whether Duke wants a check-in before that avenue?
