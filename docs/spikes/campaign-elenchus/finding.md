---
spike_id: campaign-elenchus
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 6
verdict: no-go
version-pinned: null
role: independent fresh reading
---

# Which apparent gain vanishes when the other consistent rule is named first?

## Claim tested

The guided-inquiry result is the campaign's clearest reported gain: under an equal candidate budget, a hinted order stops on `t=1/k=4` (0 of 81 grid errors) while plain enumeration stops on `t=0/k=6` (17 of 81). That result is being read as a reason to change the program toward guided candidate orders. This reading asks whether that gain survives when the same stopping rule is allowed to name the other training-perfect rule first.

## Pith

If two candidates both fit every training row, does "guidance" still look like a gain once the hint lists the false one first?

Competing predictions. A method gain says a structured hint beats plain on held-out error at the legal stop. An order effect says the first training-perfect rule in the list is the lesson, so listing `t=0/k=6` first adopts that false lesson, and adopts it sooner than plain.

## Witness

The grammar, the ten training triples, and the orders are the ones printed in `docs/spikes/guided-inquiry/guide.txt`, copied into `evidence.code`. Search stops at the first candidate with zero training error. The agreement key and the 9×9 grid are audits. They do not reorder an arm. `sh repro-command.sh` in this directory reruns it. Python 3 standard library only.

Published orders, recomputed here:

| Arm | Stop | Adopted | Named 6 | Grid 81 |
| --- | ---: | --- | ---: | ---: |
| Plain | 14 | `t=0/k=6` | 4 | 17 |
| Feature, prefer `t=1` | 4 | `t=1/k=4` | 0 | 0 |
| Ranked, true rule first | 1 | `t=1/k=4` | 0 | 0 |

Only two of the 48 candidates fit the training rows: `t=0/k=6` and `t=1/k=4`. Those counts match the published table.

Same procedures, other consistent rule named first:

| Arm | Stop | Adopted | Named 6 | Grid 81 |
| --- | ---: | --- | ---: | ---: |
| Feature, prefer `t=0` | 6 | `t=0/k=6` | 4 | 17 |
| Ranked, false rule first | 1 | `t=0/k=6` | 4 | 17 |

The apparent gain disappears. The hinted arms now hold the false fit, and they hold it earlier than plain (stops 6 and 1 against 14). Neither swapped order ever reaches `t=1/k=4`, because the stop is the first training fit.

## Dissent

The published feature arm is a real narrowing on this packet: preferring residue 1 and scanning thresholds finds the true rule at test 4, without being handed `k=4` as the first name. That replay still passes. What fails is treating that pass as a property of guidance. The identical feature procedure, pointed at residue 0, is a faster route to the false lesson.

A second account remains open. Continuing the plain order past the legal stop meets `t=1/k=4` at index 20. That is an audit of a predeclared list, not a legal search, and it spends more candidate tests than the true-first ranking. It does not restore a net gain once a wrong hint is allowed.

This note does not reopen the no-go studies. Domain predictions, the clock, change-impact, recovery, and reflect-policy already withhold a direction change. Question-the-method found no incremental decision gain on four already-correct cases. Those results stand. The guided-inquiry "go" was the result most able to pull the other way.

## What survived

- On this grammar, order decides which of two training-perfect rules is adopted.
- A hint that names the false family first makes the held-out error worse, and sooner, than unguided enumeration.
- Identity-only (eight candidates) still abstains.
- Flipping the label of the last training row, `(9,1)` from 0 to 1, gives `t=1/k=4` one training error. The true rule is not immune to the training set.
- Plain's index of `t=1/k=4` remains 20.

## Decisions

- **Revise.** Do not change the program toward guided search on the strength of the equal-budget stop. The reported win selects which training-perfect name comes first.
- **Retain.** Keep the published false-fit counts and the no-go results. Keep first-consistent stopping as a thing to attack, not as a score to maximize.
- **Stop.** Stop scoring a hint by the held-out quality of the rule it was already pointing at. Report the same procedure on the other training-perfect candidate.
- **Leave open.** Whether a hint that cannot name either perfect candidate, and that is charged for being produced, still changes a decision a person would make. This replay does not measure a model bill, blindness, or any human intent. No synthesis is offered here.

## Limits

One grammar, inputs `1..9`, ten training rows, forty-eight candidates. The swapped hints were not in the frozen guide; they are the missing contrast. No Lean check was rerun. No other study's files were executed. Companion repositories were not opened.

## Replay

`sh repro-command.sh` from this directory. Exit status is non-zero if an assertion fails. Captured stdout is `evidence.log`.
