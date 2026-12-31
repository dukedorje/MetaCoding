# Elenchus spellbook for code analysis

A collection of practices to try when reading unfamiliar software. Keep
a practice if it helps someone ask a better question or discover a case
they would have missed. The worked examples use local experiments.
No score here approves a refactor.

## Words

The practices share a small vocabulary. Each word names one specific
thing and comes with a picture to hold while working.

| Word | Meaning | Picture |
| --- | --- | --- |
| machine | One piece of state, its start, the steps a caller invokes and the reads a caller takes | A device with buttons and dials |
| mapping | A rule taking each state of one machine to a state of another | A map between two territories |
| homomorphic | The mapping sends start to start, commutes with every step and keeps every read | Step then map equals map then step |
| invertible | A second mapping undoes the first, in both directions | Nothing lost, nothing invented |
| isomorphic | Homomorphic and invertible | The same machine with different labels |
| projection | Homomorphic, reaches every state of the target and merges some states of the source | A shadow |
| embedding | Homomorphic, never merges and leaves part of the target unreached | A part set inside a larger whole |
| structure | Named steps and the laws they obey, with the states left open | A frame that different machines fit |
| instance | A machine together with the proof that it fits a structure | The word Lean already uses |

A projection behaves like a shadow in three ways. Move the object and
the shadow moves with it. Two different objects can cast the same
shadow. Nobody can rebuild the object from the shadow. The richer
machine is the **source** and the simpler one is its **shadow**. What
the shadow does not show is the **hidden state**. Two source states with
one shadow are a **merged pair**.

Laws are named by the freedom they give a caller.

| Law | Statement | Freedom |
| --- | --- | --- |
| regroupable | Combining `a` with `b` and then `c` equals combining `a` with the combination of `b` and `c` | Split the work into chunks and combine the chunks |
| reorderable | Combining `a` with `b` equals combining `b` with `a` | Accept deliveries out of order |
| repeat-safe | Doing it twice equals doing it once | Retry without harm |
| has an empty | Some value changes nothing when combined on either side | Start from nothing |

## First, carve out the machine

Both mapping practices below start here. For one named caller, write
five lists.

- **State.** What is remembered between calls.
- **Start.** The state before any call.
- **Steps.** The calls that change the state.
- **Reads.** What the caller can learn from the state.
- **Left out.** Payload, errors, timing, effects and anything else you
  chose not to model.

A machine is smaller than an algorithm. In the
[rank fold](../spikes/compare-lean/finding.md), `stream` and `batch` are
two ways of driving one machine over a history. That they agree is a law
of the machine, with no mapping involved.

Then write the **anchor**. It records the source location, the commit
and the traces on which your five lists and the running code agreed. A
machine written from memory is a model of the code. Two of our own
spikes say so about themselves. The
[four-phase proof](../spikes/proof-boundary/finding.md) reads no
separate source program, and the
[search-to-proof certificate](../spikes/search-to-proof/finding.md)
covers the emitted expression and not the TypeScript function.

## Find the distinction a shared abstraction hides

**Use this when** two fields look redundant, two modules always change
together, or an abstraction seems to leak. Name a caller, an action and
the decision that might change. Ask whether forgetting a distinction
could change that decision, including after one more event.

A view that drops a distinction is a candidate projection. The
`conflict` in step 3 is a pair it merges whose answers differ. If the
caller's answer is one the view was meant to keep, the pair refutes the
projection. Otherwise it shows the hidden state.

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

### What is checked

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

## Find a mapping that lets a proof move

**Use this when** one implementation has a proof, a test suite or a
long record of correct use, and another does the same job in a different
representation. The aim is to reuse the first one's results on the
second. The worked example is the
[four-phase scheduler and its bit pair](../spikes/proof-boundary/finding.md).

### 1. Name the proof and price the move

Say which result you want on the other side and who needs it there.
Count the lines of the direct proof. A mapping is a fixed cost that pays
when many results cross it. In the
[cubical lab](../../research/reflect/cubical/notes.md), carrying three
laws across took 28 generic lines plus the homomorphism, and proving
them directly took 7. If one result is all you need, prove it directly.

### 2. Collect candidate mappings

Carve out both machines. Then run both on the same input histories and
pair the states they reach.

| What the pairs show | What it means |
| --- | --- |
| Each state on either side has one partner | A candidate for an isomorphic mapping |
| One state of A pairs with several states of B | B holds something A lacks. Look for a projection from B to A. |
| Some states of B are never reached from A's histories | Look for an embedding of A in B |

Compare counts before searching. Count the reachable states, the lengths
of the cycles each step makes, and which steps undo or repeat
themselves. A mismatch rules out an isomorphic mapping without any
search. The [code graph](../design/mcp-surface.md) can suggest which two
machines to compare. Similar wiring is a lead and
[was never enough to decide](ctkr-retrospective.md).

### 3. Check that the mapping is homomorphic

There are three obligations. Write each by name.

- The start maps to the start.
- For every step, stepping and then mapping equals mapping and then
  stepping. In the example this is `tick_comm` and `reset_comm`.
- Every read gives the same answer on both sides. In the example this
  is `due_comm`.

Test all three on recorded and generated histories first. Prove only
what survives.

### 4. Check whether it is invertible

Check both round trips, `round_to` and `round_from` in the example.
If only one holds, the mapping is a projection or an embedding. Say
which, and go on with the weaker claim.

### 5. Try to break it

| Attack | What to do | In our examples |
| --- | --- | --- |
| Mutant | Change one detail of the mapping. It must fail. | Swapping the bit weights fails at phase 0, `wrong_translation_fails` |
| Count the survivors | Ask how many mappings pass. If several do, the steps do not say which state is which. Add the step or read that does. | `tick` is one cycle of four, so a mapping that commutes with it is fixed by where phase 0 lands. That leaves four. Requiring `reset` to land on the bit machine's reset state leaves one. This is a counting argument and no lemma checks it. |
| Merged pair | For a candidate projection, look for two states it merges whose kept reads differ after more steps. Finding one refutes it. | Phases 1 and 2 agree on `due` now and after one tick, and differ after two, `due_separates_after_two`. So `due` alone is not enough state to carry `tick`. |
| Reading of the domain | Ask the owners which rule they mean | Two withdrawal programs agree under "take what remains" and differ under "decline", in the [transfer study](../../research/reflect/transfer.md) |
| What was left out | Reread the fifth list of each machine | A [rank-only reading can agree while the chosen payload does not](../spikes/discover-operations/finding.md) |

### 6. Name the edge and say what crosses it

| Edge | What crosses |
| --- | --- |
| Same function, no mapping | Callers can swap one for the other |
| Isomorphic | Every result stated in terms of start, steps and reads, in both directions |
| Projection | Laws that hold for every state of the source hold on the shadow. A fact about the shadow's reads holds for the source. Nothing about the hidden state can be said on the shadow. |
| Embedding | Laws that hold for every state of the whole hold on the part |
| Agrees on tests | Evidence. No proof moves. |

For a projection, suppose a rewrite keeps every state's shadow and picks
the same representative for all states with one shadow. Then it keeps
an answer exactly when that answer never differs across a merged pair.
That is `safe_iff`, with those two premises, in
[Information.lean](../../research/reflect/Information.lean).

Our two checkers move results differently across an isomorphic edge. In
Lean each result crosses by its own short argument. In AnTT the mapping
can be used as an equality, so any statement about the machine crosses
with no further work. The
[rank fold in AnTT](../spikes/compare-antt/finding.md) carries a bundle
of laws that way. This applies to isomorphic edges only. Forcing a
projection into that form was tried in the cubical lab and did not pay.

### 7. Check that the proof reaches the code that runs

A proved equality between two functions does not change which one a
caller executes. In the
[Lean rank fold](../spikes/compare-lean/finding.md), `caller` was
redirected in the generated C and `callerPlain` still ran the old body.
Check the anchor of both machines as well. If you wrote both sides
yourself as the specification, no real source has been checked yet.

### 8. Record the edge

Write the edge into [the atlas](../../research/atlas/README.md). An
entry holds the mapping, the three obligations, a mutant that failed and
what was left out of each machine. For a projection it also holds the
proof that every shadow state is reached, a merged pair, and what tells
the pair apart. That must be something the shadow does not keep. If a
read the shadow keeps separates the pair, as `due` does for phases 1
and 2, you have refuted the projection, and the atlas keeps that too.

Run `bun research/atlas/check.ts`. It names what is missing and gives
the entry a status. The worked example is `phase-to-bits`, with
`phase-to-bits-swapped` as its mutant and `phase-due-view` as the
refuted view. `rank-to-raw` is a projection.

## Find the structure a machine fits

**Use this when** two programs do different jobs in a similar way, or
when a caller chunks, reorders or retries work and you want to know
whether the machine allows it. No mapping between the two programs is
needed. Each one is compared with the structure.

### 1. Pick the step that combines

Find the step that takes two values of the state and gives one, or
that folds one new item into the state. For a fold over a history, also
write the function that summarizes a whole history.

### 2. Probe each freedom

Test regroupable, reorderable, repeat-safe and has-an-empty on generated
inputs. Include the empty input, repeated items and the largest value
the code handles. The [law exploration](../spikes/explore-laws/finding.md)
did this for `max`, `min` and "keep the left one" on ranks 0 to 3. It
reported `max` as all four and did not call "keep the left one"
reorderable. A probe gives a conjecture, and the next two steps test it.

### 3. Look for the input that takes a freedom away

| Freedom | A case that removes it |
| --- | --- |
| Has an empty | The empty must differ from every real value. Folding `max` from 0 gives the empty history and the history `[0]` the same result, `collapse_confuses` in the [Lean rank fold](../spikes/compare-lean/finding.md) |
| Reorderable | A delivery of four and a shipment of four cancel in the total. Starting from three, the shipment first runs short. See [the warehouse keeper](../discussions/living-library.md#the-warehouse-keeper) |
| Regroupable | Averaging two at a time. Averaging 1 with 3 and then with 8 gives 5. Averaging 1 with the average of 3 and 8 gives 3.25. None of our experiments covers this case yet. |
| Repeat-safe | Any step that counts or appends |
| The fit of a summary | Two withdrawals of one against one withdrawal of two. Under the "decline" rule in the [transfer study](../../research/reflect/transfer.md) the combined summary no longer gives the stepwise result. |

### 4. Check what the caller relies on

List the freedoms the caller uses. A caller that retries needs
repeat-safe. A caller that reads from several queues needs reorderable.
A caller that splits a batch needs regroupable. A freedom the caller
uses and the machine lacks is a defect to report. A freedom the machine
has and no caller uses buys nothing yet. Check
[which calls actually occur](../../research/reflect/caller.md) before
trusting a premise about the inputs.

### 5. Prove once on the structure, then prove the fit

A result proved from the laws alone belongs to every instance. In the
Lean rank fold, `stream_batch` follows from `join_assoc` and
`join_none_right` through `foldl_join`. A second machine that is
regroupable with an empty gets the same result once its two laws are
proved. For a summary of histories the fit is one statement, that
summarizing two joined histories equals combining their summaries. In
the Reflect kernel that is `summarize_append`.

### 6. Record the fit

Write a `fits` edge into [the atlas](../../research/atlas/README.md),
with a proof for each law. `rank-fits-regroupable` is the example. Keep
the case that removed each missing freedom and the caller's needs from
step 4 in the entry's note.

### What is checked

The two practices above are done by hand today. No tool searches for a
mapping or probes a law on your code. The atlas records what you found
and rechecks it. `bun research/atlas/replay.ts` reruns every cited
lemma and mutant with pinned Lean and AnTT, and
`bun research/atlas/check.ts` reports whether anything has moved since.
The counting argument in step 5 of the mapping practice and the table
of what crosses each edge are stated here without a machine check.
