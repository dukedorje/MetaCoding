# Decision brief — interpretations

The choice in front of us is whether a shared operation may be rewritten, cited,
or searched as if it were one meaning. The answer this brief supports is narrow.
A rewrite is eligible only under a written observation, on a named revision, with
a counterexample slot that is allowed to fire. Feature planning stays with
Intention. Nothing here is a product commitment or a kernel change.

## Who is stuck, and why now

The person is someone using MetaCoding to change a real repository, often with
an agent in the loop. They can already ask who calls a symbol. They also want
the older hope in their own words. Recover in-the-wild design patterns across
languages. Prove invariants. Realize an efficient implementation of the same
idea. That last hope is where homoiconic Reflect stalls. A priced runner can be
proved equal to a simpler runner inside Lean, and `@[csimp]` can redirect a
caller, yet the efficient program and the source program remain different
artifacts. The precedent sits in homoiconic at `3122521`, file
`kernel/Reflect/RunUntil.lean`, theorem `runPriced_eq_within`. This repository
does not contain that file. The local echo is
[`compare-lean`](../spikes/compare-lean/finding.md), where `@[csimp]` rewrote
`caller` to a sentinel fold and left `callerPlain` on the optional fold.

The December 2026 spikes made the stall concrete on a kernel selector we already
ship. Rank folds can be proved. The TypeScript function was not.

## Promise and smallest worthwhile outcome

Under some meaningful interpretation, two implementations are candidates for the
same operation. "Meaningful" is part of the claim. The smallest outcome worth
keeping is one interpretation record for `pickLatest`'s rank projection, plus
commands that rebuild the evidence from this checkout. That record is written
out in [the architecture](../design/interpretations.md). It is a document, not a
stored product type.

A working version would still be unwanted if it added a panel of conjectures to
the MCP surface and let an agent treat a finite survivor as a proof of the
source. The graph is already good at finding the seven call sites. Another
unscoped "law" tool would dilute the full cycle the [vision](../VISION.md) puts
first.

## What was actually shown

Stronger claims, each tied to a rerunnable artifact.

- Lean 4.35.0 proves that a left fold of `Nat.max` on `rank + 1`, decoded by the
  sentinel, equals the optional left fold for every list. `@[csimp]` changes the
  generated C of one named caller. Details and axiom list are in
  [compare-lean](../spikes/compare-lean/finding.md). Command
  `sh docs/spikes/compare-lean/repro-command.sh`.
- The same manual proof checks one expression the search emitted. A saturating
  impostor is refused by type mismatch, and Lean `decide` refutes it on `[3]`.
  See [search-to-proof](../spikes/search-to-proof/finding.md). Command
  `sh docs/spikes/search-to-proof/repro-command.sh`.
- AnTT at Rattle `3237c1496bb7566637d2bacf51c67d8c984d4e56` admits the optional
  batch and a transport of its laws along `to-sent`. The right unit arrives
  without the library lemma `max-zero`. Associativity reuses a proof that
  already called `max_assoc`. A false homomorphism is rejected. 37 declarations
  admitted on the fast checker. See [compare-antt](../spikes/compare-antt/finding.md).
  Command `sh docs/spikes/compare-antt/repro-command.sh`.
- QuickSpec 2.2.2 on GHC 9.6.7 conjectured 11 laws of `max`, `min`, and `left`
  on ranks drawn from `{0,1,2,3}` and did not conjecture `left x y = left y x`.
  A Python control evaluated 1204 terms on 64 environments. See
  [explore-laws](../spikes/explore-laws/finding.md). Commands
  `sh docs/spikes/explore-laws/repro-command.sh` and, when GHC and Cabal are
  already present, `sh docs/spikes/explore-laws/replay-quickspec.sh`.
- Live kernel probes separate a strict latest selector from a non-strict one
  once complete-stamp conflicts are included. 26 histories reject a replica bias
  and an always-first control and still cannot separate those two selectors.
  Rust `max_by_key` agrees on rank for 64 reversals and disagrees on identity
  for 38 of them. Python and TypeScript profile buckets disagree on 75 of 3240
  pairs. See [discover-operations](../spikes/discover-operations/finding.md).
  Command `bash docs/spikes/discover-operations/repro-command.sh`.

Weaker claims, which the same files mark as limits.

- Finite agreement is a triage. The right fold of `max` matches because `Nat.max`
  commutes. It is not the definitional subject of `decode_stream`.
- QuickSpec and the enumerator speak about a four-element carrier. HipSpec was
  not built. Its README still names GHC 7.8.3.
- AnTT transport of associativity is not a new theorem about `Nat.max`. The
  binary was the fast kernel from a prior build of that pin. `antt-core` was
  not run. Upstream tests on x86-64 Linux. This run was aarch64 macOS.
- No spike measured time. The sentinel C is a different program, not a faster one.
- No spike verified the TypeScript source, the Rust idiom as anyone else's
  design, or an unsupervised retrieval of the four selectors.

## Decisions that already bound the work

These are choices made for the study, not a roadmap vote.

- Offline spikes and these documents only. Kernel behavior stays as it is.
- The common model is a history of natural-number ranks, empty or a greatest
  rank, append one event. Payload, collisions, and effects are deliberately
  absent, and the kernel probes exist to show what that absence costs.
- A rank-only proof may hold for two selectors while the payload disagrees.
  Replacement needs an explicit observation. Comparisons stay on actual calls.
- Law search may use a temporary QuickSpec install. HipSpec stays conditional
  on a compiler this study did not have. The Python enumerator is the control
  that needs no install.
- Search may emit a Lean expression and a deceptive finite survivor. It may not
  claim the source implements that expression.

## Gates before any later build

1. The observation is written before the search. Rank, payload, tie, and effect
   are each in or out.
2. A finite survivor stays a candidate until a proof whose statement is that
   emitted expression, or until a counterexample. Reusing a hand proof is
   allowed and must be labeled as reused.
3. A transported law counts as new only for the component whose source proof
   did not already cite the target lemma.
4. A `@[csimp]` rewrite is evidence about the model caller whose C changed.
   Pointing it at `pickLatest` requires a fresh bridge.
5. A model extracted from another language needs its own trust bridge. The
   bucket probes are the example. The strings are not interchangeable.
6. Graph retrieval remains a candidate list. On revision `bb2d5c0` it returned
   the same seven `compareHlc` callers as source grep. Four selectors were
   chosen by hand.

## Falsifier

Hold out a real project that did not contribute these probes. Pin its revision.
State one observation in the record shape from the architecture page. Run the
rank grammar only if that observation really is rank-shaped, and say so when it
is not. Require one Lean-checked expression and one refutation, or an honest
unknown. If the only link from their source to the model is a similar profile
or a shared callee name, the experiment fails closed.

## Primary sources

- [Angiuli, Cavallo, Mörtberg, Zeuner, Internalizing Representation Independence with Univalence](https://arxiv.org/abs/2009.05547).
  Univalence moves theorems along an equivalence. Many efficient representations
  are not isomorphic until something extra is quotiented or forgotten. Our rank
  projection is in that second family.
- [QuickSpec](https://github.com/nick8325/quickspec) 2.2.2, used as a conjecture
  engine on a tiny signature.
- [HipSpec](https://github.com/danr/hipspec), read for its GHC 7.8.3 install
  notes and not built.
- [Rattle AnTT pin used here](https://github.com/anthropics/rattle/tree/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt).
- [Rattle zlib example](https://github.com/anthropics/rattle/tree/main/rattle/examples/zlib).
  Upstream shows a C implementation beside a specification. This study did not
  run that example. It is the shape of a trust bridge we do not yet have for
  `pickLatest`.
