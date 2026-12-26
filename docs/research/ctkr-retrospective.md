# What we learned from CTKR

**26 December 2026.** We retired CTKR as a direction for MetaCoding.
Our [current vision](../VISION.md) keeps the original question. How do we
recognize the same idea in programs written by different people, in
different languages, under different names?

## What we tried

We compared how functions connect to their neighbors, grouped related code,
and looked for matching relationships across repositories. Category theory
gave us a way to ask which relationships should survive a rewrite. The [original plan](../design/ct-pipeline.md) and
[research notes](../design/category-theory-research.md) record that reasoning.

## What worked

The [farmOS port study](../design/where-the-techniques-shine.md) reported
that 117 of 147 declared modules each mapped to a single group in the
dependency graph. That helped choose the order of the port. Where the
groups cut across the declared modules, we had a reason to look for
dependencies that the directory layout hid.

The study also recorded a build that passed all 29 of its own tests but
failed three of 17 checks based on the running source system. The builder
had carried the same mistaken assumption into its tests. Independent
examples gave us a way to catch it. These results came from one port with
a runnable source system.

## Where we changed course

Similar wiring left the decisive question open. Two functions can call
the same comparison routine and choose opposite winners. In our
[selector study](../design/interpretations.md#retrieval-measured-once),
the graph and a text search found the same seven callers. We chose four of those
callers by hand. [Running examples](../spikes/discover-operations/finding.md)
showed which chose the earliest event and which chose the latest.

The mathematical names also made a simple question harder to ask. Someone
deciding whether to reuse a function needed to know what it would do on a
tie. Explaining the old terminology still left them needing that answer.

## What still looks promising

Use dependencies to narrow a search, find callers affected by a decision,
and suggest examples worth running. Then try to break a proposed rule.
The [conditional theory experiment](../spikes/conditional-theories/finding.md)
shows how a counterexample can reveal a missing requirement and how a proof
can show that a proposed restriction is stronger than necessary. The open
question is whether this saves work on an unfamiliar project.

The [batch commands](../../ctkr/README.md), [tool names and aliases](../design/structural-analysis-terminology.md)
and [artifact formats](../design/ctkr-artifacts.md) remain available for
existing users. This change of direction removes no code or interfaces.
