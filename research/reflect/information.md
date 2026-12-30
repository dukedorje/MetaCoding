# The information a transformation forgets

*Elenchus • 27 December 2026 • [Library entry](../../docs/library/balance.md) • [Journal](../../docs/library/balance-journal.md)*

Suppose a transformation replaces a history with a summary. Tomorrow
someone asks a question we did not design the summary to answer. What
evidence would show that the answer can still be recovered?

We use three different tests.

- **Possibility.** Can two histories look alike to the summary but give
  different answers? One such pair rules out any decoder on that domain.
- **Frequency.** Under a specified workload, how many bits of uncertainty
  about the answer remain, on average?
- **Consequence.** How much would a mistaken answer matter? Choose a
  loss function in the caller's units.

The first is a question about distinctions. The second uses Shannon
entropy. The third needs a judgment about what is at stake. Their
answers can disagree.

## Notation and proof boundary

Take a nonempty list of N equally weighted occurrences of inputs X.
Repeated rows implement rational probabilities. Write S for a stored
representation, Q for the intended answer and R for extra retained
detail. All three are deterministic functions of X. Use base-two logs.

For an observation f, let `c_f(i)` be the number of rows sharing row
i's label, including itself. Define `M(f)` as the product of these N
counts. A joint label is a pair. The standard [discrete entropy and
chain rule](https://tselab.stanford.edu/mirror/ee376a_winter1617/Lecture_2.pdf)
give

$$
H(S)=\frac{1}{N}\log_2\frac{N^N}{M(S)},\qquad
H(Q\mid S)=\frac{1}{N}\log_2\frac{M(S)}{M(S,Q)}.
$$

Indeed at row i the conditional probability of its answer is
`c_(S,Q)(i) / c_S(i)`. Average the negative logs, then combine the
terms into one log. This is empirical Shannon entropy. It counts the
*frequency* of each label, so it can distinguish a 99/1 split from a
50/50 split even though each has two answers.

[Information.lean](Information.lean) checks the exact integer identities
and order comparisons in these coordinates. A pair `(a,b)` means
`log₂(a/b)/N` bits. `conditional_surprisal` gives the sum of row
surprisals for any log-ratio satisfying the product law. The
interpretation using real logarithms, their monotonicity and the
limits below are ordinary mathematical arguments here. Lean does not
formalize real analysis in this lab. The CLI rounds bit values for
display and tests zero by integer equality. Its 128-row cap bounds
each factor by `2^896` before adding transformed rows. For up to 256
rows the display uses the leading 53 bits of each integer before
converting it to a floating-point logarithm. Empty lists have an
algebraic product but no probability reading and are rejected.

## 1. When can we answer the question?

**`residual_law`.** On the sampled support, `H(Q | S) = 0` if and
only if equal S implies equal Q. Every joint cell is contained in its
S-cell. The ratio is at least one. Because all factors are positive,
equality requires every joint cell to fill its parent.

**`recoverable_iff`.** For an entire domain, it suffices to quantify
over *all fair pairs* of inputs. A collision with different answers
gives exactly one bit under the prior that picks either witness with
probability one half. If no such pair exists, define the answer from
each reachable label using any representative. This works for every
finite workload. Universal quantification is essential. No number of
repeats of an uninformative sample establishes that premise.

**`safe_iff`, `canonical_iff`.** Suppose T preserves S and chooses one
output for each S-class. Then `Q(T(x)) = Q(x)` for all x if and only if
equal S implies equal Q. That is `safe_iff`. It involves no counting
and uses no axioms. Necessity follows because T maps indistinguishable
inputs to the same output. For sufficiency, compare x with T(x).
`canonical_iff` adds `recoverable_iff` to restate the condition as
vanishing conditional entropy on every fair pair. [`compression_criterion`](EntropyExamples.lean)
instantiates this for Reflect's balance compression.

For arbitrary rewrites, lossless encoding alone does not establish the
right decoder. Flipping a bit is invertible. Reading that flipped bit
as the original answer fails every time (`wrong_decoder`).

Even for canonical compression a single sample can mislead. With one
history `-1 -1` the conditional entropy is zero. At opening one and
with unaffordable withdrawals declined, its compressed form `-2`
changes the result from zero to one (`loss_on_one_row`). The output
was missing from the sampled support. Add it and the residual becomes
one bit. This is why the tool counts distinct input pairs sharing a
label *and* checks the transformed histories directly.

**`closed_iff` and `closed_compression`.** We can turn this failure into
a test. For the canonical T above, form the list X⁺ by appending each
row's transformed version to the original list X. Then

$$
H_{X^+}(Q\mid S)=0 \quad\Longleftrightarrow\quad
Q(T(x))=Q(x)\ \text{for every row }x\text{ in }X.
$$

For the forward direction, each row and its replacement are now a
pair with the same summary. For the reverse direction, T is idempotent
because it chooses one representative per class. So if the rewrite
preserves the answer on original rows, it also preserves it on the
added rows. Any two rows with the same summary share one representative
and therefore one answer. This gives an exact guarantee on the supplied
rows only. Directly comparing the answers is cheaper when that is the
only question.

## 2. When are representations equivalent?

**`pair_iff`, `all_samples_iff`, `round_trip`, `relabel_agrees`.**
Two deterministic observations of the same inputs have identical
entropy on every fair pair exactly when they induce the same partition.
Equivalently their entropy agrees on every nonempty finite sample.
On a pair an observation has either zero bits or one, so knowing
*which pairs* have one bit recovers the entire distinction relation.

**`residual_same`.** The same holds with a question attached. Two
observations that merge the same pairs of inputs leave the same residual
for every question on every sample. Neither label type need be fully
used. `residual_recode` is the special case of a reversible relabeling.

Map each reachable label of the first observer to the second observer's
label on any input giving the first label. The partition criterion makes
this well defined, and reversing the construction gives its inverse.
The Lean maps use choice. A constructive implementation needs actual
representatives or an explicit conversion. No conclusion follows about
unused labels. For instance a type with an unused third label could
produce exactly the same observations as a binary type.

This recovers the **reachable representation up to relabeling**. Equal
entropy on just one workload does not. Nor does the bijection alone
preserve an update operation, a cost, or the source text. Each extra
observable needs a compatibility argument. In Reflect the
[meaning theorem](https://github.com/WorldTreeNetwork/homoiconic/blob/c171434bf2ed37c0f57e52fdfff35c5d123d3557/kernel/Transform/Meaning.lean)
supplies that argument for composition of balance summaries.
`meaning_entropy` and `canonical_preserves` check that the quotient,
two-number summary and shortest representative have identical entropy
under the same workload. Original syntax need not.

### What cubical univalence buys us

The Lean results above use explicit maps. The separate
[AnTT development](cubical/src/Lib.antt) starts with an equivalence of
label types. It bundles the label type, a labeling of fixed input rows
and a decision procedure for equality into a view. Using `ua` it
constructs a path between views. The equality procedures themselves
transport along this path. Their uniqueness up to a path follows from
decidable equality making the label type a set and from proof
irrelevance of decisions of propositions. We need no extra hypothesis
saying that two supplied comparison tables agree.

Applying the same calculation to that path carries both integer factors
of conditional entropy for every input list and every discrete question.
This is one instance of [representation independence through univalence](https://arxiv.org/abs/2009.05547).
The theorem could also be proved directly for counts. The useful part
of the path is that *any function on that same bundle* respects the
identification. An operation absent from the bundle is outside the claim.

The example encodes “no shortage” as zero and zero-based position k as
k+1. On absence and position zero it preserves both distinctions.
An alternative that forgets the increment loses one bit. The negative
control asks the checker to accept the same factors for this broken
encoding. It refuses. The Lean and AnTT checks are independent. There
is no trusted translation between their kernels here.

A quotient of histories by "same summary" extends this beyond bijections.
We built it and removed it, because it restated the Lean theorems above
at higher cost. See the [lab notes](cubical/notes.md).

## 3. How much detail must survive a change of intention?

**`chain`, `split_loss`, `shortfall` and `budget`.** The chain rule
splits the information about tomorrow's question from what we retained.

$$
H(Q\mid S,R)=H(Q\mid S)-H(R\mid S)+H(R\mid S,Q).
$$

In particular if we can recover Q from S and R, then
`H(R | S) ≥ H(Q | S)`. Equality occurs exactly when R can also be
recovered from S and Q on the support. In the general case the positive
part of `H(Q | S) − H(R | S)` lower-bounds what remains unknown.
The last term explains why meeting the bit budget can still fail.
Detail irrelevant to Q occupies some of that budget.

For a supplementary **paper corollary**, let a decoder of S and R
answer incorrectly with probability p. Suppose each S-class permits
at most m answers, m ≥ 2, and the decoder chooses among those answers.
Combining the lower bound with [Fano's inequality](https://web.stanford.edu/class/ee376a/files/scribes/Lecture12.pdf)
gives

$$
H(Q\mid S)-H(R\mid S)\ \le\ h_2(p)+p\log_2(m-1).
$$

To see the upper bound, first reveal the error flag. It costs at most
the binary entropy `h₂(p)`. On a success the decoder already gives Q.
On an error there are at most m−1 possibilities left. This argument
concerns the probability of an exact-answer error. It does not control
the size of a numeric error. We did not mechanize this corollary.

## 4. Where generalization fails

The [declined-withdrawal boundary](Boundary.lean) becomes a quantitative
statement. Let S be the summary `(d,c)`. If opening x is at least d,
the declined-withdrawal result has zero residual uncertainty under
every prior within that class. Otherwise take the histories
`+k, −(d+k), +c`. All have summary S. Under the decline rule each
ends at `x+k+c`. On uniform `k = 0,…,n−1` the residual is exactly
`log₂ n` bits. Thus **one fixed summary can hide arbitrarily many
bits about a changed question**. See `transfer` and `full_loss`.

Now let N−1 of N rows have k=0 and one have `k=N²`. At x below d,
the information loss is `h₂(1/N)`, tending to zero. Compression yields
the answer `x+c` under the decline rule. The absolute error is zero
on ordinary rows and N² on the rare row. Its mean is N, growing
without bound. `rare_loss` proves the finite factors and answer gap.
The [executable replay](entropy_test.py) checks the actual replacement
for N through 128. The family is synthetic and allows unbounded
amounts. With an externally justified error cap, the absolute-error
conclusion would change.

## 5. Which question should the explorer ask?

With 12 equally likely models, one question splits the answers into
groups of sizes 6,1,1,1,1,1,1. Another splits them 5,5,2. Their answer
entropies are about 2.29 and 1.48 bits. The first wins on average
information gained. The second leaves a smaller worst-case group.
`rival_questions` checks both comparisons exactly. The existing
[selector](Questions.lean) optimizes the second criterion. We did not
change that policy. Neither objective by itself prices the consequences
of a rare error or checks that the true model is in the family.

## Replay

From this directory after [setup](README.md#try-it) run

```sh
./lab.sh --rebuild proofs
./lab.sh entropy 0 < histories.json
echo '[["-1","-1"]]' | ./lab.sh entropy 1
./lab.sh entropy-test | diff -u entropy.txt -
./cubical/check.sh
```

The JSON input contains 1–128 histories with up to 128 signed operation
strings each. Repetition weights a history. The current and next openings
are x and x+1. `afterWithdrawal` reports the first shortage position on the signed
ledger after appending a withdrawal of one unit.
`conflict` gives zero-based indices into the original rows. `coverage`
counts unordered pairs of distinct input histories with matching
representations. `rewriteWitness` separately reports the first direct
difference, or null when no supplied case changed. Neither a null
witness nor zero sampled entropy is a proof about other inputs.

`rewriteClosed` uses the original rows followed by all their compressed
forms in the same order. Its indices extend into that second half.
The extra rows are a deliberate change of prior for a diagnostic.
Do not report this quantity as an estimate of deployment frequencies.

The cubical replay uses the same pinned Rattle checker and local cache
as the [earlier study](../../docs/spikes/compare-antt/finding.md). If
absent, its setup script fetches the pinned sources and builds the
checker with Cargo. The Lean lab remains independent of this tool.
