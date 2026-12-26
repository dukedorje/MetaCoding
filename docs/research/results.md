# What survived the first Elenchus campaign?

Two rules fit every example we gave the machine. An AI put the correct
rule first. A fresh reader put the other rule first. **Both searches
finished faster than the baseline. One gave the wrong answer.**

That is the most useful change to our thinking from these 17 studies.
When two explanations fit, keep them both long enough to ask where they
disagree. We still want help inventing hypotheses. We have less reason
to trust the order in which they arrive.

## Try it

From the repository root, with Python 3 and Bun installed, run

```sh
bash docs/research/replay.sh
```

The default checks 13 portable replays. The [replay guide](replay.md)
covers the complete set of 20 checks, including Lean, AnTT and companion
projects. A passing replay can reproduce a failed hypothesis.

Open the [offline conductor](../spikes/conductor-rehearsal/index.html)
locally. Try an interval of one step. Approve exploration, step twice,
then switch to independent exploration. Reveal a discovery. Compare
holding for review with informing and continuing. Change the meaning
of the goal and backtrack. The page runs the same policy as the checks.
It cannot authorize real agents or deploy a change.

## The question that separated the rules

Suppose we pack two batches in containers of five. Would we need the same
number of containers if we pooled the batches? The [guidance trial](../spikes/guided-inquiry/finding.md)
supplied ten examples and 48 possible formulas. Two formulas matched all
ten. The AI preferred the one that passed every remaining case. The other
failed on 17 of the 81 pairs in the grid.

The [fresh reading](../spikes/campaign-elenchus/finding.md) deliberately
reversed the advice. The search again stopped at the first apparently
perfect explanation. The trial measured sensitivity to order. It did
not measure how often an adviser can choose well on unfamiliar problems.

**Our synthesis.** Enumerate the surviving explanations and find the
first pair where they disagree. One batch has one item. The other has
five. Separately they need two containers. Together they still need two.
That answer distinguishes the rules. [Run this retrospective check](../LEARNINGS.md#a-synthesis-you-can-reproduce).
It costs extra search and a new observation.

A separate verifier went further. For any two nonempty batches of any
positive capacity, pooling saves one container precisely when the contents
of their last two containers fit together. [Lean checked the generalization](../spikes/guided-inquiry/Independent.lean)
after the trial. That proof stands regardless of which hypothesis was
suggested first.

## What changes an engineering decision?

| Decision | Evidence and limit |
| --- | --- |
| Combine two DJ transport updates? | On a shipped HeyDJ row, 28 of 1,355 direct splits changed the coordinate after a resize. None did through the normal frame scheduler. Preserve the scheduler boundary. We did not test audible effects. |
| Keep the full state? | For a small register with nine populated states, observing acceptance needs three states. Observing the value after updates needs nine with strict writes and seven when ties replace. Changing the legal inputs can change these minima. |
| Port a Rust selector to TypeScript? | The right tie-break matched on the small ASCII cases. Large timestamps lost integer precision and some Unicode IDs sorted differently. The offline index also missed a caller that text search found. |
| Use domain-driven design for every prediction? | With 11 training examples, a plain table and a domain account both predicted eight ordinary histories and missed two API stress histories. We still need practitioners to judge whether the language helps them correct a model. |
| Require a special review ritual? | The author, an ordinary reviewer and a fresh Elenchus reader made the same four decisions. The original answers were already correct. Word and turn limits matched, elapsed time was unmeasured. |

## How far did Reflect get?

[The runner proof](../spikes/reflect/RunnerBench.lean) establishes identical
returned states for every fuel budget and state in the priced runner model.
On a loaded step that rejected a large text, a bounded scan avoided walking
the whole list. The timed comparison covers that step. It leaves the
performance of a complete application open. The [cost audit](../spikes/reflect-cost-audit/finding.md)
shows why we need separate checks for doing too much work and charging
the wrong amount.

A [quoted Reflect program](../spikes/reflect-policy/reflect/promote.hom)
reproduced two changes to the order of experiments. Its selection rule
stayed fixed. The [independent judge](../spikes/reflect-policy/independent/finding.md)
counted 85, 71 and 57 probes on a withheld batch designed to favor
reordering. Add 298 tests to propose and 245 to check the successors,
and the first batch costs **600 instead of 85**. All orders tied when
every possible input occurred once. The quoted program ran on an existing
host binary of unverified provenance. We have no general self-improvement
claim.

## What deserves to travel?

The short note and the longer [library entry](../spikes/library-entry/bundles/entry/README.md)
both supported reconstructing the register. Both readers saw the same
Python source and examples. Both JavaScript ports lost precision on the
same large integer. Only the long account gave its reader the history of
a withdrawn claim. In the sharing rehearsal a retained objection still
contained a restricted count after the recommendation was suppressed.

A change of intention raises a separate question. Which uses of an old
result should we revisit? A link walk missed two of six rechecks under an
independent reading. The original author scored the same walk differently.
A steward still has to decide what can travel. The [Living Library](../discussions/living-library.md)
is an intention that extends beyond these synthetic tests.

## The seventeen findings

- [HeyDJ clock](../spikes/heydj-clock/finding.md)
- [Domain predictions](../spikes/domain-predictions/finding.md)
- [Intention dialogue](../spikes/intention-dialogue/finding.md)
- [Library entry](../spikes/library-entry/finding.md)
- [Guided inquiry](../spikes/guided-inquiry/finding.md)
- [Question the method](../spikes/question-the-method/finding.md)
- [Proof boundary](../spikes/proof-boundary/finding.md)
- [Reflect runner](../spikes/reflect/finding.md)
- [Reflect cost audit](../spikes/reflect-cost-audit/finding.md)
- [Reflect policy](../spikes/reflect-policy/finding.md)
- [Recover the library](../spikes/recover-the-library/finding.md)
- [Conductor rehearsal](../spikes/conductor-rehearsal/finding.md)
- [Change impact](../spikes/change-impact/finding.md)
- [Minimal state](../spikes/minimal-state/finding.md)
- [Library dissent](../spikes/library-dissent/finding.md)
- [Transfer](../spikes/transfer/finding.md)
- [Campaign elenchus](../spikes/campaign-elenchus/finding.md)

## Limits

Counts on this page come from the findings linked above. This page adds no new measurement. Companion clocks, proofs and sibling repositories stay opt-in. A model trial speaks for that trial.
