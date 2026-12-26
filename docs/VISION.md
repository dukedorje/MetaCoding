# MetaCoding — Vision

A client retries a request to save the value `7`. One implementation
accepts the repeat. Another ignores it. Both return `7` on the next read.
Can you swap them?

For a caller that only reads the value, the two agree on this example.
For a caller that sends a notification after each accepted write, the
choice determines whether someone gets notified twice.

**MetaCoding should help you discover what must stay true when you change
code, and give you a way to check it.**

## Start with the caller

Today, a developer and their coding agent can use the [local code graph](design/mcp-surface.md)
to find who calls a function, follow a dependency and open the relevant
source. They can change the code, run the tests, refresh the index and
check what changed. When the index misses part of a project, the agent
needs to see that gap before concluding that nobody depends on a behavior.

We want to take the next question just as seriously. **What could this
caller notice?** A return value, a write to disk, the order of two messages,
or the way the program responds to the next request can all matter.

## Find the rule behind the code

Imagine porting a queue to another language. One project stores items in
two stacks. Another uses a circular buffer. Both return items in the order
they arrived. Then the buffer fills up. Does the next write block, fail,
or discard the oldest item?

A useful discovery might be a short sequence of writes and reads that
exposes the difference. You can keep it as a regression test. A deeper
discovery would tell you the conditions under which the two queues can
stand in for each other, and which of those conditions your application
actually meets.

That's how we want to find **design patterns in the wild**. Across projects
and languages, look for implementations that obey a common rule. Keep the
working examples, the assumptions they rely on and the smallest example
we know that breaks the rule. Give the pattern a name once we understand it.

## Search for better implementations

An AI can suggest a rule or a different way to represent the same information.
A program can search possible implementations and try to disprove the rule.
When it finds an exception, we can ask whether the rule needs a condition
or the code needs a fix. When it finds a proof, we can check the proof
and see exactly which assumptions it used.

Our [first experiments](spikes/conditional-theories/finding.md) found
different rules for the value a register stores and the success flag it
returns. We also [checked a replacement in Lean](spikes/compare-lean/finding.md)
and saw the compiler use it. The proofs cover the mathematical models.
Connecting them to existing programs and measuring whether a replacement
runs faster are separate jobs.

The ambition is to let a developer write the clearest version of an idea,
find a more efficient one, and reuse the reasoning that makes the change safe.

## How we'll know it helps

On an unfamiliar project, can we catch a bad replacement before it ships,
or reuse a good one with less work? Compare the same change using source
search, the graph, and the [proposed discovery tools](design/interpretations.md).
Count missed cases, false leads and the time spent writing tests and proofs.

If a short test settles the decision, keep the test. Spend the effort on
a general proof when other implementations can use it or a mistake would
be especially costly. The [decision brief](briefs/interpretations.md)
describes how we'll test whether the extra work pays off.

## Project boundaries

MetaCoding indexes code and helps people understand it. Orchestrators
tracks the work of changing it. Dreamball defines how its containers
communicate. Each project can use evidence from the others.
