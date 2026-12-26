---
spike_id: compare-antt
hypothesis_id: transport-operation
source_synthesis: null
run_at: 2026-12-26
verdict: go
version-pinned: anthropics/rattle@3237c1496bb7566637d2bacf51c67d8c984d4e56
extends: 7407020
---

# Spike: univalence carries an operation law, not only closed values

## Claim Tested

`to-sent` (empty as 0, `some n` as `suc n`) sends optional `join` to `max`. `ua-glue_op₂` builds a dependent path between those two operations. Substitution along the path of (carrier, operation, unit) carries the optional laws to ℕ. A false homomorphism is refused, both as a negation in the admitted file and as a checker rejection of a mutated module.

## What was proved

`to-sent-join` is three `refl` clauses: `to-sent (join o p) ≡ max (to-sent o) (to-sent p)` for arbitrary `o` and `p`.

`op-path` is `ua-glue_op₂ sent-equiv to-sent-join`. Its type is

`PathP (λ i. ua sent-equiv i → ua sent-equiv i → ua sent-equiv i) join max`.

`unit-path` is `ua-glue_path` from `none` to `zero`. `alg-path` is the line

`λ i. (ua sent-equiv i, (op-path i, unit-path i))`

from `(Option ℕ, (join, none))` to `(ℕ, (max, zero))`.

`carried-laws` is `subst` of `join-laws` along that line, landing in `OpLaws ℕ max zero`. `subst` is `coe`. `max-unit-carried` is the unit field: `(n : ℕ) → max n zero ≡ n`. `max-assoc-carried` is the same associativity written as `coe` along `op-path` alone, type `(a b c : ℕ) → max (max a b) c ≡ max a (max b c)`. Neither proof term names `max-zero` or `max_assoc`.

`not-constant-hom` refutes `(o p : Option ℕ) → to-sent (join o p) ≡ zero` at `some zero` and `none`.

## Circularity

`join_assoc` on `some`/`some`/`some` is `ap some (max_assoc a b c)`. `max_assoc` was proved in this file in order to obtain `join_assoc`. Transporting `join_assoc` therefore reuses that proof. It does not establish a new theorem about `max`. The right unit is the non-circular carry: `join-none_right` is `refl` from the clauses of `join`, and the library lemma `max-zero` is not used. The bundled record carries both, and the finding states which component is independent.

## Mutation

`mutant/src/Lib.antt` claims `false-hom o p = refl` for `to-sent (join o p) ≡ zero`. The checker refused it (exit 1):

```
TypeMismatch: in `false-hom`: expected type `to-sent (join o p) ≡ 0`,
but this has type `to-sent (join o p) ≡ to-sent (join o p)`
mutant/src/Lib.antt: 2 declaration(s) admitted, 1 rejected
```

## Reproduction

Run `sh docs/spikes/compare-antt/repro-command.sh` from the repository root. On first use it fetches the [pinned upstream source](https://github.com/anthropics/rattle/tree/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt) and builds the fast checker using Git, Cargo, rustup and a C compiler. The upstream toolchain file selects nightly-2026-08-15. The checkout and build live under `$XDG_CACHE_HOME/metacoding/antt/<pin>` (default `~/.cache`). Use only trusted caches. To reuse a build, explicitly set `ANTT_SRC` to the Rattle checkout and `ANTT_TARGET` to its Cargo target directory. The replay checks the source revision and trusts the existing binary. Each run gets a fresh scratch directory with a link to the standard library and passes `--no-cache`.

The first run built the checker on arm64 macOS. The operation transfer replay reused it. The negative test must fail specifically at `false-hom`.

```
src/Lib.antt: 37 declaration(s) admitted, 0 rejected, 0 with holes
EXIT:0
mutant-exit: 1
```

Raw summary: `evidence.log`. The source of the proof is `src/Lib.antt` (the earlier duplicate `evidence.code` is removed).

## Verdict: go

One homomorphism, fed to `ua-glue_op₂`, is enough to move the bundled optional laws onto `max`. The unit law arrives without calling the ℕ lemma. Associativity arrives only by transporting a proof that already used `max_assoc`. A constant false correspondence is rejected by the checker.

## Limits

- No GitHub release object. The pin is the initial-release commit, not a tag.
- `antt check` uses the fast kernel. `antt-core` was not built or run.
- The binary was not rebuilt in this run, so the verdict trusts the sandbox checker left by the 7407020 build against this same pin. A later replacement of that file would not be detected beyond the source pin check.
- On macOS the checker reports it cannot open `/proc/self/exe`, so it runs with no declaration cache. This run also passed `--no-cache`.
- Upstream says the build is tested on x86-64 Linux. This run is aarch64 macOS.
- The model forgets payload, collisions, and effects. It is not a claim about the MetaCoding kernel.
- Carried associativity is not an independent ℕ proof.
