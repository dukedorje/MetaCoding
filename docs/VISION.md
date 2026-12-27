# MetaCoding — Vision

A client retries a request to save the value `7`. One implementation
accepts the repeat. Another ignores it. Both display `7`.

A developer has a faster version ready. The tests pass. Then someone
asks, **“Who gets notified twice?”**

That question changes what we have to prove. It might also change what
we want the software to do.

**MetaCoding should help people and their agents discover what must stay
true when they change software, and recognize when it is time to change
their understanding instead.**

## Elenchus

We call this practice *Elenchus*. Someone offers their best account of
how a system works. Someone coming to it fresh looks for an experience
that would put that account in doubt. Together they ask what the
disagreement teaches them.

In the [original charter](design/epistemology-charter.md#dialectic-as-the-method),
Elenchus named the fresh reading. We now want to let the possibility of
that question organize the whole inquiry. From the moment we make a claim,
a future reader should be able to tell what would change our minds.

In the retry example, three kinds of knowledge meet.

- **Observation.** The two calls return different acceptance flags. We can
  [run the example](discussions/try-it.md) and inspect where each flag goes.
- **Mathematics.** We can state precisely when two rules agree and
  [check a proof](spikes/conditional-theories/finding.md) under named
  assumptions.
- **Intention.** A person who depends on the notification can tell us whether
  it acknowledges a request or announces a change. Those are different promises.

A proof can settle a disagreement about consequences. It cannot choose
which promise to make. And a vote cannot make an observed failure disappear.

## Two searches, each changing the other

We search for implementations that satisfy a theory. We also search for
the theory that explains the implementations. A theory here is a set of
rules and the assumptions they depend on.

If a replacement fails, we might have found a missing requirement. If a
requirement turns out to be stronger than anyone needs, a whole family
of cheaper implementations may become available. Sometimes the failure
reveals that one word, like *position* or *available*, has been carrying
two meanings. That is a reason to [revisit the domain](research/domain-discovery.md)
with the people who know it.

This is how we hope to find **design patterns in the wild**. A warehouse
ledger and a text editor can [share a way of summarizing history](discussions/two-searches.md)
without sharing names, code or a programming language. Keep the example
that breaks the analogy alongside the insight that made it useful.

## Where we can start

Today MetaCoding builds a [local code graph](design/mcp-surface.md).
Developers and agents can find callers, inspect dependencies, make a
change, run tests and check the refreshed index. Gaps in coverage matter
when deciding who depends on a behavior.

In [separate experiments](design/interpretations.md#replay), AI suggestions
have guided a deterministic search, counterexamples have ruled out
candidates, and Lean has checked a replacement that the compiler used.
The proofs cover particular models. General discovery and safe automatic
rewriting of existing software remain research questions.

We want to learn from three [proving grounds](research/proving-grounds.md).

- **HeyDJ** asks how much of a complicated domain we can recover from
  incomplete evidence, and where a small difference becomes consequential.
- **Reflect**, in homoiconic, supplies a verified transformation library.
  In the [self-inspection experiment](../research/reflect/self-diagnosis.md)
  a program carries its own template and builds a successor from measured
  alternatives. MetaCoding explores possibilities. The recipient can check
  the result without trusting the search or installing MetaCoding.
- **intentional.agency** is where we want to explore how people steer
  work across agents and projects, especially when a discovery changes
  the intention they started with.

## Can the search improve itself?

Start with a promise and a way to refute it. Keep the original quote,
the workload and the checking rule outside the parts a candidate may
replace. Compare the cost of diagnosing and changing the program with
the work saved by using it. Preserve the cases where the winner lost.

The [next experiment](../research/reflect/transfer.md) found a cheaper
inspection strategy and a generated engine with a checked proof. Its
training victory did not carry over to total cost on new workloads.
A different meaning of “withdraw” broke the rewrite itself.

For the next search, ask which differences the intended caller can
observe, then try to find a caller or workload that breaks the claim.
Keep those counterexamples. Test a revised strategy on fresh families
before treating it as a general improvement.

## What should outlive the program?

Imagine someone a century from now recovering a way of computing that
our tools can no longer run. They can understand the problem in the
words of the people who had it, reconstruct the argument, find its limits
and contribute a correction. That is the intention behind the
[Living Library of Alexandria](discussions/living-library.md).

Its first test is much closer. Can an unfamiliar developer make a better
decision tomorrow because we preserved what we learned today?

## What would change our minds?

Give two teams the same real change. Compare ordinary source search, the
graph and the [proposed method](research/README.md) under comparable budgets.
Count the time spent on explanations, false leads, proof and review. Ask
what mistake someone avoided or what work they could safely reuse.

If a short test settles the decision, keep the test. If a domain model
adds vocabulary without improving a prediction, simplify it. If a fresh
reader exposes a cost we left out, reopen the claim of improvement.
Elenchus applies to the method itself.

MetaCoding owns code indexing and understanding. The companion projects
retain their own decisions. Orchestrators tracks work across changes and
Dreamball defines how its containers communicate.
