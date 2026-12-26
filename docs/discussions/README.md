# Searching for programs and the rules they obey

Suppose you inherited a million inventory transactions and a report that
takes ten minutes to run. You can search for a faster way to produce the
report. You can also ask what information the report actually needs. The
second search might change the first one completely.

You'll see us call a set of rules and their assumptions a *theory*. A
theory might say when a retry is harmless or when it is safe to process
events out of order. Searching for a theory means asking which rules
hold, what they depend on and which example would prove us wrong.

These discussions are for people and coding agents exploring that idea.
Each starts with a decision you could face on a project. You can read them
in any order.

| Your question | Start here |
| --- | --- |
| Why organize research around a question? | [Elenchus](../research/README.md) asks how we would know if an improvement made things worse. |
| Can I try this on a change today? | [Would you approve this one-character change?](try-it.md) Run a small example, inspect the caller and challenge an AI suggestion. |
| How can learning a rule lead to a new algorithm? | [How much history does a warehouse need?](two-searches.md) Derive a faster approach with pencil and paper, then find where it breaks. |
| What if nobody remembers the requirements? | [Which question should we ask next?](requirements.md) Use disagreement between possible rules to design a useful conversation. |
| Where could this lead? | [What could software development learn to remember?](possibilities.md) Explore a compiler that searches, a library of transferable ideas and a test of whether either helps. |
| How could this outlive our tools? | [The Living Library of Alexandria](living-library.md) asks what a future reader should inherit, who has a say and how we could tell whether knowledge survived. |

## What exists today

**In the product**, MetaCoding indexes code locally. Its [tools](../design/mcp-surface.md)
help you find callers and implementations, read source evidence and inspect
dependencies. See the [quick start](../../README.md#quick-start).

**In this checkout**, [runnable experiments](../design/interpretations.md#replay)
explore particular operations. They can find disagreements, propose rules
and check proofs about small mathematical models. The walkthrough includes
saved results for readers without the toolchains.

**In these discussions**, the warehouse, reservation and future compiler
examples are thought experiments. There is no general command that infers
your project's requirements or rewrites it safely. For the direction we're
pursuing, see the [vision](../VISION.md). For the evidence a real change
would need, see the [decision brief](../briefs/interpretations.md).

## A starting prompt for an agent

> Pick one proposed change and one caller that could notice it. Show me the
> lines where the caller uses the result. Give me the shortest input you can
> find that makes the old and new versions disagree. Is that input allowed?
> If you found no difference, tell me what you tried and what you left out.
> If a decision depends on intent, show me two plausible answers and what
> each would change.

A good result might be a regression test, a better question for a maintainer,
or a reason to leave working code alone.
