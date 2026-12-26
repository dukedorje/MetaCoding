# Interpretations — proposed architecture

**Can I replace this operation without losing something my caller needs?**
The [decision brief](../briefs/interpretations.md) makes that the first
product question. The implementation today consists of [offline experiments](#replay).
The graph, kernel and MCP interfaces are unchanged.

The [Elenchus research program](../research/README.md) asks who can
challenge each claim, including a claim that we have chosen the right
observation. The [domain study](../research/domain-discovery.md) explores
how a conversation might change the assumptions of a proof.

## Start with a separating example

Two last-writer-wins registers both return `7`. The first write had hybrid
logical clock `10:0:A` in one register and `10:1:A` in the other. Our
[probe](../spikes/discover-operations/probe.ts) tried the same next writes
against both. Writing `9` at `10:0:B` changed the first to `9` and left the
second at `7`. The replica breaks the first tie. The logical clock decides
the second comparison.

A snapshot reader can ignore the clock. A replacement that must also handle
the next write needs more state. This is how a counterexample helps discover
an abstraction. It tells us which information an implementation must preserve.

## From a call site to a reusable rule

An **interpretation** specifies the operations a caller can perform, valid
inputs, and what the caller can observe. It relates concrete states to an
abstract model. Several interpretations may be useful for the same function.
The proposed pipeline preserves the evidence for each separately.

1. **Retrieve candidates.** Pin the source. Start from a caller, shared
   dependency, typed neighborhood or similar role. Retain aliases, unresolved
   edges and an explanation of why each candidate was included.
2. **Define the experiment.** An adapter turns common events into inputs for
   each implementation. It starts from a known state and returns observations
   after each action. Include returned values, errors, visible effects,
   ordering, termination or resource limits when the caller relies on them.
   A timeout in the harness is inconclusive. Keep contradictory or invalid
   inputs separate from valid traces.
3. **Search for laws and counterexamples.** Group expressions by their outputs
   on the same inputs. Generate another history or continuation that separates
   plausible candidates. Shrink it while preserving the disagreement and the
   input assumptions. Record any remaining ambiguity. Only the small searches
   below exist today. General adapter synthesis and shrinking are open work.
4. **Check a proposed implementation.** Emit the actual candidate as the
   theorem subject. A checked theorem applies to that expression, domain and
   observation. Failure to find a proof leaves the claim open. A concrete
   counterexample refutes it. Reuse a proven rewrite only where those exact
   obligations hold.
5. **Decide at the caller.** A change to production source needs evidence
   connecting that source and the replacement to the model. Keep empirical
   agreement, checked refinement and measured cost separate. Record why a
   candidate was rejected, including cases where an ordinary test suffices.

The **specification** says what must be preserved. The **algorithm** adds a
state transition, invariants and a cost model. The **implementation** fixes
a representation, language, runtime and target. Two sorting algorithms can
produce identical ordered output while using different strategies. A common
result alone cannot recover their strategy.

For a deterministic operation, let `α` map a concrete state to its abstract
state. A sufficient proof checks the initial states, then proves for every
reachable state and allowed input that

```text
α(stepConcrete(s, x)) = stepModel(α(s), encode(x))
observeConcrete(s)    = observeModel(α(s))
```

Include relevant effects in the observation. Induction then extends the
argument to every finite history. A representation with redundant state may
need a relation instead of a bijection. Two stacks can represent a single
queue in several ways. Quotienting is appropriate only after showing that
the operations respect the distinctions being erased. See
[Internalizing Representation Independence with Univalence](https://arxiv.org/abs/2009.05547).

## What the experiment actually found

[The search](../spikes/search-to-proof/search.ts) tries 24 folds. It varies
direction, minimum versus maximum, three rank encodings, and two decoders.
The oracle runs [`pickLatest`](../../src/kernel/lww.ts) and reads just the
physical rank. The grammar, projection and proof template were supplied by
hand. This is a test of the path from search to proof.

| Evidence | Result | Limit |
|---|---|---|
| All 40 histories of length 0–3 over ranks 0–2 | Four expressions agree | Two of them silently cap the encoded value at 3 |
| Eight additional histories containing 3 | Two expressions survive | Both fold directions still agree |
| Generated Lean statement for the left fold | Proof accepted for every list of natural ranks | The generated right fold remains unchecked |
| Concrete Lean evaluation on `[3]` | Capped candidate returns rank 2 instead of 3 | A deliberately planted control |

The [emitter](../spikes/search-to-proof/emit.ts) selects the left fold that
fits an existing theorem and substitutes the generated expression directly into
its statement. An unrelated compiler error cannot count as the expected
rejection. Lean also checks the failing input independently. Nothing proves
that the TypeScript evaluator and the Lean emitter give every grammar term
the same meaning.

**Theory exploration.** [QuickSpec](../spikes/explore-laws/finding.md)
reported eleven laws. Both minimum and maximum are associative, commutative
and idempotent. Giving the signature a distinguished `0` exposes a difference
on nonnegative ranks. Maximum treats it as the identity while minimum absorbs
every input into it. The separate Python enumeration tested 1,204 expressions
on all 64 assignments of three variables over four ranks. Neither search
establishes a universal theorem. The Haskell trial and the candidate search
are separate experiments. No automatic QuickSpec-to-Lean translation exists.

**Two uses of a proof.** Both [Lean](../spikes/compare-lean/src/Compare.lean)
and [AnTT](../spikes/compare-antt/src/Lib.antt) checked that replay from empty
equals the batch maximum. The encoding sends empty to zero and rank `n` to
`n + 1`. An unshifted maximum initialized to zero confuses `[]` with `[0]`.

- Lean proves each encoded step matches its optional counterpart and extends
  that result to the decoded fold. With `@[csimp]`, one C caller uses the
  encoded implementation while the control retains the optional fold.
  Compilation was inspected. Speed and allocation remain unmeasured.
- AnTT uses a type equivalence **plus proofs that the operation and unit
  correspond**. The resulting path carries a bundle of laws by substitution.
  The right-unit proof transfers from the optional representation. Its
  associativity proof already depended on natural-number associativity, so
  that component makes a round trip. The fast checker accepted 37 declarations
  and rejected a false correspondence. We used AnTT directly. Rattle’s
  [verified backend](https://github.com/anthropics/rattle) was outside the trial.

**Where the observation breaks.** The [live probes](../spikes/discover-operations/finding.md)
pair batch and incremental selectors by outputs. Strict and non-strict
replacement agree on 26 valid histories. They split only on conflicting values
with an identical full clock, outside the uniqueness assumption. Separately,
reversing 64 Rust histories preserves the maximum rank every time and changes
the winning identity 38 times. This exercises the standard library idiom.
A comparison of two actual projects on common histories remains open.

## Discovering requirements

The [conditional theory explorer](../spikes/conditional-theories/finding.md)
starts with the optional fold definitions and rediscovers an accumulator
lemma. It also tests requirements by varying the operation itself. This
separates laws that happen to hold for maximum, such as idempotence, from
the laws needed for an order-independent result.

The choice of observation changes which conditions are necessary. If the
caller reads every acceptance flag, replacing an event at an equal rank
is observable even when the payload stays the same. The experiment
asks a model to suggest comparisons using an anonymous table of transitions.
A fixed grammar limits suggestions to predicates on inputs. Finite
counterexamples filter those predicates. An independent Lean check establishes
when the proposed condition is both necessary and sufficient in the model.

## Retrieval, measured once

On commit `bb2d5c0` we indexed
`src/kernel` in a temporary data directory and ran the query below. 22 of 22
files matched. Seven non-file, non-test callers came back. Source grep found
the same seven. Four selectors were shortlisted by hand. There is no measured
retrieval advantage on this example, and no unsupervised discovery claim.

```bash
d=$(mktemp -d)
git archive bb2d5c0 src/kernel | tar -xf - -C "$d"
bun src/cli/bin.ts index "$d/src/kernel" --scip --repo kernel --data-dir "$d/index"
bun src/cli/bin.ts query 'MATCH (s:Symbol)-[:CALLS]->(t:Symbol) WHERE t.short_name = "compareHlc" AND s.kind <> "file" AND NOT s.file CONTAINS ".test." RETURN DISTINCT s.file AS file, s.line AS line, s.short_name AS caller ORDER BY file, line' --data-dir "$d/index"
rg -n 'compareHlc\(' "$d/src/kernel" -g '!*.test.ts' | grep -v 'function compareHlc('
```

Callers were `fold.compare`, `fww.pickEarliest`, `fww.set`, `gset.entries`,
`hlcEqual`, `lww.pickLatest`, `lww.set`.

## Worked record

This example is a proposed data format. The experiment establishes no
production caller for whom rank alone suffices. That missing fact blocks a
source rewrite.

```yaml
id: pickLatest-rank-history
source:
  revision: bb2d5c07533f8a9e8fc133bbe58d0aa09297fda1
  path: src/kernel/lww.ts
  symbol: pickLatest
  blob: 1c6f2a2ab617e5a2b626e1e5759bb05808b6df5c
  compareHlc_blob: bb0b87d37b39db905df4c705c32208f802d6e0e6
  retrieval_revision: bb2d5c0
  retrieval: four selectors manually shortlisted from seven callers
observation:
  caller: experimental adapter only
  input: nonnegative safe integers with rank + 1 also safe
  projection: physical rank, logical 0, replica r, no payload
  result: winning rank or null for undefined
  ignored: [event identity, effects, full clock conflicts]
search:
  adapter_revision: f8834f8
  grammar: docs/spikes/search-to-proof/search.ts
  training: 40 histories over 0..2
  holdout: 8 histories containing rank 3
  counterexample: "[3] gives 2 after clipping, expected 3"
proof:
  model_revision: f8834f8
  checker: Lean 4.35.0
  model: docs/spikes/compare-lean/src/Compare.lean
  emitter: docs/spikes/search-to-proof/emit.ts
  statement: "∀ xs : List Nat, fromSent (List.foldl (fun acc rank => Nat.max acc (rank + 1)) 0 xs) = batch xs"
  template: selected_universal via decode_stream and stream_batch
  permitted_rewrite: "Lean reference = sentBody via @[csimp]"
  source_refinement: unknown
  cost: unmeasured
```

Pin the record to the source and transitive dependencies it actually uses.
If the caller, comparator, observation, adapter or input generator changes,
rerun the affected probes. If the model, emitted expression, proof or checker
changes, recheck the certificate. A valid theorem about the old expression
remains true when a source edit makes it irrelevant. A new index alone
cannot restore the connection.

## Replay

From the repo root, with Bun and the Lean 4.35.0 toolchain available through
elan, start with the end-to-end search.

```sh
sh docs/spikes/search-to-proof/repro-command.sh
```

Each other experiment runs independently. Follow its linked finding for
requirements and evidence.

| Experiment | Command | Additional requirements |
|---|---|---|
| [Conditional theory exploration](../spikes/conditional-theories/finding.md) | `bash docs/spikes/conditional-theories/repro-command.sh` | Bun, Lean 4.35.0 |
| [Compiled substitution](../spikes/compare-lean/finding.md) | `sh docs/spikes/compare-lean/repro-command.sh` | Lean 4.35.0 |
| [Kernel and bucket probes](../spikes/discover-operations/finding.md) | `bash docs/spikes/discover-operations/repro-command.sh` | Bun, Python 3.12, rustc |
| [Law search](../spikes/explore-laws/finding.md) | `sh docs/spikes/explore-laws/replay-quickspec.sh` | GHC, Cabal, current Hackage index |
| [Finite control](../spikes/explore-laws/enumerate.py) | `sh docs/spikes/explore-laws/repro-command.sh` | Python 3.12 |
| [Cubical transport](../spikes/compare-antt/finding.md) | `sh docs/spikes/compare-antt/repro-command.sh` | Git, Cargo, rustup, C compiler, initial download and build |

## Next experiment

Keep the search grammar fixed. Replace the hardwired oracle with two
revision-pinned adapters for real implementations in different repositories
and languages. Replay identical histories through both. Derive an additional
observation and a valid distinguishing case from an unseen caller. Record
where a new adapter, grammar or theorem is necessary. Compare the decision
and effort against the [simpler baselines](../briefs/interpretations.md#what-would-change-this-decision).
Only benchmark implementations after checking the relevant behavior on the
same workload. An unsupported operation is an explicit result.
