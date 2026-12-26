# Which question should we ask next?

*An imagined discussion with the people who run a warehouse. The numbers
are illustrative. MetaCoding does not currently conduct this interview.*

A maintainer is replacing a reservation service. A test says cancelling
a reservation for ten units makes ten units available again. The service
passes the test. So does the replacement.

Someone proposes turning that observation into a rule.

> Cancelling a reservation restores the quantity originally reserved.

What would you ask the warehouse manager before committing to that rule?

## Find a question whose answers matter

Imagine three programmers who all saw the passing test. One implemented
cancellation by adding back the original reservation. Another releases
only the units still on hold. The third thinks a reservation becomes
non-cancellable as soon as shipping starts.

Running more examples of unshipped orders might leave them in agreement
all afternoon. A single partial shipment separates all three.

Start with 20 units on hand and no holds. Reserve 10. Ship 4 from that
reservation. Just before cancellation, 16 are on hand and 6 remain held.
That leaves 10 available. We assume shipped units stay out of stock until
someone records a return.

| Proposed policy | Result of cancelling | Available afterwards |
| --- | --- | ---: |
| Add back the original reservation | Release 10 | 20 |
| Release only the remaining hold | Release 6 | 16 |
| Refuse cancellation once shipping starts | Leave the hold in place | 10 |

The first answer makes four units available that the warehouse no longer
has. That might expose a bug. It might also tell us that *available*
includes stock expected from another warehouse. The word deserves a
definition before we build a proof around it.

The question I'd actually take to the manager is shorter.

> Four units are already on the truck. The customer cancels the rest.
> Can we promise those remaining six to another customer immediately,
> or does someone have to release them?

The distinction determines whether we need a second operation, who can
perform it and what the next customer sees. It also gives us a test we can
write down before anyone starts the port.

## Three answers worth keeping separately

**What happened?** Replay the sequence against a disposable instance of
the old service. Record the responses, stock movements, holds and anything
sent to another system. Keep the revision and setup. A screen showing
`16` can conceal a refund or a message that ran twice.

**What follows?** Under our simple definition, available stock equals
on-hand stock minus outstanding holds. If holds are nonnegative, available
stock cannot exceed what's on hand. A checker could establish that rule
for a model. The assumption about incoming stock would still need scrutiny.

**What should happen?** The warehouse may want to change its policy.
If the old system behaves differently, keep the old observation and
record the intended change with its reason. Future maintainers will need
both when a test fails.

This separation grew out of [earlier work on ports](../research/ctkr-retrospective.md).
A builder can write passing tests around a mistaken assumption. Independent
observations catch some of those mistakes. A conversation with someone who
owns the outcome can catch a different kind.

## A possible tool for requirements discovery

Imagine giving an agent a handful of plausible rules and asking it to
find legal scenarios where they disagree. A deterministic search could
group the rules by predicted outcome for each scenario. Prefer a short
scenario that separates several plausible policies. Give an unusually
costly mistake priority even if only one candidate predicts it.

The agent could explain the distinction in the language of the warehouse.
A person could answer, reject the premise or add an option nobody proposed.
Each answer would narrow or reshape the search.

The danger is a very efficient interview about the wrong possibilities.
All three programmers assumed the shipped quantity was known immediately.
What if the truck is offline? A fourth possibility changes the information
the system can rely on. A useful tool would preserve that uncertainty and
ask who learns about the shipment, and when.

## A question for the next project

Take a disagreement between an old service and its replacement. Can you
give the domain expert one concrete scenario where their answer would
change the design? If both proposed answers lead you to write the same
code and the same tests, what would be a better question?

[Back to the discussions](README.md) · [What a library of such discoveries might contain](possibilities.md)
