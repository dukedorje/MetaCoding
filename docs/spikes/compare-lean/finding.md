---
spike_id: compare-lean
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
verdict: go
version-pinned: leanprover/lean4:v4.35.0 (eb6cafb7290e)
---

# Spike: Lean proves the same rank fold, and @[csimp] redirects a real caller

## Claim Tested

For a history of natural-number ranks, the left fold of `observe` from `none` equals the right fold (`batch`), matching `docs/spikes/compare-antt/src/Lib.antt`. The sentinel encoding (`0` empty, `n + 1` = rank `n`) agrees with that optional value in both directions. Folding native `Nat.max` on `rank + 1` from `0`, then decoding, equals `stream` for every list. Marking that equality `@[csimp]` changes the generated C of a named caller. A sibling caller without the attribute still calls the optional fold. Empty stays distinct from rank `0` under `batch` and under the sentinel, and `foldl Nat.max 0` identifies `[]` with `[0]`.

## Minimal Test

One Lean 4.35.0 file, `src/Compare.lean`, no mathlib and no package. `join` / `observe` / `batch` / `stream` follow the AnTT definitions. `stream_batch` is induction (`foldl_join`). `to_from` and `from_to` are the sentinel round trips. `foldl_step` shows each `Nat.max acc (rank + 1)` step matches `observe` after `toSent`, so `decode_stream` is `fromSent (streamSent xs) = stream xs`. `collapse_confuses` is `rfl`. `batch_separates` and `sent_separates` are `cases` on the equality.

`reference` is defined as `streamBody`. `reference_csimp_proof` is `funext` of the pointwise decode, then `attribute [csimp]`. `caller` calls `reference`. `callerPlain` calls `referencePlain`, the same body with no `csimp` theorem. Both are `@[noinline]`.

Checked with `~/.elan/bin/lean +leanprover/lean4:v4.35.0`, C written only under `/tmp/compare-lean-build` (sandbox).

## Evidence

Axiom report (no `sorryAx`):

```
'stream_batch' depends on axioms: [propext]
'decode_stream' depends on axioms: [propext]
'collapse_confuses' does not depend on any axioms
'batch_separates' does not depend on any axioms
'sent_separates' does not depend on any axioms
'reference_pointwise' depends on axioms: [propext]
'reference_csimp_proof' depends on axioms: [propext, Quot.sound]
```

`propext` is the one Init uses for `Nat.max` (`Nat.max_comm`, `Nat.succ_max_succ`, `Nat.zero_max` each print `propext`). `Quot.sound` is only on the `funext` that turns the pointwise theorem into the constant equality `@[csimp]` requires. No `sorry`, no declared `axiom`, no `Classical.choice`.

Generated C (`/tmp/compare-lean-build/Compare.c`), same compiler run:

```
LEAN_EXPORT lean_object* l_caller(lean_object* v_xs_150_){
  v___x_151_ = l_sentBody(v_xs_150_);
  return v___x_151_;
}
LEAN_EXPORT lean_object* l_callerPlain(lean_object* v_xs_154_){
  v___x_155_ = l_referencePlain(v_xs_154_);
  return v___x_155_;
}
LEAN_EXPORT lean_object* l_reference(lean_object* v_xs_146_){
  v___x_147_ = l_streamBody(v_xs_146_);
  return v___x_147_;
}
```

`l_sentBody` calls `l_streamSent` then `l_fromSent`. `l_streamSent` is a left fold of `l_step`. `l_step` is `lean_nat_add(rank, 1)` and `lean_nat_dec_le`, which is `Nat.max`. `l_stream` is a left fold from `lean_box(0)` (`none`) through the `Option` join. `l_caller` does not mention `l_stream` or `l_reference`. `l_callerPlain` still goes through `l_referencePlain` to `l_streamBody`.

The exported body of `l_reference` is still `l_streamBody`. The substitution shows up at the use (`l_caller`), which is what `@[csimp]` rewrites. Closed checks `sample_stream` and `sample_batch` are `rfl` for `[1, 0, 2] = some 2`.

## Verdict: go

Lean 4.35.0 accepts the same replay law as the AnTT file, the sentinel equivalence, the statement that the native max fold decodes to that fold for an arbitrary list, and a negative pair (`collapse` confuses `[]` with `[0]`; `batch` and the sentinel do not). The C for `caller` is the sentinel implementation. The C for `callerPlain` is not. That is a proof-directed replacement of a caller, not two evaluations that printed the same `Option`.

No timing was measured. This does not say the sentinel fold is faster.

## Limits

- `propext` remains on every theorem that cites `Nat.max`. This test uses Init’s existing proofs.
- `Quot.sound` remains on `reference_csimp_proof` because `@[csimp]` needs `reference = sentBody`, and that is function extensionality. `reference_pointwise` does not use it.
- `l_reference` itself is not rewritten. A reader who only opens that symbol still sees `streamBody`.
- The model forgets payload, collisions, and effects. It is not a claim about the MetaCoding kernel.
- The replay prints the path to a fresh temporary directory containing the generated C. It stops on compiler errors before inspecting the output.
- Toolchain was already installed (`leanprover--lean4---v4.35.0`). This run did not install a toolchain. An earlier bare `lean --version` in the session let elan fetch 4.37.1 as the default; the spike command always passed `+leanprover/lean4:v4.35.0`.

## Later change

2026-12-31. Declarations were appended to `src/Compare.lean` for the
atlas: named starts and reads, the sentinel join, and a raw machine
that keeps the greatest rank from 0 with the mapping `toRaw` onto it.
`toRaw` merges empty with rank 0, which is the confusion
`collapse_confuses` shows. Nothing above was edited, and
`repro-command.sh` still passes.
