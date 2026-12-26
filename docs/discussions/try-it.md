# Would you approve this one-character change?

*A walkthrough using the code in this repository. Run the commands from
the repository root. The first example needs only Bun.*

A patch changes `>` to `>=` in the [register's `set` method](../../src/kernel/lww.ts).
The author says a retry writes the same value, so the change is harmless.

Before reading further, decide what you'd test.

## Run the existing implementation

```sh
bun -e '
import { LwwRegister } from "./src/kernel/lww.ts"
const r = new LwwRegister()
const stamp = { physical: 10, logical: 0, replicaId: "A" }
for (let i = 0; i < 2; i++) {
  const accepted = r.set(7, stamp)
  console.log(JSON.stringify({ accepted, value: r.value }))
}'
```

The current implementation prints

```text
{"accepted":true,"value":7}
{"accepted":false,"value":7}
```

The second write leaves the stored value alone. The return value also tells
the caller that the write lost. Changing the comparison would turn the
second `false` into `true`.

Imagine two callers. One redraws a label from `r.value`. The other sends a
notification whenever `set` returns true. The second caller gives us a
reason to care about an output that a storage test might ignore.

On your own project, find the actual caller before deciding. With a
[resolved index](../../README.md#quick-start), use
[`graph_callers`](../design/mcp-surface.md#graph_callers) to find references.
Open the lines that consume the result, including wrappers that translate
it into an effect. Check the index covers the relevant files. If a callback
comes from configuration, search for the registration with
[`code_search`](../design/mcp-surface.md#code_search) too. An empty result
may mean that the index missed a dependency.

## Ask when the change would be safe

The [experiment](../spikes/conditional-theories/finding.md) compares the
current rule with a version that accepts ties. We fix the clock's logical
counter and replica, so we can describe the remaining number as a rank.
The higher rank wins.

For two registers starting with the same event, we asked when they would
agree **after every subsequent write**.

| What the caller reads | What the model requires at each write |
| --- | --- |
| The winning rank | No restriction |
| The stored value | If the incoming rank ties the current winner, the values must match |
| Whether the write was accepted | The incoming rank must differ from the current winner |

Try breaking the middle rule. Suppose the register already holds rank 8.
Two events with rank 4 carry different values. Neither can win. A rule
forbidding *all* conflicting ranks would forbid this harmless case too.
Our experiment deliberately includes conflicting equal stamps outside the
kernel's usual assumptions. Replaying the very same event, as in the first
example, is enough to expose the acceptance difference.

## Give an AI a chance to be wrong

This command prints the [question](../spikes/conditional-theories/brief.md)
and 81 rows of observations using Bun. It makes no model call.

```sh
bash docs/spikes/conditional-theories/repro-command.sh --brief
```

Give that output to a fresh agent without the implementation or the answer
table above. It can propose comparisons worth trying and a condition for
each output. The [saved reply](../spikes/conditional-theories/guide.txt)
is four lines of data. The search accepts only names from a fixed list of
expressions. It never runs the reply as code.

With elan at `~/.elan/bin/lean`, run the two experiments below. They use
Lean 4.35.0, which elan may download on first use. You can also
[read both runs](../spikes/conditional-theories/evidence.log).

```sh
bash docs/spikes/conditional-theories/repro-command.sh
bash docs/spikes/conditional-theories/repro-command.sh --guide docs/spikes/conditional-theories/poor-guide.txt
```

Look for `payload plain` and `payload features`. The first number counts
conditions visited before and including a match. In the recorded trial,
plain enumeration took 257 candidates. A simple preference for comparing
corresponding fields took 29. Prioritizing the AI's suggested comparisons
took five. These counts leave out the cost of asking the AI. In the second
run, look for `rejected hint`. The search produces an input that contradicts
the guess and continues. The same proofs check in both runs.

Open `Traces.lean` in the scratch directory printed by the command. The
`↔` in `payloadTrace` means the condition is necessary **and** sufficient.
Lean checked that claim for arbitrary finite sequences of natural-number
events in the model. The connection to the real register rests on the
81 single-step comparisons. An automatic rewrite of the TypeScript would
need more evidence.

## What goes in the review?

Here is a useful reply even if you never run Lean.

> The retry keeps the same stored value but changes the return flag.
> Please keep the strict comparison if we promise to distinguish a replay
> from a winning write. If we want to accept replays, let's check which
> callers act on that flag and add a test for the intended behavior.

If the code under review uses a different type of state or another policy,
the existing scripts will need a new adapter and possibly a different
model. The technique you can take with you today is to name the observation,
find a disagreement and decide whether the caller can encounter it.

[Back to the discussions](README.md) · [What if nobody remembers the policy?](requirements.md)
