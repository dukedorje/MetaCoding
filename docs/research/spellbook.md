# Elenchus spellbook for code analysis

A collection of practices to try when reading unfamiliar software. Keep
a practice if it helps someone ask a better question or discover a case
they would have missed. The worked examples use local experiments.
No score here approves a refactor.

## Find the distinction a shared abstraction hides

**Use this when** two fields look redundant, two modules always change
together, or an abstraction seems to leak. Name a caller, an action and
the decision that might change. Ask whether forgetting a distinction
could change that decision, including after one more event.

In [Route 02](../library/register.md), the screen still says A. The
synchronizer has accepted a new write. The next event exposes what the
screen cannot tell you.

### 1. Observe the same event from both sides

Use [the code graph](../design/mcp-surface.md) to find the writer,
reader and competing implementations. Trace the actual branch or return
value when possible. A shared import or a suggestive name is a reason
to investigate. It says little about what executions have in common.

Choose **one row per aligned event**. For a retry, decide whether the unit
is an attempt or a logical request. For an asynchronous consumer, join on
the event it actually processed. A timestamp bucket or a many-to-many join
can manufacture a relationship.

| Field | What to record | Register example |
| --- | --- | --- |
| `id` | Unique case or event identifier for replay | `A@20:0:a` |
| `context` | A fact available before both observations | Incoming payload repeats the value |
| `left` | What one observer can see | Visible value after delivery |
| `right` | What the other observer can see | Whether the write won |
| `answer` | Decision a named caller will make | Can the next write at clock 15 win? |

Keep the raw trace and the mapping to these labels. Use a constant
context such as `all` for an unstratified study. Choose categories and
the challenge cases before comparing candidate boundaries. Do not put
the answer, a unique ID or a consequence of the decision in the context.
Run alternative plausible contexts separately. Conditioning can also
create a dependence.

### 2. Compare the overlap before and after context

From the repository root, with [Reflect lab prerequisites](../../research/reflect/README.md#try-it)
and Bun for this example, run

```sh
cd research/reflect
bun register.ts base | ./lab.sh overlap
bun register.ts challenge | ./lab.sh overlap
bun register.ts clock-check | ./lab.sh overlap
bun register.ts witness
```

For another codebase, pipe an array of 1–128 objects with those five
nonempty string fields to `./lab.sh overlap`. IDs must be distinct.
If an observation is absent, distinguish a genuine absence from a
failed trace. Record missing coverage separately instead of quietly
dropping rows or counting instrumentation failures as program behavior.
The analyzer treats labels as categorical and weights every row equally.
The exact integer factors can exceed the precision of a JavaScript
number. Use the reported `exactZero` or parse the integers losslessly
when checking an equality.

The measurements use the empirical distribution of **paired values**.
Two columns can each have one bit of entropy and still be copies,
opposites or independent. Comparing their two entropy numbers alone
cannot tell which.

In the formulas below, C is context, L and R are the two observations
and Q is the caller's answer. These measurements are symmetric when
exchanging the two sides of a shared-information calculation. They
do not establish a direction of influence.

| Read this output | Ask this question |
| --- | --- |
| `shared` | How much does seeing L reduce uncertainty about R? |
| `sharedGivenContext` | How much does L still tell us about R within C? |
| `rightGivenContextAndLeft` | Which distinctions in R remain after keeping C and L? |
| `answerGivenAll` | Can even the combined view determine Q on these rows? |
| `rightContribution` | How much does adding R reduce uncertainty about Q given C and L? |
| `leftContribution` | What does adding L buy in the opposite direction? |

The [conditional mutual information](https://people.ece.cornell.edu/zivg/ECE_5630_Lectures11.pdf)
in `sharedGivenContext` is

$$
I(L;R\mid C)=H(R\mid C)-H(R\mid C,L).
$$

For the actual decision, `rightContribution` is

$$
I(Q;R\mid C,L)=H(Q\mid C,L)-H(Q\mid C,L,R).
$$

A residual is uncertainty about labels. It need not be a field that can
be peeled off and stored separately. The contribution can include a
distinction that is useful **only in combination**. For example, if two
independent fair flags jointly determine whether exactly one is set, neither
flag predicts the answer alone. Once you know either one, the other is
decisive. Never delete both based on separate one-at-a-time tests.

### 3. Try to break the boundary

Read `conflict` before ranking the scores. It gives two IDs that agree
on the retained view and disagree on the target. Trace both to source.
Ask which missing datum, policy or assumption would distinguish them.
If the difference is harmful, one valid pair can outweigh a low average.

| Finding | Next move |
| --- | --- |
| Association disappears within context | Vary each side while holding the shared cause fixed. Check for an untested context. |
| `matchingPairs` is zero | The sample never challenged that key. Create two different histories with the same key. |
| `answerGivenAll` has a conflict | Change the observation set or refine the question. Even both sides together missed something. |
| Dropping one side creates a conflict | Reproduce it by changing only the proposed abstraction. Preserve the original behavior as a control. |
| A field appears redundant | Change event order, caller, version or legal continuation. Look for a witness outside the original workload. |

The three statuses are `no-matched-pairs`, `conflict` and
`agrees-on-matches`. Repeated identical rows inflate `matchingPairs`. Check
`joinOnContext.extraRightLabels` for alternatives actually seen at
the same context and left label. Check the converse for left labels.
`contextsWhereBothVary` counts contexts in which both columns have
multiple labels. In a sparse or high-cardinality sample a perfect score
can mean that every key happened only once. Report the sample, variation
and failures alongside bits. Use new groups, time periods or inputs for
transfer testing. This tool has no model of sampling error.

### 4. Give normalization its own test

Try splitting the observed triples into `(C,L)` and `(C,R)` and joining
on C. Compare the set of reconstructed triples with the observed set.
`joinOnContext.missingExample` gives a combination the join adds and
the two rows that contributed its halves. The pair is a concrete next
question. Could that combination actually happen? If so, the sample
may have missed a case. If impossible, the proposed split erased a
constraint.

This is a [lossless-join question](https://www2.cs.uh.edu/~dss/teaching/COSC6340/public/textbooks/GarciaMolinaUllmanWidom-DBsys.pdf#page=158)
on the observed **set** of triples. It ignores multiplicity, identity,
order and Q. A clean rejoin can coexist with unequal frequencies and
positive mutual information. A database design needs its own keys,
dependencies and guarantees across all legal instances. Never infer a
normal form or domain boundary just from association.

### 5. State the leak in the caller's language

Write one sentence someone could disprove. For example, “If two replicas
display the same value, the next write will be accepted by both or by
neither.” Keep the two witness rows, the caller's response, and a
continuation that exposes the difference. Compare the consequence and
cost of preserving it. A display can legitimately ignore a clock that
a merge operation needs. This may suggest two interfaces over the same
state. It does not by itself justify two services.

Record the destination, the route and where it stops working in the
[Living Library](../discussions/living-library.md). In the logbook,
include which cases influenced the model and which were fresh tests.

## What is checked

[Overlap.lean](../../research/reflect/Overlap.lean) uses the existing
[exact finite entropy factors](../../research/reflect/information.md).
The two integers in `ratio` encode `2^(N · bits)`. `exactZero` compares
them directly. The bit display is approximate. Lean proves symmetry,
the redundancy implication, and the following sample-level results.

- `drop_iff`. If C, L and R together determine Q, zero right contribution
  is equivalent to C and L alone determining Q. Without that first
  premise, zero can simply mean both views are equally inadequate.
- `common_iff`. If all recombinations of L and R within each context occur,
  any Q predictable separately from either side plus C is already
  predictable from C. To see why, take two rows in one context. A row
  with the first's L and the second's R must exist. It has to agree
  with the first answer through L and the second answer through R.
- `factorization_closes`. If the conditional frequencies factor exactly
  within each context, recombining the two projections adds no triple.
  Both marginal counts are positive for each proposed pair, so its joint
  count must be positive. The converse fails on the skewed test. The
  Lean premise is stated in counts, independently of real logarithms.

The [replay tests](../../research/reflect/overlap_test.py) compare the
executable report with independent counts and conditional entropies,
including a shared cause, interacting flags, skewed frequencies and
missing evidence. Run `./lab.sh overlap-test | diff -u overlap.txt -` in
`research/reflect`. The TypeScript kernel and the interpretation of a
particular event are outside the Lean proof.
