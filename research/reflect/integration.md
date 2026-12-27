# What can we still conclude?

Start with a change so small that it looks safe to automate. Remove a
final addition of zero.

```sh
cd research/reflect
./lab.sh review -4 +4 +0 -- -4 +4
```

The final balances agree for every opening. The two histories even agree
on **when inventory first ran out** for every opening, with shortage
defined as a signed balance strictly below zero. Now open with four
units and append one withdrawal of five to each history.

| History | First shortage now | First shortage after appending `-5` |
| --- | --- | --- |
| `-4 +4 +0` | None | Step 4 |
| `-4 +4` | None | Step 3 |

The zero carried a position in history. A caller that numbers events
can observe its disappearance later. This is a different question from
whether the current answers are right.

The [original lab](README.md) has a sound proof for removing that zero
when only the final balance matters. We kept it. We added a way to name
the new question, recover a distinguishing input and replay the answer.
We then tried the same approach inside Reflect's own calculator.

## What does a history need to remember?

For an opening balance of zero, follow the **signed** running total.
Every time it drops below its previous low, record the magnitude of
the deficit and the step where it happened. With an opening balance
of `x`, the first record with deficit greater than `x` gives the answer.
An exact tie with `x` leaves zero units, which is safe.

```sh
./lab.sh retention
./lab.sh shortage 5 -5 +0 +2 -4
./lab.sh review -5 +0 +2 -4 -- -5 +2 -4 +0
```

Both histories in the last command have the same length, total and
lowest point. Both run short at step one when opened at zero. Starting
at five exposes step four versus step three.

**What we supplied.** We chose the observation, running total, running
minimum, record format and lookup rule. We also designed how to join
blocks. The [search](Retention.lean) considered eight policies for
retaining a step when the balance is below, equal to or above the
previous minimum. Four fit a single training history at four openings.
Keeping just strict lows uniquely minimized rows there. Lean checked
that the selected rule works on every history and opening. The guest
implements that rule by hand. Its output is checked independently.

**What we established.** [History.lean](https://github.com/WorldTreeNetwork/homoiconic/blob/a637407fcb952b4687aa7c2eaaa257d03fd533d3/kernel/Transform/History.lean) gives exact answers
to two different questions.

- For completed histories, identical record lists are necessary and
  sufficient for agreement on the first shortage at every opening.
  Each record has a witness. Compare openings `d−1` and `d` for deficit
  `d`. Even another table using the same lookup rule needs every record.
- For histories that can be extended, add the **length and signed
  total**. Equality of those profiles is necessary and sufficient for
  agreement at every opening after *every common continuation*.
  Profiles compose in order. Shift the second block's steps by the
  first length and its balances by the first total. Discard lows
  already reached by the first block. A single extra withdrawal can
  expose a difference in length or total.

This is a characterization of what can be distinguished. Many physical
encodings are possible. There is also a limit that applies to *any*
encoding. For each bit, choose either `-1 +0` or `+0 -1`. All strings of
`n` bits give `2n` operations with the same final function. Opening at
`k` reveals the zero-based bit `k` by which of its two steps runs short.
[`summary_injective`](Retention.lean) proves that any exact reader must
distinguish every string. There are at least `2^n` cases to represent.
A fixed number of unbounded integers can still hold arbitrarily many bits.

### Does an index pay?

We ran [full replay](shortage-raw.hom), [index construction](shortage-build.hom)
and [lookup](shortage-query.hom) as separate Reflect programs. The
[independent checker](Shortage.lean) binds accepted data to the entire
mathematical profile, including the fields needed later. It proves the
Lean lookup on those data for every opening. The two guest readers are
checked on each invocation. Their universal correctness remains open.

For 64 repetitions of `-1 +1`, the index takes 15 Reflect data cells
against 769 for the raw history. Building costs 18,132 fuel. An opening
of zero lets replay stop immediately. Each indexed query saves one fuel.
With an opening of one, replay must finish the history. Two such queries
recover the build cost. For 128 successive withdrawals the index grows
to 777 cells. These are retained payload sizes and machine charges.
Live memory, host work and elapsed time are separate measurements.

## When can a wrong rule be useful?

[The calculator study](routine.md) took the actual `isDigit` definition
from the pinned Reflect example. All 18 proposed replacements fit eight
initial examples. The same question selector the balance experiment
uses chose the characters `/`, `0`, `9` and `:`. That left two programs
with identical classifications on all natural numbers. Lean checked
both. With 43 fuel on input 97 only one completes.

An independent reader then challenged the test inside the full
calculator. We replayed every candidate by replacing the function
body and changing only the question literal. These are **post-selection
diagnostics**. They do not influence the original ranking or proof.

```sh
./lab.sh calculator '8 / 2'
./lab.sh calculator '8/2'
./lab.sh calculator '10/2+9'
./lab.sh calculator '1:2'
```

| Question | Source answer | Candidates giving that answer | What the question reveals |
| --- | ---: | ---: | --- |
| Bundled expression | 50 | 12 | A wrong program ties the winner on both output and cost. |
| `8 / 2` | 4 | 18 | Whitespace ends the number before the slash. |
| `8/2` | 4 | 12 | The first candidate reads the slash as a digit and returns 802. |
| `10/2+9` | 14 | 4 | One valid expression exercises three boundaries. |
| `10/2+9:1` | 14 | 2 | A malformed suffix distinguishes the remaining wrong interval. |
| `0*1:2` | 0 | 18 | The multiplication hides the disagreement about the colon. |

The last input exposes another assumption. The source accepts a parsed
prefix. Whether we *want* that behavior is a requirement question.
On `1:2` the original returns 1 and a rival returns 202.
[`except_colon`](Routine.lean) establishes a useful conditional theorem
about the lower-first rival. Its classification is correct for every
natural input except possibly 58, the colon. The machine supplies the
counterexample at 58. A caller that can prove colon never reaches this
function could use the narrower theorem. We have no such guarantee
for arbitrary text. The all-input gate still rejects it.

A character distribution can mislead us too. The upper-first classifier
won on letters 97 through 101, outside the intended arithmetic alphabet.
In the actual calculator, adding ten ones costs 7,671 fuel originally,
7,421 lower-first and 7,682 upper-first. Proofs of equal return values
cannot choose the workload or decide whether early exhaustion is visible.

## What to do when a premise falls

[`revise`](Revision.lean) replays a change in the assumed family using
only supplied observations. Previous predictions never become evidence
automatically. Try the failed case C twice, first with an empty `extra`
and then with the new measurement.

```sh
echo '{"bound":12,"menu":[7,8,9,11,12,15,20,24],"observations":[[10,6],[7,6],[12,6]],"extra":[]}' |
  ./lab.sh revise 24
echo '{"bound":12,"menu":[7,8,9,11,12,15,20,24],"observations":[[10,6],[7,6],[12,6]],"extra":[[24,15]]}' |
  ./lab.sh revise 24
```

The original family uniquely predicted six unobserved answers. A larger
bound left 13 explanations. Three answers still followed. Three reopened.
The observation `24 → 15` then refuted all three reopened answers and
preserved the rest. Keeping the old bound with the new evidence leaves
no models. That is an inconsistent family, with no authority to issue
further predictions.

Lean checks the meaning of each classification relative to the current
models. The report retains the assumptions, legal menu, preferences,
observations and alternatives. A caller can still mislabel a prediction
as an observation. The command trusts the supplied evidence and cannot
authenticate it. In a negative control we fed the stale prediction
`24 → 18` back as a measurement. It resurrected the wrong model. When
the source is available, `trial` with a zero probe budget checks the
supplied observations by running the source. It rejected that packet.
This experiment recomputes the finite family from scratch. It does not
track downstream programs that may have copied a prediction.

## What changes in our method?

**Ask what could invalidate the next batch of deductions.** When two
questions settle the same amount inside a theory, favor the one that
can also put the theory in doubt. If all candidates agree, try changing
the context. An extension, a caller, or a resource limit can expose a
difference no extra sample of the old kind could reveal.

**Keep the question with the answer.** A library entry for “delete zero”
needs the final-balance theorem, the future-withdrawal counterexample,
and the condition under which event positions matter. For `isDigit`,
keep the exact trees, excluded input, relevant callers and costs.
The same result may be reusable under a weaker promise and unsafe under
a stronger one.

**Give the next search less help.** Withhold the running minimum and
the merge rule. Can search recover enough state to pass fresh histories
and split points, then prove the append law? In parallel, can it infer
which characters actually reach `isDigit` and produce the proof needed
to use a conditional replacement? A human decision is warranted if the
proposal changes which callers, errors or futures count. Exploring and
replaying a counterexample can proceed independently.

The [next wave](withdrawal.md) tested these proposals. It separates
what follows from a theory from which substitutions we can justify,
then revisits both the register and the calculator.

## Reproduce the integration

Follow the [local setup](README.md#try-it), then run from this directory.

```sh
./lab.sh --rebuild proofs
./lab.sh test | diff -u evidence.txt -
./lab.sh integrate | diff -u integration.txt -
./lab.sh benchmark
```

The [integration replay](integrate.py) passes actual earlier optimizer
outputs into [review](Review.lean), rechecks witnesses in both guest
readers, compares 48 seeded fresh histories with independent signed
replay, revisits case C, checks the ranking of classifier questions and
runs eight whole-program contexts across 19 programs. See the
[deterministic results](integration.txt). Host time varies by machine
and is recorded separately in the [calculator notes](routine.md).
