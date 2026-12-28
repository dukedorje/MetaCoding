# Elenchus · Research program

**What could convince us that an improvement made things worse?**

If we can change a program, the rule it is measured against and the way
we measure it, a passing test can mean three very different things. A
future reader needs to know which one changed and why.

On 26 December 2026 we took an idea from the [epistemology charter](../design/epistemology-charter.md#dialectic-as-the-method)
and made it the organizing question of the [vision](../VISION.md). In its
original setting, Elenchus was a fresh reading of a body of work. We want
to see what happens when we design the inquiry from the beginning so that
someone else can challenge its assumptions. This applies to the method too.

## A way to enter the inquiry

The [code analysis spellbook](spellbook.md) turns the research into
practices to try in an unfamiliar repository. [Route 02](../library/register.md)
uses the register in MetaCoding itself to show how to find information
that a caller needs after a seemingly redundant write.

Start with a [Living Library route](../library/balance.md). Four histories
have the same final behavior. One bit answers the question asked today.
Keeping the wrong bit leaves tomorrow's question entirely open.
The [proofs and experimental controls](../../research/reflect/information.md)
connect Shannon entropy, representation equivalence and generalization.

Our current experiment is the [Reflect lab](../../research/reflect/README.md).
One question settled seven more in a blind trial. A different case exposed
how a wrong assumption can spread just as quickly. The [integration
study](../../research/reflect/integration.md) follows those deductions
through a change of assumptions and tests real rewrites against future
transactions and the callers of a calculator.

The [withdrawal study](../../research/reflect/withdrawal.md)
show how two wrong predictions can give the right difference, how to
withdraw dependent rewrites and why storage cost distinguished 18
algorithms that every first-shortage query would treat as equivalent.

The [self-diagnostic synthesizer](../../research/reflect/self-diagnosis.md)
now reads its own template, compares measured implementations and emits
a reusable successor. A separate library in homoiconic checks the exact
result. The [transfer study](../../research/reflect/transfer.md) probes that
cost, derives an executable engine and tests a different interpretation
of the same operation. When using the results for future work, keep the
seven challenge families as regressions. Use new families for fresh
evaluation.

| If you want to understand… | Read… |
| --- | --- |
| How two meanings of one word can change a proof | [Discovering a domain in conversation](domain-discovery.md) |
| How a working system, a formal language and a human decision test each other | [HeyDJ, Reflect and intentional.agency](proving-grounds.md) |
| What deserves to survive its authors and tools | [The Living Library of Alexandria](../discussions/living-library.md) |
| What you can run today | [A code review walkthrough](../discussions/try-it.md) and [the experiment index](../design/interpretations.md#replay) |
| Why we changed direction before | [The CTKR retrospective](ctkr-retrospective.md) |

## How the parts fit

A **person** says what they hope to accomplish and who might be affected.
A **researcher** offers an explanation grounded in observed behavior.
An **agent** can propose alternative interpretations, rules or implementations.
A **deterministic search** tries to separate them. A **proof checker**
can settle a precise question inside a model. Someone coming to the work
**fresh** asks what would still be wrong if every check passed.

That last question is the heart of Elenchus. The original charter calls
the most revealing question the *pith*. It may concern the input domain,
a missing observer, the cost of an optimization or the intention itself.
A long list of objections is less useful than a single case that lets two
people make different predictions and then check them.

The synthesis might be a simpler implementation, a sharper theorem, a
decision to leave the code alone, or a new description of the problem.
Keep the old claim and its strongest counterexample. They let the next
reader tell the difference between a discovery and a change of subject.

## What we want to learn

**Can an agent find the domain in unfamiliar code?** Compare a domain
model with a plain table of actions. Hold back real examples until both
accounts make predictions. Test expert recognition and engineering value
separately. The [earlier field study](../design/interpretations.md#retrieval-measured-once)
found the same seven callers with a graph and with text search. A richer
description has to earn the effort it costs.

**Can a machine improve an implementation and the theory behind it?**
Compare guided and unguided search, explicit proofs and transported
proofs, and multiple implementations of one measured operation. Give an
independent reader control of the evaluation cases. Then ask whether an
improved search procedure can itself propose a better successor.

**Can we catch the ways our instruments mislead us?** A timer can change
a gesture. Counting work can make a cheap run expensive. A test can reward
a program for refusing an input its predecessor accepted. Deliberately try
a result-preserving slowdown and a cheap implementation that subtly changes
the result. A method unable to tell these apart needs repair.

**Can an explanation be handed on?** Try removing the tools. Try changing
just one assumption. Which old claims are still true, which are still
relevant, and who needs to hear about the change? A library that knows
how to forget a recommendation while preserving its reasoning could be
as useful as one that knows how to retrieve it.

## Orchestrating independent studies

The first Beads epic **`MetaCoding-dw2q`** is closed. See the
[results and fresh challenge](results.md) and [replay guide](replay.md). The intention to preserve knowledge extends
beyond the lifetime of the epic. These pages explain the questions. Beads
holds assignments, dependencies, acceptance criteria and outcomes.

```sh
bd show MetaCoding-dw2q
bd children MetaCoding-dw2q
bd ready
```

With Intention available, `map --current MetaCoding-dw2q` pins the plan
for inspection. Use `bd ready` for follow-up work. The two earlier studies, `MetaCoding-r2ib` and
`MetaCoding-eyga`, retain their original IDs. The plan uses research
briefs. It grants no change to shipped behavior or to companion repositories.

One pairing to try again is a domain modeler predicting what a DJ control
will change and a performance researcher asking what Reflect spends to
reject an unaffordable step. They share a question about which differences
matter, but neither needs the other's result. A third researcher can
start a portable account of the existing register study. Keep the person
testing its recovery away from the author's working notes.

The studies include a deliberate test of our urge to simplify. Given a
fixed set of permitted actions, how many distinct states must we keep
to predict what the next caller can see? Compare that minimum with what
a domain expert needs to explain a decision. They may differ. Keep a
human distinction even if it disappears from an efficient executable
representation when it matters for explaining or contesting an outcome.

### What to hand a researcher

> Take one ready study. State the decision it could change and the simplest
> competing explanation. Pin the source, evidence and workload you actually
> used. Before trying to improve anything, write down a case your method
> could get wrong. Report what you supplied by hand, what was found, what
> was checked, what remains unknown and what it cost. Leave another person
> a way to reproduce or challenge the result.

Each brief names a distinct output directory. Keep shared indexes and
synthesis with the coordinator so independent workers can proceed in
parallel. Use existing authorized source material or a labelled surrogate.
If a particular input, tool or participant is unavailable, say which
conclusion is out of reach. A model-only rehearsal cannot speak for a
performer, a maintainer or a community.

### What to hand a fresh reader

> Here is the claim and the evidence available to its author. Where could
> that claim fail even if the reported checks were green? Give the one
> question most likely to change the decision, the competing predictions,
> and the observation that would distinguish them.

For comparisons, freeze the competing accounts before showing the new
inputs. Reveal outcomes and proposed resolutions only after predictions
are recorded. Test the method itself with three readings of the same work.
Compare the author revisiting it, a fresh person doing an ordinary review
and an equally fresh person practicing Elenchus. Give them equal evidence
and time. Otherwise we might credit a particular way of questioning for
the simple benefit of a second pair of eyes.

If the author and reader agree, look for a
shared assumption. If they disagree about an intention, carry the actual
choice to a person who can make it. An agent's successful completion of
a task does not grant that authority.

### How the studies meet

A study can return an adverse result. Its dependent study then begins by
asking whether the premise still holds. The library recovery test needs
an actual handoff. A self-improvement claim needs a cost audit. A rehearsal
of cross-agent steering needs both a real distinction and a human decision
scenario. Separate experiments can proceed while those questions remain open.

The closing Elenchus belongs to someone who did not write the campaign's
claims. Read the work as a whole. **Which apparent gain vanishes when
we count what we left out?** Preserve dissent and name one practice to
keep, change or retire, with reasons. A result that makes the next round
smaller and more honest is worth keeping.
