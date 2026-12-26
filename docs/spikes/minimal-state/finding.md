---
spike_id: minimal-state
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 25
verdict: go
version-pinned: null
---

# Spike: least state for one finite last-writer register

## Claim tested

Inside a declared finite domain, the least memory that predicts an intended observation is the partition obtained by splitting states on future events, and it is minimal when every pair of blocks has a distinguishing word and no pair inside a block does. A plain list of fields is already that minimum for some observations and strictly larger for others.

The domain is ranks `{0,1,2}` and payloads `{0,1,2}`. A state and an event are a pair `(rank, payload)`. Nine states, nine events, eighty-one reference transitions. Strict latest keeps the incumbent when ranks tie. Replace-on-tie installs the new event on a tie. A higher rank always wins. This is the same comparison as `docs/spikes/conditional-theories/Model.lean`, frozen to this finite set. No claim is made for unbounded ranks or payloads. There is no induction.

Observations are separate. A snapshot reads the field before any write. An update-only observer sees only the field or the acceptance bit after each write.

## Minimal test

`check.py` builds the full transition table, then three accounts of the same machine: the plain two-field list (9 states), blind grouping by the current output, and iterative partition refinement on the chosen event alphabet. A second procedure, breadth-first search for a shortest distinguishing word, checks the refined blocks. It does not reuse the refinement signatures. Coverage, image closure, and one-step agreement with the full-state reference are checked for each reported partition.

The unseen family is every event of rank 2. Refinement is repeated on the other six events and then scored on a held-out write.

## Evidence

Replay from the repository root:

```sh
bash docs/spikes/minimal-state/repro-command.sh
```

Saved output is [evidence.log](evidence.log). The run printed `all checks passed`.

| Observation | Blind blocks | Refined blocks | Table cells | What refinement added |
| --- | ---: | ---: | ---: | --- |
| Strict payload snapshot | 3 | 9 | 81 | Split same payload across ranks |
| Strict payload update-only | 1 | 9 | 81 | Split every state |
| Strict rank snapshot | 3 | 3 | 27 | Nothing beyond the current rank |
| Strict acceptance, update-only | 1 | 3 | 27 | The three ranks |
| Replace-on-tie payload, update-only | 1 | 7 | 63 | All but the three rank-0 payloads |
| Replace-on-tie acceptance, update-only | 1 | 3 | 27 | The three ranks |

Plain field list is 9 states and 81 table cells in every row. Signature counts in the log are `(state, event)` evaluations, including the round that confirms stability. Strict payload used 162. Rank snapshot stopped after 81.

Rejected merge, strict payload snapshot. Blind grouping puts `(0,0)` with `(1,0)` because both currently read payload 0. The shortest continuation is the single write `(1,1)`. Strict latest accepts it from rank 0 and ignores it from rank 1, so the next payloads are 1 and 0.

Orchestrator pair, same observation. `(1,0)` and `(2,0)` read the same payload. The write `(2,1)` is accepted from rank 1 and ignored at the incumbent rank 2, so the next payloads are 1 and 0. The empty word does not separate them. Opposite pair `(1,0)` and `(1,1)`: the rank snapshot and the acceptance observer have no distinguishing word at all. The payload snapshot separates them with the empty word, the current read.

Lower bounds for this alphabet, from the breadth-first check:

- Strict payload, snapshot or update-only: 9. Each singleton differs from the others, and the plain field list meets the bound. The search does not beat keeping both fields.
- Strict rank snapshot: 3. Different ranks differ on the current read. Payloads at one rank never diverge. Blind grouping already hits the bound. Refinement adds nothing. The plain list is a sound but larger baseline; the rank alone is the one to keep.
- Strict acceptance: 3, with the same rank blocks. Blind grouping (one block) is unsound. Witness between rank 0 and rank 1: the write `(1,0)` is accepted from `(0,0)` and rejected from `(1,0)`.
- Replace-on-tie payload, update-only: 7. The three payloads at rank 0 are one class, because every legal event has rank at least 0 and therefore replaces the stored payload. Payloads at rank 1 stay apart: the losing write `(0,1)` reveals them. The plain list of 9 is sound and not minimal here. This saving disappears under strict latest, which stays at 9, because a tied write reveals the incumbent payload.

Held-out rank 2, strict payload snapshot. Refinement on the six events of rank 0 or 1 yields 6 blocks and merges `(1,0)` with `(2,0)`. The held-out write `(2,1)` then returns payload 1 from `(1,0)` and payload 0 from `(2,0)`. A quotient built on the seen family does not predict the unseen family. The full alphabet restores 9 blocks.

Negative controls that the script requires to fire: a payload-only memory mis-predicts `(1,0)` versus `(2,0)`; a one-block acceptance model is split by `(1,0)`; replace-on-tie merges every rank-0 payload and does not merge `(1,0)` with `(1,1)`; rank execution of `(2,0)` from every payload at rank 1 yields rank 2.

## Verdict: go

For this finite register, the least predictor depends on the observation and on the tie rule. Predicting the payload under strict latest needs the whole pair: nine states, matching the plain field list, with a one-event witness for the merge that grouping by the current payload would allow. Predicting the rank, or only whether a write was accepted, needs the three ranks and nothing about the payload. Replace-on-tie, if the caller never sees the value until after a write, can forget the payload at the lowest rank and still needs seven states. The bound is the number of blocks that the word search both separates and fails to split further. It is a bound for this event set only.

## Limits

No fresh reader ran in this session. The second algorithm is an independent checker in the same file, not a second author. The orchestrator still owes that reading: try to separate a retained pair, such as two payloads at one rank under the rank observer, or try to drop a distinction the payload observer kept.

The model is not the TypeScript register. Logical time and replica identity are already collapsed into one rank, as in the conditional-theories note. Acceptance here is the bit `wins`, not a caller's later use of that bit.

Minimality is not claimed for a larger rank or payload set, for a subset of events, or for an observation that mixes rank, payload, and acceptance into one stream. The rank-2 holdout is the counterexample to reusing a partition outside the alphabet that built it.
