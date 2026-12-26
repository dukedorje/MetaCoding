# Interpretations — proposed architecture

This page is a proposal. The shipped system remains the local graph, FTS, and
MCP surface in [the docs index](../README.md). Spikes under `docs/spikes/` are
runnable evidence beside that surface.

An interpretation is a record that ties one observation of one source revision
to a model, a permitted rewrite inside that model, and a counterexample or an
unknown. Coding toward an invariant then looks like inductive proof search.
Enumerate small expressions. Throw out those that disagree on known histories.
Spend a proof on the survivor. Keep the impostor that fitted the training set
and failed the next input. The search in this repo did the first and last steps
and reused a hand-written proof for one expression.

## Three layers

**Specification.** A statement about an observation. For the study, replay from
empty returns the greatest rank, and appending one rank updates that summary.
Empty stays distinct from rank `0`.

**Algorithm.** The state transition that is supposed to realize the statement,
together with what it costs in structure. Optional `join` started from `none`.
Sentinel coding stores empty as `0` and rank `n` as `n + 1`, then folds
`Nat.max`. The Lean C for `caller` uses that second transition. No cycle count
was measured, so cost stays qualitative. The optional fold allocates a box per
step. The sentinel fold stays on `Nat`.

**Implementation.** The program that runs. `pickLatest` walks hybrid logical
clocks and payloads. `Iterator::max_by_key` walks pairs. A Python bucket key
walks coordinates. Each can simulate the specification on a projection and
still carry hidden state the specification deleted.

A permitted rewrite moves inside one layer, or across layers only along a
bridge the record names. `@[csimp]` on `reference_csimp_proof` is a rewrite
inside the Lean model, visible because `l_caller` calls `l_sentBody` and
`l_callerPlain` stays on the optional fold. `src/kernel/lww.ts` is a different program.

## Hidden state and thin maps

Rank-only reading erases ties. Two kernel events with stamp `5:0:A` and
payloads `1` then `2` keep `1` under last-writer-wins, because replacement is
strict. A comparator written with `>=` keeps `2`. The kernel comment treats
equal stamps as outside the convention, since `replicaId` is supposed to finish
a total order. The duplicate is still a state the implementation has.

Rust `max_by_key` on 64 length-4 histories keeps the last maximum. Rank agrees
under reversal on all 64. Identity agrees on 26 and splits on 38. The rank
homomorphism is real on those lists. The surviving pair stays hidden.

The sentinel encoding is the case that does round-trip. `toSent` and `fromSent`
match optional ranks with a `Nat`, and Lean proves the folds. Collapsing with
`foldl Nat.max 0` identifies `[]` and `[0]`. That second map is the one that
loses a distinction the specification asked to keep.

[Angiuli, Cavallo, Mörtberg, and Zeuner](https://arxiv.org/abs/2009.05547)
separate an external representation-independence theorem from an internal
equality. Univalence applies after a correspondence has become an equivalence,
sometimes by quotienting. AnTT's `ua sent-equiv` is that isomorphic situation
for empty-versus-zero. The rank projection is the non-isomorphic situation.
Forgetting the payload would require a quotient or an explicit observation
change. We did not do that, and the Rust split is why.

Cross-language models need a fresh bridge even when the source text was copied
by a script. Profile buckets on the grid `0..8` co-member 735 pairs in the
extracted Python and 660 in TypeScript. The witness pair `(0,1)` with `(1,7)`
is Python-only. `(1,7)` prints `0.000000|1.000000` in Python and `0.25|1` in
TypeScript because half-even and `Math.round` disagree at `.5`. Sharing a
formula in a comment would not have been a proof of those keys.

## Retrieval, measured once

Graph retrieval does not interpret. On commit `bb2d5c0` the orchestrator indexed
`src/kernel` in a temporary data directory and ran the query below. 22 of 22
files matched. Seven non-file, non-test callers came back. Source grep found
the same seven. Four selectors were shortlisted by hand. There is no measured
retrieval advantage on this example, and no unsupervised discovery claim.

```bash
d=$(mktemp -d)
git archive bb2d5c0 src/kernel | tar -xf - -C "$d"
bun src/cli/bin.ts index "$d/src/kernel" --scip --repo kernel --data-dir "$d/index"
bun src/cli/bin.ts query 'MATCH (s:Symbol)-[:CALLS]->(t:Symbol) WHERE t.short_name = "compareHlc" AND s.kind <> "file" AND NOT s.file CONTAINS ".test." RETURN DISTINCT s.file AS file, s.line AS line, s.short_name AS caller ORDER BY file, line' --data-dir "$d/index"
```

Callers were `fold.compare`, `fww.pickEarliest`, `fww.set`, `gset.entries`,
`hlcEqual`, `lww.pickLatest`, `lww.set`.

The index is a cache of that revision. A later edit to `lww.ts` invalidates a
record whose `source.revision` is still `bb2d5c0`, even if the Cypher text is
unchanged. Re-running the query on a new commit produces a new candidate list.
It does not refresh the Lean proof.

## Worked record

This record is the rank reading of `pickLatest` after the search spike. Fields
the study did not establish are `unknown`.

```yaml
id: pickLatest-rank-history
source:
  path: src/kernel/lww.ts
  symbol: pickLatest
  projection: physical time as Nat, logical fixed at 0, replica fixed, payload ignored
  retrieval_revision: bb2d5c0
  retrieval: manual shortlist from the seven compareHlc callers above
  stale_when: source blob or the called compareHlc body changes, or the projection changes
observation:
  domain: lists of ranks in Nat, training lists over {0,1,2} of length at most 3 (40 lists)
  observable: decoded fold result, null when the list is empty
  hidden_and_out: payload, logical clock, replica, effects, equal-stamp conflicts
abstraction: Option Nat with none for empty, or sentinel Nat with 0 for empty
algorithm:
  spec_replay: append one rank, summary is the greatest rank, empty distinct from 0
  transition_checked: List.foldl (Nat.max acc (rank + 1)) 0, then fromSent
  transition_unproved: the matching foldr, agreed on the finite sets because Nat.max commutes
  cost: unmeasured, C shape only
implementation_bridge: unknown as a proof of the TypeScript function
permitted_rewrite:
  where: Lean model only
  what: @[csimp] reference = sentBody, caller C uses sentBody, callerPlain does not
  precedent: homoiconic 3122521 kernel/Reflect/RunUntil.lean runPriced_eq_within
search:
  grammar: 24 candidates, directions L/R, max/min, encodings raw/plus/sat, decodes id/sent
  fit_training: 4
  survived_holdout: 2
  holdout: 8 lists of length at most 2 over {0,1,2,3} that contain 3
  checked_expression: L max plus sent, via manual decode_stream and stream_batch
  refuted: saturating impostor, Lean decide on [3], and decode_stream does not typecheck as its proof
  supplied_by_hand: the Lean proof, the grammar, the projection, the four-selector shortlist
unknown:
  - proof of the right-hand survivor
  - equivalence of pickLatest to the Lean term
  - any timing claim for the sentinel
  - behavior under ties and effects
```

Commands from the repo root.

```bash
sh docs/spikes/compare-lean/repro-command.sh
sh docs/spikes/search-to-proof/repro-command.sh
sh docs/spikes/compare-antt/repro-command.sh
sh docs/spikes/explore-laws/repro-command.sh
bash docs/spikes/discover-operations/repro-command.sh
```

`explore-laws` stays on the Python control unless
`EXPLORE_LAWS_WRITE_LOG=1` or you opt into
`sh docs/spikes/explore-laws/replay-quickspec.sh`. AnTT's first run fetches the
pinned checker into the cache directory named in its finding. Lean uses an
already installed `+leanprover/lean4:v4.35.0`. Generated C and emitted
certificates stay under temporary directories.

## What each engine is allowed to say

| Engine | Measured here | Untested here | Use in a record |
|---|---|---|---|
| Ladybug query on SCIP | 7 callers at `bb2d5c0`, same set as grep | any other query shape | candidate files only |
| Python enumerator | 1204 terms, 18 behaviours, 1186 equations on 64 environments of `{0,1,2,3}` | ranks outside that set | finite conjecture, with the named failures it was built to reject |
| QuickSpec 2.2.2 | 11 laws, `left` not called commutative | HipSpec, infinite `Nat` | same, random tests can differ across runs |
| Lean 4.35.0 | universal left-fold theorem, `@[csimp]` caller split, `[3]` refutation | kernel C, timing | certificate of the emitted model expression |
| AnTT fast checker | 37 declarations, unit transport, false hom rejected | `antt-core`, zlib example, proof of our sources | transport along a proved homomorphism, labeled if the lemma was reused |
| Rattle as a C extractor | nothing in this study | `rattle/examples/zlib` and every other backend | a possible later bridge, not evidence yet |

Hypotheses that remain open. A right fold can be proved by `Nat.max_comm`
without becoming the computational subject of `decode_stream`. A payload
observation can be added as a second record rather than by overloading this
one. A held-out project can survive the falsifier in the
[decision brief](../briefs/interpretations.md).

Interfaces proposed and not shipped. A record file beside a spike or a change.
A stale bit when `source.revision` is not `HEAD`. A refusal to attach a Lean
certificate to a different expression than the one named in `checked_expression`.
None of these are MCP tools.

## Next experiment

Choose a public project this kernel did not train on. Pin the commit. Write
the record's `observation` before looking at folds. If the operation is not a
rank history, keep the record and skip the 24-candidate grammar. If it is, run
that grammar against the project's own function on a projection you declare.
Check one survivor with Lean on the emitted term. Keep one impostor that fitted
training and fails a listed input. Publish the unknown field if the source
function is not the theorem. That is the whole pass.
