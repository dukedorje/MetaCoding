# Both predictions were wrong. Their difference was right.

In [case C](integration.md#what-to-do-when-a-premise-falls), a bound
of 12 left only one plausible explanation. It predicted 18 at input 24
and 14 at input 20. The actual answers were 15 and 11. Both estimates
were wrong by three. A program subtracting one from the other would
still have returned the right answer, four.

Should we keep that subtraction folded to the constant four?

It depends on **what we know when we make the decision**. The answer
changes several times as we investigate, even though we never change
the program. That is the starting point for three linked Reflect studies.

## Try the experiment

See the [local setup](README.md#try-it). From the repository root run

```sh
cd research/reflect
./lab.sh trace -5 +1 -6 +2 -7 +3 +3 < trace.json
./lab.sh synthesis
./lab.sh synthesize 2 15 -10 +10 -19
./lab.sh caller '0*1:'
./lab.sh wave | diff -u wave.txt -
```

The [replay](wave.py) combines the three experiments. The [saved
results](wave.txt) give a short reading of the output. Everything here
runs against a pinned, local kernel. No rewrite is installed.

## What follows when an assumption changes?

The [consumer program](trace.json) reads several answers from the same
source. It uses them in subtraction, as opening balances in a ledger and
to compute when a future withdrawal will cause a shortage. Every
surviving model produces a complete row of intermediate values. We
retain the connection between values in a row.

We measured `10 → 6`, `7 → 6` and `12 → 6`. The following entries are
conditional deductions. A question mark means the surviving models
disagree. For the two shortage questions we start with `f(24)`, withdraw
ten, restore ten and then withdraw either 19 or 16.

| Bound and evidence | Models | `f(24)` | `f(20)` | Difference | First shortage with 19 | With 16 |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| 12 | 1 | 18 | 14 | 4 | Step 3 | None |
| 14 | 3 | ? | ? | 4 | Step 3 | None |
| 15 | 4 | ? | ? | 4 | Step 3 | ? |
| 20 | 9 | ? | ? | 4 | Step 3 | ? |
| 21 | 10 | ? | ? | ? | ? | ? |
| 24 | 13 | ? | ? | ? | ? | ? |
| 24, measure `24 → 15` | 1 | 15 | 11 | 4 | Step 3 | Step 3 |

At 20 the two parents vary together. Combining their possible values
independently invents cases that no surviving model permits. Following
only the first survivor makes the opposite mistake, missing real
disagreement. Both shortcuts fail the replay.

The source is available for this experiment. It has debit 15 and credit
6. An independent membership check therefore blocks **all** substitutions
at bounds 12 and 14. At 15 the subtraction can safely become four. At
21 we restore the original subtraction. At 24 the extra measurement
restores the constant. Withdraw the measurement and the substitution
is revoked again. If we insist on the original bound with the new
measurement, no models survive and no inference is allowed.

### The consequences travel beyond one operation

We use `max(f(15) − 6, 0)` as the number of zeros to append to
`-4 +4`. With four units initially, none of these histories runs short.
Append `-5` and the first shortage now depends on the amount of padding.
Feed its step number into another withdrawal of five. The original
explanation predicted no shortage there. The real answer is step one.
Lean proves the padding law. The independent replay constructs the
individual transactions and checks the downstream answer directly.

A further control uses the small source `-1 +1`. At bound two, consider
two alternative histories of evidence, measuring either `f(2) = 2` or
`f(0) = 1`. Each leaves three models. For both histories the answers at
one are distributed as `[1,1,2]` and the gaps `f(1) − f(0)` as
`[0,0,1]`, ignoring order. Now measure `f(1) = 1`. The first history
still allows gaps zero and one. The second forces zero. Lean checks
this reachable example in `lost_pairing`. Keeping separate counts for
each question would have thrown away information needed by the next one.

### What the checker guarantees

[Lineage.lean](Lineage.lean) takes probe locations, never answers.
It calls Reflect on first demand and checks every result against the
source semantics. It keeps raw measurements separate from predictions.
A copied prediction can be written as a literal in a consumer but
cannot constrain the source. Even a true prediction would be a poor
substitute for evidence. Feeding “shortage at step 3 with 19” into the
13-model family would remove four rivals without measuring anything.

- `survives` proves that an in-scope source survives genuine observations.
  `replay_eq` proves that cached evaluations equal fresh evaluation.
- `fold_sound` and `specialize_sound` prove that in-scope substitutions,
  including simultaneous substitutions at multiple dependent nodes,
  preserve all consumer outputs. The claim is for this Lean graph
  evaluator. It excludes general Reflect programs, resource behavior,
  the JSON parser and a deployment system.
- Every epoch starts from the original graph. `conditionalChange`
  describes how the answers compare to the previous conditional values.
  `authorizationChange` separately reports grants and revocations.
  A prediction can stay the same while its authorization disappears.
  `rewritten` gives the actual residual graph, which the lab re-executes.

The replay covered 3,328 combinations of bounds and menu subsets
(832 distinct evidence packets because two inputs were already
measured). An independent Python enumerator recomputed the survivors,
possible values and authorized replacements from scratch. It also
checked the residual outputs. For the ten example epochs, caching
required four machine probes costing 308 fuel and 13 distinct model
rows. Independent fresh runs would require 33 probes costing 2,457
fuel and 55 rows. These counts exclude direct Lean evaluations, cache
lookups, model enumeration, reporting and validation. The experiment
does not establish a net speedup. Model filtering still repeats.

### Packet format

The source is fixed by the command arguments. An epoch is a pair
`[bound, inputs]` giving the **entire** current evidence selection.
A later epoch can omit a measurement or reinstate it. Data stays local
to this command. Only `nodes` and `epochs` are accepted at the top level.

| Node | Meaning |
| --- | --- |
| `["read", x]` | Evaluate the candidate source model at natural input `x` |
| `["num", n]` | Natural literal |
| `["add", a, b]`, `["sub", a, b]` | Add or subtract earlier nodes, saturating at zero |
| `["first", a, [-10,10,-19]]` | First signed shortage starting at node `a`, one-based with zero for none |

References use zero-based node numbers. The CLI allows 32 nodes, 256
epochs, bounds through 32, 32 distinct inputs per epoch and up to 128
operations per ledger. A null entry means no constant was established.
This is an offline lab with access to the source. Authenticating reports
from external systems and finding downstream copies outside the given
graph remain open problems.

## Is the learner finding the right answer or a smaller program?

The [state study](synthesis.md) gave the search a running sum and an
integer register, withholding the running minimum and the arithmetic
for combining blocks. We supplied the possible assignments, row
encoding, block length and total, lookup rule and a menu of operands
including the last stored deficit.

The search found the running minimum. An independent review by Claude
Fable 5.2 challenged the initial interpretation. Were the assignment
choices needed for correctness at all? Lean proved that **every one of
the 18 fitting updates gives the correct first shortage for every
history and opening**. Only the storage objective selected the running
minimum. That selection minimizes rows on the training histories.

We then ran an [independent joint search](joint.py) over the full
36 × 240 combinations. Of 8,640 pairs, 108 fit the training answers.
Only two also reproduced their own uninterrupted scan's exact records
across every training split. The strict comparison kept fewer rows
than the inclusive comparison. The joint cost adds scan and merged
rows, with one winner at 29. The counts concern finite training cases.
Lean separately proves the selected program's lookup, append and
regrouping laws for arbitrary inputs.

The replay fed every possible opening from the widened case C into
the selected ledger algorithm for both shortage questions. It also
checked every split of 13 fresh histories. Across 128 cases, lookup
visited 262 rows compared with 671 events in signed replay. Constructing
the index costs work too. The previous [storage and fuel results](integration.md#does-an-index-pay)
show when that can outweigh the savings.

## Which observer would notice the change?

In the [caller study](caller.md) the modified digit test accepts a
colon. On `0*1:`, both calculators return zero and ask about the exact
same four characters. The original answers zero at the colon and the
replacement answers one. Multiplication hides the difference. Testing
only the final result **and every argument** still misses it.

Lean proves a condition for agreement on argument-answer events within
the cursor model. The actual machine traces check that model on each
example. A wrong cursor could satisfy the generic theorem. We challenged
the trace checker with a fictitious call on `(1)` and a wrong answer on
`1:2`. It rejected both. A proof linking every parser execution to the
cursor model remains open. On the 25 replay cases where the premise
held, the narrower replacement saved no fuel over the all-input
alternative. Keep the stronger guarantee.

## What the three studies change

**Before asking another question, identify the decision it could change.**
A new opening balance cannot separate the 18 scans. A storage objective
can. More observations of a masked result cannot expose a different
answer at the internal call. A trace can. A failed premise does not tell
us which dependent claims are still justified. Replaying the actual
consumer over correlated models can.

The next experiment should test how little information is enough to
support that replay. Can we group models by the future questions the
caller can still ask and discard individual rows? The two matching
histograms above are a test any proposed compression has to survive.
A second test is to withhold the length and total fields and see which
future transactions force them back into the representation.
