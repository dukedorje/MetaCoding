# When can a developer reuse an implementation?

**Decision for the next experiment, December 2026.** Give a developer
considering a port a way to challenge one proposed substitution. Start with
the smallest input that changes their decision. Keep automatic source rewrites
and a new MCP interface out of this trial.

## The decision a developer faces

The [Python bucket function](../../ctkr/ctkr/label_roles.py) says it groups
symbols identically to [TypeScript](../../src/ctkr/homProfile.ts). An agent
moving a role analysis between them needs to know whether symbols stay
together. Comparing the serialized strings would flag harmless formatting
differences. Comparing the groups finds a more serious problem.

At the default granularity of four, Python puts `[0,1]` and `[1,7]` together.
TypeScript separates them. One component lands exactly halfway between buckets.
The [probe](../spikes/discover-operations/finding.md) found 75 disagreements
among 3,240 pairs on a small, exhaustive grid. A developer can now turn one
pair into a regression test and decide which rounding policy to preserve.
The experiment leaves that policy open.

## Smallest useful result

From a proposed pair of functions and a real caller, give the developer a
short, reproducible answer to three questions.

1. **What must stay the same?** Name the allowed inputs, observable outputs,
   relevant future calls, errors and effects. Cite the caller that needs them.
2. **What can distinguish them?** Return a replayable example, or the exact
   bounds searched and what remains unknown. Flag examples outside the valid
   input domain separately.
3. **What can be reused?** Link the exact theorem and the expression it
   covers. Identify any missing connection to the production source. A test
   can justify rejecting a substitution even when neither implementation has
   a formal model.

The [worked record](../design/interpretations.md#worked-record) illustrates
the answer for an operation that selects a winner. It also shows why a proven
maximum rank may be insufficient for a caller that reads the winner’s identity.

## Choices supported by the evidence

Use **Lean** first for an executable definition and a verified change of
implementation. In the sibling homoiconic repository at `3122521`,
`kernel/Reflect/RunUntil.lean` already proves `runPriced_eq_within` and uses
`@[csimp]`. The [local control](../spikes/compare-lean/finding.md) shows how
to inspect the affected caller. The next Reflect experiment needs a real
bottleneck, preservation of budget and failure behavior, and measurements of
time and allocation on the same workload.

Use **AnTT** when changing representations creates repeated proof work.
[The trial](../spikes/compare-antt/finding.md) transported an identity law
across an equivalence that preserves an operation. Compare the next such
proof with an explicit Lean simulation, including the cost of establishing
the correspondence. Keep Rattle as a possible later target for low-level
code. Its [zlib example](https://github.com/anthropics/rattle/tree/main/rattle/examples/zlib)
checks three Rattle implementations against shared contracts. We did not run
the Rattle backend here.

Use [QuickSpec](https://github.com/nick8325/quickspec) to propose equations.
Require a separate proof for unrestricted claims. We did not build
[HipSpec](https://github.com/danr/hipspec) because its documented setup
targets GHC 7.8.3 and a historical QuickSpec. The [experiment](../spikes/explore-laws/finding.md)
used GHC 9.6.7 and QuickSpec 2.2.2.

## What would change this decision?

Hold out a real repository in another language. Before candidate selection,
have an independent reader derive the observation and valid inputs from the
caller and record the expected decision. Include one valid near miss and an
implementation with different internal structure. Keep the source revision,
time budget and access to tests fixed. Compare source search alone, the graph,
and the graph plus probes. Record missed candidates, false matches, correct
decisions, abstentions, time spent writing adapters and proofs, and any
regression test the developer keeps.

Expand the trial if the probes expose a material error the cheaper methods
miss or allow an independently verified reuse at lower total effort. If a
handwritten example is just as useful, keep that test. If the abstraction
depends on quietly ignoring a caller-visible difference, reject it. A tool
that returns more laws while consuming more review time would miss the point.
