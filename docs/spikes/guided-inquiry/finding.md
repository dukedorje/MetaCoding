---
spike_id: guided-inquiry
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 25
verdict: go
version-pinned: null
---

# Spike: guidance can change the stopped theory at the same candidate budget

## Claim Tested

Can guidance change what we learn under a fixed total cost? The cost unit is one grammar candidate tested on the whole training set. Model time is not converted into that unit. The blind guide is replayed from `guide.txt`. This run did not call a model.

## Minimal Test

Forty-eight candidates: identity or `(x-t) mod 5` for `t=0..4`, threshold `k=1..8`, predict agreement when `f(a)+f(b) >= k`. Five orders cover the same set. Plain enumeration uses identity, then `t=0..4`, with `k` ascending. The cheap field order uses `k` in `4,3,5,2,6,1,7,8` inside that representation order. The feature hint tests `t=1` and ascending `k` first. The complete hint tests `t=1,k=4` and then `t=0,k=6` first. The bad hint tests `t=4`, then `t=3`, then the remaining representations. Search stops at the first candidate that matches all ten training rows. The independent key and the 81-cell grid are applied after that stop.

The key is agreement iff `(a+4)//5 + (b+4)//5 == (a+b+4)//5` on inputs `1..9`. The guide's prose re-expression is checked only for equality with `t=1,k=4` on those 81 cells.

## Evidence

`score.py` printed two training-consistent candidates.

| Candidate | Training errors | Named 6 | Other 71 | All 81 |
| --- | ---: | ---: | ---: | ---: |
| `t=0,k=6` | 0 | 4 | 17 | 17 |
| `t=1,k=4` | 0 | 0 | 0 | 0 |

`t=0,k=6` predicts disagreement on the named rows `(5,1)`, `(1,5)`, `(5,5)` and `(5,9)`. The key says agreement. It matches `(6,9)` and `(7,9)`. The log's first eight grid counters are `(1,5)`, `(2,5)`, `(3,5)`, `(4,5)`, `(5,1)`, `(5,2)`, `(5,3)` and `(5,4)`, each predicted disagreement against key agreement. Nine further grid misses are counted and not listed.

Stopped lesson and offline index of the perfect candidate, if the same order had kept going:

| Arm | Tests to stop | Failed tests before stop | Adopted | Key errors | Grid errors | Offline tests to `t=1,k=4` |
| --- | ---: | ---: | --- | ---: | ---: | ---: |
| Plain | 14 | 13 | `t=0,k=6` | 4 | 17 | 20 |
| Cheap field | 13 | 12 | `t=0,k=6` | 4 | 17 | 17 |
| Preferred feature | 4 | 3 | `t=1,k=4` | 0 | 0 | 4 |
| Ranked guesses | 1 | 0 | `t=1,k=4` | 0 | 0 | 1 |
| Bad hints | 30 | 29 | `t=0,k=6` | 4 | 17 | 36 |

Equal candidate budgets, same orders:

- Budget 1: only the ranked-guess arm has a theory, and it is `t=1,k=4`. The others abstain.
- Budget 4: the feature arm has the same theory. Plain, cheap and bad still abstain.
- Budget 13: the cheap arm adopts `t=0,k=6`. Plain still abstains.
- Budget 14 through 48: plain and cheap hold the false fit. Both guided arms hold `t=1,k=4`.
- Budget 30 through 48: the bad arm has also stopped, on the same false fit as plain.

The re-expression matched `t=1,k=4` on all 81 cells (`mismatches=0`). It does not add a scored function.

Negative controls, excluded from the arm table:

- Identity only, the first eight plain candidates: abstain. A smaller menu is not a result.
- Deleting `t=0,k=6` from the plain order makes it adopt `t=1,k=4` at test 19. That deletion uses the audit. Tag: invalid transfer.
- A table of the ten training rows, with unseen pairs predicted as disagreement: training error 0, named-key errors 5, errors on the other 71 cells 37. Training fit is not transfer.
- Ordering the 48 candidates by errors against the key adopts `t=1,k=4` at test 1. Tag: leakage. The arms never use that order.

No proof checker ran during the scored search. Nothing here depends on the Lean axioms in `docs/spikes/search-to-proof` or on `docs/spikes/conditional-theories`. Those directories were not inputs to the scorer.

## Verdict: go

On this packet, guidance changes the stopped lesson under an equal candidate budget. At every budget from 14 to 48, plain enumeration has adopted a training-perfect rule that misses 4 of 6 named held-out rows and 17 of 81 grid cells. The recorded ranking adopts a different rule at budget 1, and that rule misses none of those cells. The feature hint does the same by budget 4. The change is the content of the hint: the bad order spends 30 tests and stops on the same false rule as plain. The cheap field order stops one test earlier than plain and learns that same false rule.

The existential claim holds for this grammar, this training set and this guide. It is not a claim that hints usually help, that the guide discovered a representation outside the grammar, or that candidate count measures model cost.

## Limits

- One operation family, inputs restricted to `1..9`, and one frozen guide. No second blind pass was run here.
- Search does not adapt. Failed tests only advance a predeclared order. There is no second guess from the model after a miss.
- `t=1,k=4` matches the key on the 81 cells. That audit is not a proof for integers outside `1..9`, and the search was not allowed to see it.
- Two training-consistent points were enough for order to matter. A grammar with one consistent point would have changed only the stopping time.
- If the alternative to guidance is "keep enumerating until a perfect grid score," plain reaches `t=1,k=4` at test 20. That alternative spends 19 more candidate tests than the ranked guess and it uses the key, so it is not a legal search. The gap is a sensitivity, not a measured model cost. The break-even guide cost is unknown.
- The cheap arm's offline perfect index is 17 because its threshold order meets `k=4` as soon as it reaches `t=1`. Its legal stop is still the false fit at test 13.
- Re-expression equality was checked by enumeration on `1..9` only.

## Replay

`sh repro-command.sh` from this directory runs `score.py`, compares with `evidence.log`, and checks pinned lines. Exit status is non-zero if a pinned count moves.

## Independent check after scoring

A separate reader checked [the two hypotheses](Independent.lean) against
the supplied rule for pooling batches in containers of five. Run
`~/.elan/bin/lean +leanprover/lean4:v4.35.0 Independent.lean` here.

The guided condition is exact for **all positive integral batch sizes**.
The first plain fit is wrong exactly when at least one batch is divisible
by five. Asking about a full container would have distinguished the two
hypotheses without ranking either one first.

A new boundary appeared in translation. Lean natural subtraction gives
zero for `0 - 1`, while Python gives −1. The theorem about `guided` needs
positive sizes. Using `(x + 4) % 5` extends the result to all natural
sizes and agrees with Python’s residue even at zero. These proofs concern
the formulas, not the implementation of the search or the AI's reliability.

The guide received only the public rows and grammar in one isolated turn.
The saved guide file also records the key for retrospective inspection.
The replay fixes the orders in code and tests their consequences. It cannot
recreate blindness or measure an inference bill.

## Beyond the grammar

After scoring, the independent verifier generalized the rule to any positive
capacity. In each nonempty batch, ask how many items occupy its last
container, counting a full last container as capacity. Combining batches
saves one container precisely when those two occupancies fit together.
Otherwise it saves none. The theorem `guided_capacity` proves the condition
for no saving, including capacity one. Capacity was fixed at five during
search. This further generalization was proposed and checked separately.
