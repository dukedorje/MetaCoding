# A Living Library of Alexandria

*An intention for the long term, spoken by Duke Jones on 26 December 2026.*

> gathering a library of computational knowledge.  a living library of alexandria, the styles of compute, the various things proven, the approaches and their differences.

> I think this could be spun out into something Which is almost civilizational in its character. Something that something like the Long Now Foundation could help to make part of our Cultural heritage, even or body of scientific knowledge. Within the context of all that is computable.

## A letter to a future reader

Suppose you have found an account of a computation. The company that paid
for it is gone. The machine it was designed for belongs to a museum. No
one near you can read the programming language.

What would you need from us?

Perhaps a picture of the problem. A small example you could work by hand.
The words its makers used, especially the words that had no good translation.
The reason they cared about speed, or memory, or the ability to change
their minds later. The argument that convinced them it worked. The case
that almost fooled them.

We would like to leave you enough to reconstruct the idea, see where we
were wrong, and add something we could never have imagined.

Here is one [small example from Reflect](../../research/reflect/integration.md).
An addition of zero looked disposable. A later withdrawal exposed what
that zero had preserved. The entry keeps the original proof, the
counterexample and the more precise rule side by side.

## What belongs to a civilization?

People have developed extraordinary ways of computing under constraints
that later generations can forget. One generation spends ingenuity to save
a few words of memory. Another learns to reconcile accounts across oceans
without waiting for an answer. A third needs a calculation a neighbor can
verify by hand. Each is a source of knowledge about how a problem can be
understood.

The ambition is to preserve this diversity as part of our **cultural heritage
and body of scientific knowledge**. A proof is one contribution. So is
an ingenious representation, a hard-won counterexample, a measurement
that overturned a consensus, or the testimony of the people who explained
why a mathematically elegant answer would have harmed them.

The horizon is everything computable. There is no expectation of finishing
the collection. Some questions will stay open. Some claims will have to
be withdrawn. A useful library makes it possible to tell which is which.

Duke named the Long Now Foundation as an example of the scale of stewardship
worth imagining. Whether this deserves an independent institution, a
relationship with existing ones, or many collections in the care of
different communities is an open question. No partnership is implied.

## A route and its logbook

One name we are trying for a library entry is **route**. A route has
a destination. The people who first made the journey had a reason to
go there. Another traveler may use different means or turn back at an
obstacle the first never encountered.

Try [How much history can a balance forget?](../library/balance.md).
Its [logbook](../library/balance-journal.md) keeps the changing questions
and failed attempts alongside the account a reader can use today.
We can let the name and shape evolve as the library grows.

[Route 02](../library/register.md) tries the form on MetaCoding's
own code. It follows a write that appears to do nothing until an
older message arrives. The [logbook](../library/register-journal.md)
records why an apparently perfect score deserved another test.

## A first shelf

Imagine an entry called **When may I change the order of work?** It might
begin with three cards a reader could use without any of our software.

### The warehouse keeper

A delivery of four and a shipment of four cancel in the total. Starting
with three units, doing the shipment first still produces a shortage.
A report that remembers the lowest balance can distinguish the histories.
Its summaries can be combined in adjacent groups while preserving order.

The [worked example](two-searches.md) includes the arithmetic and a
counterexample. It is an illustration. We have no testimony from an actual
warehouse attached to it.

### The interpreter builder

Take a starting balance and subtract requests one at a time, stopping the
balance at zero. The final balance is independent of order. Now let the
first event *supply* the starting balance. Try the list `[0, 1]` and its
reverse. The answers differ.

The [Lean study](../spikes/conditional-theories/finding.md) includes a
general proof about swapping updates and a checked example for subtraction.
It tells the next reader to ask who supplies the initial state. It makes
no promise about the intermediate balances.

### The performer

Two ways to count around a loop can agree about the phase while disagreeing
about the exact position at the endpoint. Change the loop length and an
apparently harmless difference can matter. A performer may care about
what happens on the next gesture.

Our [HeyDJ account](../research/proving-grounds.md#heydj) separates a small
mathematical model from an observation of one implementation. The performer's
judgment is still missing.

Put these cards together and we inherit a useful question. **Which part
of the history does the next observer still have a right to ask about?**

## How knowledge might travel

An editor developer comes looking for a way to update bracket checks
after a single keystroke. They find the warehouse keeper's summary.
Counting an opening bracket as a delivery and a closing bracket as a
shipment works beautifully for one kind of bracket. Then `([)]` slips
through. A new reader adds the missing assumption to both entries and
leaves a link to a different method.

This imagined exchange is the point of keeping **relationships** between
discoveries. A reader should be able to follow a borrowed idea back to
its evidence, across representations, and forward to corrections. A proof
translated through three languages still has one ancestry. A genuinely
independent rediscovery deserves its own account.

We would like a future reader to be able to answer five questions.

- **Whose problem was this?** Keep the local language, people, purposes,
  competing accounts, credit and terms of use.
- **What did they find?** Preserve the rule, assumptions, examples, rival
  implementations and the decisive difference between them.
- **Why did they believe it?** Separate observed runs, arguments, checked
  theorems and decisions. Keep enough detail to reconstruct each.
- **Where does it stop working?** Include failures, resource costs,
  unsupported cases, versions and what a new reader would need to verify.
- **What happened next?** Link adaptations, objections, corrections and
  changes of intention. Let an old argument remain readable after its use
  in a particular application has expired.

These are questions for early collections. We should learn from several
attempts before settling on a common format.

## Who gets to keep the account?

A community can have good reasons to share a method while withholding
the records from which it was learned. Contributors should have a say in
attribution, access, correction and withdrawal. A public example can be
synthetic if its origin and limits are clear. Respecting a refusal may
mean leaving a gap. Preservation has to make room for that choice.

The difficult case is a correction to a widely reused idea. Who can
dispute the description? Who hears about it downstream? Can another
community disagree without either account vanishing? These are questions
of governance as much as computation.

## The first test of the long term

Take away the original toolchain, network and authors. Give an unfamiliar
reader a human-readable entry. Ask them to reconstruct the operation in
a language of their choosing, predict unseen cases and say which claims
they cannot recheck. Give a second reader an ordinary README. Both
readers get the same offline source, examples, time and restrictions.
Compare what they recover and what the extra explanation cost to write.
Then ask a third reader to carry the idea elsewhere.

If the shortcut survives but the exception disappears, we have learned
something uncomfortable about our way of remembering. That finding
belongs in the library too.

[Research program](../research/README.md) · [Other discussions](README.md)
