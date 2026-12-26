# How much history does a warehouse need?

*A worked example. The report and its performance problem are hypothetical.
You can run the arithmetic below with Python 3.*

The [Reflect experiment](../../research/reflect/README.md#a-second-use-of-the-same-knowledge)
now proves how this summary transfers to programs whose balances stop
at zero. It also gives an example of a question the summary cannot answer.

A warehouse corrects a delivery recorded six months ago. Someone asks whether
stock ever went negative. The report reads every transaction again, and a
developer proposes caching each day's closing balance.

Would you approve that design?

## The first failed implementation gives us a rule

Start with three units. Compare two possible mornings.

| Transactions | Balances after each transaction | Closing balance | Ever negative? |
| --- | --- | ---: | --- |
| Ship four, receive four | −1, 3 | 3 | Yes |
| Receive four, ship four | 7, 3 | 3 | No |

Both days have the same total change. Any report that gets only the opening
balance and the total must give the same answer for both. We've just ruled
out a whole family of implementations.

This is what we mean by the **two searches**. One looks for a program that
answers a question. The other looks for the rules any correct answer must
obey. A failed program can give us a new rule. A new rule can make a different
program possible.

Here the rule is that the report must preserve enough information to tell
those mornings apart, even after someone changes the opening balance.

## Try a different representation

Treat the ledger as a fixed sequence of signed integer changes. Shipments
can take the recorded balance below zero. No transaction is rejected or
altered according to the balance. Include the opening balance in the check.

Imagine starting each day at zero. Keep two numbers.

- **Total** is the sum of all changes.
- **Low** is the lowest running sum, including the initial zero.

For any actual opening balance `b`, the lowest balance is `b + low`.
A correction to yesterday's delivery can change today's opening balance
without changing today's summary.

Now put two days together. The low point falls either in the first day
or in the second. Every balance on the second day starts with the first
day's total already included. That observation gives us a program.

```python
def summarize(changes):
    total = low = 0
    for change in changes:
        total += change
        low = min(low, total)
    return total, low

def combine(a, b):
    total_a, low_a = a
    total_b, low_b = b
    return total_a + total_b, min(low_a, total_a + low_b)

a, b = [-4, 6], [-3, 1]
assert combine(summarize(a), summarize(b)) == summarize(a + b) == (0, -4)
assert combine(summarize(b), summarize(a)) == summarize(b + a) == (0, -6)
```

The useful claim is that `combine(summarize(A), summarize(B))` always gives
the summary of A followed by B. The two possible locations of the low point
explain why. Applying the claim twice tells us that grouping three adjacent
blocks either way produces the same answer. This property is called
*associativity*.

**Grouping is free. Order matters.** With five units on hand, A followed by
B stays above zero. B followed by A dips below it. You can calculate daily
summaries in parallel as long as you combine them in chronological order.

## The new rule changes the engineering options

Store each transaction at a leaf of a balanced tree. Each parent stores
the combined summary of its left and right children. A correction to one
amount changes just its leaf and the ancestors on the way to the root.
For a million leaves, that's about twenty levels. Building and storing the
tree still costs work and space. A one-off report may be better served by
the original scan.

Then someone asks **when did stock first go negative?**

Starting at three, `[-4, 4, 0]` and `[0, -4, 4]` both summarize to `(0, -4)`.
The first shortage is at different positions. Our two numbers have reached
their limit.

But look at the tree we just built. If the opening balance plus the left
child's low is negative, descend left. Otherwise add the left child's total
to the opening balance and descend right. Start by handling an already
negative opening balance and ruling out a shortage at the root. The same
summaries, kept at multiple scales, now locate the first shortage.

That's the kind of discovery we want a system to help us make. The search
for a faster report left us with a tool for answering a second question.

## Where would you challenge it?

What changes if a shipment is refused whenever stock is insufficient?
Try shipping four units when three are available. The next balance depends
on that policy. A block of *requests* may need a description of how it
acts on different starting balances. A block of *recorded changes* answers
a different question.

The [conditional theory experiment](../spikes/conditional-theories/finding.md)
checks when reversing updates preserves a final state. This ledger gives
a useful contrast. Regrouping permits parallel work even when reversal
would give the wrong answer. A future experiment could ask a search program
to recover the summary and its combination rule from a reference scan.
Giving it the two numbers up front would test only part of that idea.

[Back to the discussions](README.md) · [How to ask about the shipment policy](requirements.md)
