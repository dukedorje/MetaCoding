---
spike_id: search-to-proof
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
verdict: go
version-pinned: leanprover/lean4:v4.35.0
---

# Spike: finite search triages a rank fold; Lean checks the emitted expression

## Claim Tested

A grammar of left/right folds, min/max, and raw / `rank + 1` / saturating encodings, decoded as the identity or as the compare-lean sentinel, can be scored against `pickLatest` on one projection (physical = rank, logical = 0, replica `r`). Histories of ranks `0..2`, length at most 3, are the training set. Saturation at 3 is one past that alphabet. The candidates that match training are bounded. The saturating ones fail on generated histories that contain rank 3. One surviving expression is the subject of a Lean theorem proved by the existing `decode_stream` and `stream_batch`. The same proof term does not inhabit the saturating statement. That is a certificate for the emitted model expression, not a proof of the TypeScript function, and not a discovered proof template.

## Minimal Test

`search.ts` imports `pickLatest` and enumerates 24 candidates. `emit.ts` appends declarations, built from those same fold strings, onto a copy of `docs/spikes/compare-lean/src/Compare.lean` in a temp directory. `selected_defeq` is `rfl` between the emitted left-max-plus statement and `fromSent (streamSent xs) = stream xs`. `selected_universal` rewrites with `stream_batch` and applies `decode_stream`. `impostor_refuted` is `decide` on the concrete list `[3]`. `SearchReject.lean` gives the saturating statement the proof term `decode_stream` and must fail with a type mismatch. Train failures are counted as `NO-PROOF` and are not sent to Lean. `sorry` is not used.

## Evidence

Training survivors: `L/R max plus sent` and `L/R max sat sent`.
Holdout (lists of length ≤ 2 over `{0,1,2,3}` that contain 3) refutes both `sat` candidates. Both `plus` candidates still agree. Empty versus `[0]` eliminates raw max and identity decode.
`selected_defeq` depends on no axioms. `selected_universal` depends on `[propext]`, the same axiom `decode_stream` and `stream_batch` already use. `impostor_refuted` depends on no axioms. The reject log contains `Type mismatch` (`decode_stream` has the `streamSent` type, not the saturating fold) and does not contain `unknown identifier`. The compiler's non-zero status is the rejection.

## Verdict: go

Finite agreement kept four candidates. A generated next rank removed the two that saturate at 3. Lean accepted a universal theorem whose statement is the emitted non-saturating fold, and refused to accept that theorem's proof for the saturating fold. The concrete counterexample is checked in Lean, separately from the search.

## Limits

- The oracle fixes logical clock, replica, and payload. It does not exercise ties, effects, or the rest of `compareHlc`.
- Agreement on the holdout is still finite. Only the emitted `plus` fold is tied to `decode_stream`.
- Right-fold `max` matches on these lists because `Nat.max` commutes. It is not the definitional subject of `decode_stream`.
- No claim that the search found a proof, or that the kernel implements this Lean term.
- Replay prints a fresh temp directory. It stops when the certificate compiler fails. Rejection is a failed compile, distinguished from an unknown identifier.
