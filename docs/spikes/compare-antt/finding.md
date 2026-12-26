---
spike_id: compare-antt
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26T02:10:00-08:00
time_spent_min: 22
verdict: go
version-pinned: anthropics/rattle@3237c1496bb7566637d2bacf51c67d8c984d4e56
---

# Spike: batch maximum matches streaming rank, and univalence transports the optional encoding

## Claim Tested

For a history of natural-number ranks, replaying observations from empty with a left fold equals an independently defined right fold (the batch maximum). Empty stays distinct from rank 0. An optional rank is equivalent to the sentinel encoding (0 empty, successor present), and transport along univalence computes. Collapsing empty to 0 with `max` from 0 does not separate `[]` from `[0]`.

## Minimal Test

Pinned AnTT to the only published commit on `anthropics/rattle` (`3237c149`, message "Initial release", 2026-12-17). GitHub has no release tags. Sparse checkout of `antt/` at `/tmp/rattle-antt` (sandbox, not a MetaCoding artifact). Checker built with the upstream command into `/tmp/antt-target` (sandbox):

```
CARGO_TARGET_DIR=/tmp/antt-target cargo build --release -p antt --manifest-path /tmp/rattle-antt/antt/Cargo.toml
```

That finished `release` in 12m 23s (Rust nightly-2026-08-15, rustc 1.99.0-nightly d453bdd8f). The proof is `src/Lib.antt`. `batch` is the right fold of `observe` from `none`. `stream` is `foldl observe none`. `stream-batch` is induction on the list. `transport-none`, `transport-rank2`, and `transport-back` are `refl` after `unfolding transport`. `collapse-confuses` is `refl` for `foldl max zero` on `[]` and `[0]`. `batch-separates` is `none-ne-some zero`.

## Evidence

Checker (workdir `/Users/dukejones/work/WorldTree/MetaCoding/docs/spikes/compare-antt`):

```
/tmp/antt-target/release/antt check --no-cache src
src/Lib.antt: 24 declaration(s) admitted, 0 rejected, 0 with holes
EXIT:0
```

`antt type` on the admitted names:

- `stream-batch : (xs : List ℕ) → stream xs ≡ batch xs`
- `transport-rank2 : transport (ua (iso_to_equiv sent-iso)) (some (suc (suc zero))) ≡ suc (suc (suc zero))`
- `transport-back : transport (sym (ua (iso_to_equiv sent-iso))) (suc zero) ≡ some zero`
- `batch-separates : ¬ batch [] ≡ batch (zero ∷ [])`
- `collapse-confuses : collapse [] ≡ collapse (zero ∷ [])`

Raw log: `evidence.log`. Source copy: `evidence.code`.

## Verdict: go

The fast kernel accepted the streaming/batch law for an arbitrary list, three computational transports across `ua` of the optional/sentinel isomorphism, and a negative pair: the 0-collapsed fold identifies empty with a zero event, while `batch` refutes that identification.

## Limits

- No GitHub release object. The pin is the initial-release commit, not a tag.
- `antt check` uses the fast kernel. `antt-core` (slow kernel) was not built or run.
- On macOS the checker reports it cannot open `/proc/self/exe`, so it runs with no declaration cache. This run also passed `--no-cache`.
- Upstream says the build is tested on x86-64 Linux. This run is aarch64 macOS and did produce a checker that accepted the file.
- The model forgets payload, collisions, and effects. It is not a claim about the MetaCoding kernel.
- `vendor-lib` is a local symlink to the sandbox checkout and is not part of the commit. `repro-command.sh` recreates it.
