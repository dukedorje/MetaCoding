# Which character would expose a wrong parser?

Run `./lab.sh routine` from this directory. The lab reads [the pinned
kernel](README.md#replay-and-limits) and the historical calculator
at `3122521`, before the winning bound was adopted upstream. The file is `examples/calc.hom`, blob
`93ffdd8a44662a73b250efffcdef70499907ec9e`. Lines 14–16 define
`isDigit`. The recursive parser at lines 27–33 calls it as it scans
each number.

The original checks the lower bound first. When that succeeds, it
computes the upper bound by adding one to the character code for 9.
We proposed two ways of testing a closed interval with constants,
starting at either end. We varied each endpoint by one in either
direction. The 18 programs and their observation model come from
that deliberately small grammar.

## What did the eight examples tell us?

All 18 programs agree on 32, 40, 43, 50, 51, 52, 53 and 97. The
first candidate accepts a slash as a digit. The original calculator
uses a slash for division. A faster candidate with that error could
change the parse of an expression.

[Routine.lean](Routine.lean) takes two independent routes from these
fits. The first checks candidates against proved program trees and
selects the least expensive accepted one on the eight inputs.
The second deliberately starts again with all 18 fits. It asks the
generic [question selector](Questions.lean) for the next character
in 0 through 127, gets the answer from the original compiled function,
and checks every remaining candidate's predicted answer on its
compiled function. The selector sees predicted classifications only.

| Input | Character | Original result | Candidates left |
| ---: | --- | ---: | ---: |
| 47 | slash | 0 | 12 |
| 48 | zero | 1 | 6 |
| 57 | nine | 1 | 4 |
| 58 | colon | 0 | 2 |

Each question is necessary within this family. For each of these
four inputs, changing just one endpoint by one produces a rival
that disagrees with the true interval **only at that input**.
A thousand more observations elsewhere would fail to rule it out.

The two survivors evaluate their guards in different orders. Their
classification agrees on every natural number. No expansion of the
character menu can tell the implementations apart by that observation.
Change the question to “Did the function finish with 43 fuel on input
97?” and the upper-first implementation finishes while lower-first
exhausts its budget.

## What did we prove?

The lab extracts the exact body from the calculator and parses it as
a standalone one-argument function. It checks the reified source and
candidate trees against the program trees in the proof.
`Transform.Digit.source_digit` establishes the ASCII digit test on all
natural inputs. `Transform.Digit.certify_sound` proves that any accepted
pair has identical direct outcomes on those inputs. This small checker
recognizes two verified replacements. A refusal alone cannot establish
a bug. We separately run ten further inputs on all 19 programs and
record a concrete disagreement for every one of the 16 rejected
candidates. The examples were chosen with the endpoints in mind.

The proof covers the isolated classifier. The parser, code generation,
native executable, nonnumeric arguments and whole calculator are
outside that guarantee. For a separate integration test we splice the
selected body back into the pinned source, run both entire programs and
check that both produce `2 * (3 + 4) * 5 - 100 / (7 - 2) = 50`.

## What did it cost?

| Machine work | Reflect fuel |
| --- | ---: |
| Original, eight inputs | 608 |
| Lower-first winner, eight inputs | 483 |
| Upper-first alternative, eight inputs | 540 |
| Search including original and 18 proposals | 9,815 |
| Additional ten-input audit | 15,928 |
| Diagnostic questions on source | 330 |
| Diagnostic checks on surviving rivals | 2,521 |
| Whole calculator, original | 7,597 |
| Whole calculator, lower-first | 7,372 |

At 125 fuel saved per eight-input batch, it takes 79 additional
batches to pay for the search alone. Including the ten-input audit
and the question experiment raises that to 229 batches. These counts
exclude the whole calculator integration runs, fixed-budget witness
runs and host work. A CPU time estimate must measure that work
separately. On input 50, the winner needs 71 fuel and the original
needs 96. At 71 one halts and the other exhausts its budget.

On the separate workload 97 through 101, upper-first wins with 215
fuel against 365. The fastest order depends on the input mix. The
representative eight inputs are synthetic, so they give no basis
for choosing an order for all deployments. The replay leaves the sibling checkout untouched. The upstream
example now uses the certified lower-first bound.

`Lab.Routine.bench` rotates the eight inputs by a supplied offset.
The search mode extracts the source, parses the functions, compiles
and evaluates applications, checks trees and ranks candidates.
Before and after modes compile and evaluate the same eight
applications using the matching prebuilt term trees. These modes
return fuel checksums. They exclude report generation, the follow-on
diagnostics, the whole calculator, initial Lean build and proof
checking. The search grammar itself is fixed.

## Accounting for the experiment

The full `routine` report also charges the calculator comparison,
alternate workload, unrestricted runs at 50, and all four limited
runs, including fuel actually spent before exhaustion. This totals
44,532 machine fuel. Counting all of it would require 357 repetitions
of the eight-input batch to recover that cost at 125 saved per batch.
The separate [post-selection experiments](integration.md) across all
calculator variants cost another 472,743 fuel for 152 whole programs.
They measure how easily we could have missed a bug.

Run `./lab.sh benchmark` for host timings. On one arm64 Darwin run using
Lean 4.35.0 the [raw sample](host-sample.csv) gave these medians.

| Work in one batch | Median elapsed time |
| --- | ---: |
| Search and check 18 candidates | 730.39 µs |
| Evaluate the original on eight inputs | 27.50 µs |
| Evaluate the replacement on eight inputs | 21.22 µs |

We dropped one warm-up round and rotated mode order for nine more.
Divide each row's nanoseconds by its batch count, then take the median
per mode. The fuel checksum must equal batches times the corresponding
cost above. Using the unrounded medians, that run would recover the
search time in about 117 batches if the result were reused. This is an
estimate from a single host and a synthetic workload. It excludes the
one-time build, proof development and the additional research audits.
No installation or deployment decision follows from these timings.
