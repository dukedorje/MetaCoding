# How much history can a balance forget?

*Living Library · Route 01 · [Logbook](balance-journal.md) · [Proofs](../../research/reflect/information.md) · [Interactive example](rare.html)*

We wanted an expensive program to improve itself without quietly changing
the question it had been asked. We began with a smaller problem that a
reader could reconstruct with a pencil.

**Given any starting balance, return what remains after a sequence of
deposits and withdrawals.** For now an unaffordable withdrawal takes
what remains. The balance never goes below zero. Keep no promises yet
about the order in which things happened.

## The route

Read the transactions as signed amounts, allowing a running total to
go negative. Start at zero. Keep the total and its lowest point, including
the initial zero. Call the depth of that low point d. Call the distance
from it to the final total c.

To answer the question for any starting balance x, subtract d, stop at
zero and add c.

```text
transactions       +7  −5  −9  +1
signed totals    0  7   2  −7  −6

d = 7              c = 1
replacement        −7  +1
```

You can put blocks together in order. Add their totals. For the new
lowest point, take the lower of the first block's low and the second
block's low shifted by the first block's total. This lets a correction
to one block leave the others intact.

The [Reflect study](../../research/reflect/README.md) proved that the
two-step form, omitting zero operations, is as short as any equivalent
sequence in this vocabulary. The [generated engine](../../research/reflect/transfer.md)
constructs it. Different implementations can take different amounts of
work even when they produce the identical answer.

## What disappeared?

The following histories contain two actual withdrawals and two events
that do nothing to the balance. To ask about shortages, inspect each
history as a signed ledger. A shortage is the first step whose signed
balance is strictly negative.

| History | First shortage starting at 0 | First shortage starting at 1 |
| --- | ---: | ---: |
| −1, +0, −1, +0 | 1 | 3 |
| −1, +0, +0, −1 | 1 | 4 |
| +0, −1, −1, +0 | 2 | 3 |
| +0, −1, +0, −1 | 2 | 4 |

Every history compresses to `−2`. Give them equal probability. Before
seeing the history, two bits would tell us which row we drew. The
summary looks identical in every row. It retains everything needed
to compute the final balance and leaves both bits about the row unknown.

Now imagine a reader willing to store **one more bit**. They keep whether
the first withdrawal happened at step one or two. That answers the
question at opening zero perfectly. It buys them nothing at opening one.
Each possibility still has two equally likely continuations.

Nobody can choose the right bit for that reader without knowing what
they will ask. If both openings must be supported, both bits are needed
on this workload. The [record-low method](../../research/reflect/integration.md)
supports all openings and explains what must be kept for future transactions.

## Where the promise changes

A reader hears “withdrawal” and understands “decline the whole
transaction if the funds are insufficient.” Give that reader one unit
and two requests to withdraw one. The first succeeds. The second is
declined. The balance is zero. One request to withdraw two would leave
one unit untouched.

The original proof still holds for the original rule. The new rule
requires a separate decision. When the opening covers the deepest
deficit, the two rules agree. If a natural opening lies below it, arbitrarily many
distinct answers under the new rule can hide behind a single old
summary. The [information study](../../research/reflect/information.md)
gives a construction and a proof.

One more caution. A rare error can leave very little uncertainty and
still matter enormously. [Change the frequency and cost independently](rare.html).
The histories are synthetic. The example cannot tell us how a real
account ought to behave.

## What to carry forward

Keep the starting question next to the method. Record which observations
a replacement preserves, which inputs were examined, and which
counterexample first broke the analogy. Keep the original history if
a future observer might need distinctions the method erases.

A future entry could ask how much history a ledger with declined
transactions needs. That would be another route with its own destination.
It would have good reason to start at the counterexample on this page.
