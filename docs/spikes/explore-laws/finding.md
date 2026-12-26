---
spike_id: explore-laws
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26T08:25:00Z
time_spent_min: 8
verdict: go
version-pinned: quickspec == 2.2.2
---

# Spike: QuickSpec on ordered winner operators

## Claim Tested

QuickSpec 2.2.2, run on a local GHC, conjectures the equational laws of ordered winner operators on non-negative ranks (associativity, commutativity, and idempotence of `max` and `min`, and `left(x,y)=x`), and it does not also call the left projection commutative or equal to `max`. We also checked HipSpec’s published compiler requirements.

## Minimal Test

Shared model: a rank is a natural number; `max` is the greatest rank observed. The QuickSpec signature is `zero`, `max`, `min`, and `left` on a `Word` newtype `Rank` whose generator draws only `{0,1,2,3}`. Term size stops at 5, which is large enough for `max (max x y) z`.

The run used GHC 9.6.7 and cabal-install 3.12.1.0 from a private temporary prefix, Hackage index `https://hackage-content.haskell.org/`, and `quickspec == 2.2.2`. Source is `Winner.hs`. The law section appears in [the run record](evidence-quickspec.log).

A separate Python enumerator (`enumerate.py`) is the dependency-free control. It evaluates every term on the same 64 environments of `(x,y,z)` in `{0,1,2,3}` and records an equation only when a later term matches an earlier representative. Named laws are a second table with expected hold/fail bits. The script exits 1 if a named bit or a required discovered equation is wrong. `repro-command.sh` prints that JSON and does not overwrite `evidence.log` unless `EXPLORE_LAWS_WRITE_LOG=1`.

## Evidence

QuickSpec reported eleven laws (exit 0):

```
  1. left x y = x
  2. max x y = max y x
  3. max x x = x
  4. min x y = min y x
  5. min x x = x
  6. max x zero = x
  7. min x zero = zero
  8. max (max x y) z = max x (max y z)
  9. max x (min x y) = x
 10. min x (max x y) = x
 11. min (min x y) z = min x (min y z)
```

It did not print `left x y = left y x` or `left x y = max x y`.

Python control, same operators, size ≤ 5, 1204 terms, 18 behaviours, 1186 equations to the first representative. Assertions passed (`ASSERTIONS_OK`). Discovered examples (search output, not the named table): `left(x,y)=x`, `max(y,x)=max(x,y)`, `max(max(x,y),z)=max(x,max(y,z))`, `min(min(x,y),z)=min(x,min(y,z))`, `max(x,0)=x`, `min(x,0)=0`, `max(x,x)=x`, `min(x,x)=x`. The named table still records the prewritten checks, including failures. Absent from the discovered set: `left(x,y)=max(x,y)`, `left(x,y)=min(x,y)`, `left(x,y)=left(y,x)`, `min(x,y)=max(x,y)`.

Instrument negative control: a tester that only samples `x=y` accepts commutativity of `left` and of `right`. The 64-environment check rejects both.

HipSpec was not built. Its [installation guide](https://github.com/danr/hipspec#installation) says it is maintained for GHC 7.8.3 and needs a development QuickSpec of that era, installed by `cabal install hipspec/ quickspec/`. This run's compiler is GHC 9.6.7 and the library pin is release 2.2.2. That is a toolchain mismatch, so a build was not attempted.

## Verdict: go

QuickSpec 2.2.2 did conjecture the winner laws on this signature, including associativity and `left x y = x`, and it did not conjecture the false commutativity of `left`. The Python control finds the same equations by exhaustive comparison on 64 environments and rejects the shallow commutativity check. These are tests on a four-element carrier (QuickSpec via QuickCheck; the enumerator exhaustively). They are not proofs for every natural-number list, and they say nothing about payloads, ties, or effects.

## Why HipSpec is not practical here

The maintained compiler in the HipSpec README is GHC 7.8.3. GHC 9.6.7 is what this spike actually ran. No further install was required to record that blocker.

## Limitations

- With GHC and Cabal on PATH and a current package index (`cabal update`), run `sh docs/spikes/explore-laws/replay-quickspec.sh` from the repo root. The first run downloads and builds dependencies. [QuickSpec](https://github.com/nick8325/quickspec) is pinned in the Haskell script. The random sample and transitive dependencies may vary.
- The working signature registers `Rank` and its generator explicitly. A first run on raw `Word` printed no variables and no laws.
- Default Python replay does not refresh `evidence.log`.
