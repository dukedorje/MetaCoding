# What could software development learn to remember?

*Four possibilities for future work. Each starts with something we can
inspect today and ends with a question that could change our minds.*

Imagine opening a slow function and finding a note beside it.

> We tried processing these events in parallel. The total came out right,
> but the first warning moved. Here are the two events that exposed the
> problem. Here is the weaker rule that let us parallelize the expensive
> part anyway.

I'd want that note even if I never used the proposed optimization. It
tells me what somebody already learned the hard way. Could we make that
knowledge useful to a developer working in another language, on a problem
the original author had never heard of?

## 1. A library you search by asking what can change

Consider the [warehouse report](two-searches.md). It needs the total
change and the lowest running balance. Now imagine an editor checking a
string of parentheses. Count an opening parenthesis as `+1` and a closing
one as `−1`. A string is balanced exactly when it ends at zero and never
goes below zero. Here we assume a single kind of bracket and no quoting
or escape rules.

The warehouse and the editor can use the same rule for combining adjacent
blocks. The editor gets an appealing option for handling an edit in the
middle of a large file. Recompute the summaries along one path in a tree.
The two programs might share no interesting names or dependencies.

Try adding a second kind of bracket. The string `([)]` passes the count
test. The editor needs to know which opening bracket a closing one matches.
**The boundary of a pattern is part of the discovery.**

A future library might retrieve the combination rule, the two different
interpretations, the proof and that four-character counterexample together.
Our [AnTT experiment](../spikes/compare-antt/finding.md) shows a small part
of the idea. Once we proved how two representations correspond and how
their operations match, we could carry a law from one representation to
the other. Recognizing such a correspondence in unrelated projects remains
open.

**Test the idea.** Give a reader only the editor problem. Can a search
recover the warehouse rule and flag the mixed-bracket failure without
being told either analogy? Count how much of the solution we gave away
in the input description.

## 2. A compiler that asks what the caller can observe

Suppose a program must stop before it spends more than its remaining
budget. With ten units left, a step costing eleven and a step costing a
million both fail the affordability test. If computing the full cost is
expensive, the program might stop counting at eleven.

A real precedent lives in the sibling homoiconic repository, revision
`3122521`, in `kernel/Reflect/RunUntil.lean`. The theorem
`stepCostWithin_eq` relates the capped cost to the full one. The theorem
`runPriced_eq_within` establishes that both runners give the same resulting
state. This argument would need revisiting for a caller that reports the
precise cost of every rejected step.

In MetaCoding, the [Lean experiment](../spikes/compare-lean/finding.md)
checked that a compiler used a proven replacement at one call site. We
haven't measured a speedup there. A future optimizer could search for
similar opportunities to stop early or store less information, then compare
the surviving programs under the caller's actual workload.

**Test the idea.** Choose one measured bottleneck. Preserve exhaustion,
failure and successful results. Withhold the proposed optimization. Can
the system find a cheaper program, prove the relevant claim and show that
the compiled caller runs faster or allocates less? Include small inputs
where the extra machinery might cost more than it saves.

## 3. An agent that chooses experiments

Our [implementation search](../spikes/search-to-proof/finding.md) started
with 24 ways of summarizing a list of ranks. Four agreed on the first
40 histories. Two silently capped their answer. A single new input, `[3]`,
exposed them. Lean checked the counterexample and a general theorem about
one surviving expression. We supplied the search space, the cap and a proof
strategy.

A more capable agent might notice that every example lies below a
threshold, invent a capped competitor and ask for the first input outside
the observed range. A deterministic program could execute the test and
keep the result. If both programs still agreed, the agent could propose
another explanation.

This also works in the other direction. When a proof gets stuck, an agent
can suggest changing the question. In our [fold experiment](../spikes/conditional-theories/finding.md),
the original question started with an empty accumulator. The useful helper
explained how to continue from *any* accumulated value. That stronger
statement also describes how to resume a computation from a checkpoint.

**Test the idea.** Give a fixed search and an AI-guided search equal total
budgets on unseen tasks. Charge both for preparing examples, checking guesses
and reviewing failures. Preserve the losing suggestions. They tell us
whether the agent contributed a new idea, found a familiar one sooner,
or led the search away from an obvious answer.

## 4. An organization that can explain its own rules

Suppose a migration turns up five versions of “cancel an order.” Two
release inventory immediately. Three wait for confirmation. An agent might
find the split, locate the customers affected by each policy and prepare
the [one scenario](requirements.md) a maintainer needs to decide between
them.

Over time, a codebase could accumulate a record of what people intended,
which facts they observed, what they proved and which exceptions they
chose deliberately. When a policy changes, a tool could find the tests,
optimizations and previously safe substitutions that depended on it.

The risk is that a system learns to make its own score improve by quietly
narrowing the question. An agent can make a difficult equivalence true by
excluding every troublesome input. Our [experience with independent
evaluation](../articles/friends-with-ourselves.md) is a reason to keep
the original examples, the human decision and the proposed implementation
separately inspectable.

**Test the idea.** After a real policy change, can a new teammate explain
which guarantees have expired and why? Give them the code and tests first.
Then let them use the proposed record. What did it help them find that
they would otherwise have missed?

## A milestone worth aiming for

A developer writes the clearest version of an operation they can. The
system discovers an optimization the developer didn't suggest, explains
the rule that makes it safe, checks the replacement and measures a material
improvement. Later, someone else reuses the rule in a second domain and
can say exactly where it stops applying.

The last part is what would make this cumulative. The second developer
gets to start with a discovery the first one earned.

[The Living Library of Alexandria](living-library.md) · [Research program](../research/README.md) · [Back to the discussions](README.md)
