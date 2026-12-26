---
spike_id: explore-laws
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26T08:11:19Z
time_spent_min: 12
verdict: inconclusive
version-pinned: null
---

# Spike: QuickSpec on ordered winner operators

## Claim Tested

Real Haskell QuickSpec can conjecture the equational laws of ordered winner operators on natural-number ranks (associativity, commutativity, idempotence of `max` and `min`), and those laws do not also accept a biased choice. HipSpec is practical to prove them on a current local GHC.

## Minimal Test

Shared model from the campaign grant: a rank is a natural number; `max` is the greatest rank observed. This spike also includes `min` and the biased operators `left(x,y)=x` and `right(x,y)=y`.

QuickSpec was not executed. `ghc`, `cabal`, `stack`, and `ghcup` are absent from `PATH`. A Homebrew bottle cache entry for GHC 9.14.1 and cabal-install 3.18.2.0 was visible in one directory listing and gone on the next; nothing was unpacked. Policy for this node forbids a global Homebrew change and forbids downloading a compiler. No QuickSpec binary or Hackage build was produced.

HipSpec was not built. Its README states it is maintained for GHC 7.8.3 and depends on a development QuickSpec of that era (`https://github.com/danr/hipspec`, Installation instructions, read 2026-12-26). That is not the GHC 9.14 bottle that was cached here, and not current QuickSpec 2.2.2 (`https://github.com/nick8325/quickspec`). The 2021 QuickSpec survey (arXiv:2109.03721) says QuickSpec only tests conjectures; HipSpec was the separate inductive prover that consumed those conjectures as lemmas. HipSpec is incompatible with this machine's available toolchain. No install was attempted.

Fallback, run in place: `enumerate.py` enumerates typed terms up to size 4 over `{max,min,left}` and the constant `0`, on the finite carrier `{0,1,2,3}`, and keeps an equation only when both sides agree on every environment. `repro-command.sh` reruns it. The script exits 1 if a named law's hold/fail bit disagrees with `EXPECTED_HOLDS`.

## Evidence

Command (cwd does not matter):

```sh
python3 /Users/dukejones/work/WorldTree/MetaCoding/docs/spikes/explore-laws/enumerate.py
```

Observed stderr: `ASSERTIONS_OK`. Exit code 0. Stdout is `evidence.log`.

Measured on this run: 52 terms of size ≤ 4, 19 distinct behaviours, 33 equations from a larger term to a smaller representative of the same behaviour.

Named results (counterexample is one environment where the two sides differ):

| Law | Holds on {0,1,2,3} | Witness |
|---|---|---|
| max commutative, associative, idempotent | yes | exhaustive |
| min commutative, associative, idempotent | yes | exhaustive |
| left associative, idempotent, and `left(x,y)=x` | yes | exhaustive |
| left commutative | no | `left(0,1)=0`, `left(1,0)=1` |
| right commutative | no | `right(0,1)=1`, `right(1,0)=0` |
| absorption `max(x,min(x,y))=x` and `min(x,max(x,y))=x` | yes | exhaustive |
| `max(x,0)=x` | yes | 0 is bottom for max |
| `min(x,0)=x` | no | `x=1` gives 0 |
| `min(x,0)=0` | yes | 0 is absorbing for min |
| `left(x,y)=max(x,y)` | no | `x=0,y=1` gives 0 vs 1 |
| `min(x,y)=max(x,y)` | no | `x=0,y=1` gives 0 vs 1 |

Single-application equations the enumerator kept include `max(y,x)=max(x,y)`, `max(x,x)=x`, `max(x,0)=x`, `max(0,x)=x`, the same shape for `min` except `min(x,0)` stays `min(x,0)` rather than `x`, and `left(x,0)=x`. `left(0,x)` collapsed to `min(x,0)` because both are constantly 0. `left(x,y)` itself did not collapse to `max` or `min`.

Instrument negative control, same run: a tester that only samples `x=y` accepts commutativity of `left` and of `right` (`shallow_accepts_*` true). The exhaustive tester rejects both. A green "commutative" from the shallow tester would be a false law.

How far the laws identify the operator:

- Associativity, commutativity, and idempotence hold for both `max` and `min`. That semilattice theory does not say which one you have.
- The constant `0` separates them: `max(x,0)=x` holds and `min(x,0)=x` fails.
- `left` shares associativity and idempotence with both, and shares `left(x,0)=x` with `max`, but commutativity fails, so it is not the semilattice. It is also not `min`, because `left(x,0)=x` while `min(x,0)=0` (`x=1`).
- So these equations separate three operators. They do not determine a unique winner from the semilattice laws alone, and they say nothing about payloads, ties, or effects. The carrier is four ranks, terms stop at size 4, and the check is exhaustive testing on that carrier, not a proof for every natural-number list.

## Verdict: inconclusive

QuickSpec did not run, so this spike does not show what QuickSpec 2.2 would print. The fallback enumerator did produce the conjectures the node asked for, and a negative control: shallow sampling invents commutativity for a biased choice, and the full carrier separates `max`, `min`, and `left`. HipSpec is a no-go on practicality here (GHC 7.8.3 only, per its README), not an inconclusive build.

## What Blocked Validation

No GHC on `PATH`. The local bottle files were not still in `~/Library/Caches/Homebrew/downloads/` when unpack was attempted. Downloading a compiler or running `brew install` was out of scope. HipSpec's documented compiler is GHC 7.8.3, so a build against a hypothetical GHC 9.14 would not have been the supported configuration anyway.

## Recommended Follow-Up

To rerun the fallback: `sh docs/spikes/explore-laws/repro-command.sh` from the repo root (the script `cd`s to its own directory).

To actually run QuickSpec, a later spike needs a user-approved local GHC (no global link required) and network to Hackage, then a signature with `max`, `min`, and `left` on a small `Ord` type plus the constant `0`. Expect tested laws, not proofs. Do not spend that budget on HipSpec unless the compiler is GHC 7.8.3 and the old QuickSpec pin is accepted.
