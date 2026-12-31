---
spike_id: proof-boundary
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 25
verdict: go
version-pinned: leanprover/lean4:v4.35.0 (eb6cafb7290e); antt 3237c1496bb7566637d2bacf51c67d8c984d4e56
---

# Spike: what a 4-phase proof still says on a bit pair

## Claim Tested

For one scheduler step, tick, reset, and the due bit commute with the encoding "high bit, low bit" of a phase in {0,1,2,3}. That commutation can be rechecked in Lean by cases and in AnTT by clauses, and AnTT can pack tick so univalence carries it. Replacing the encoding with swapped bit weights, or replacing phase equality with due equality, breaks reuse. A passing check does not read a separate source program.

## Source meaning and settings

These are the intended machine, written here and not derived from either checker.

- State is a phase in {0,1,2,3}.
- tick adds one and wraps. reset returns to 0. due is true only at 0.
- The caller observation in this spike is due after one tick, not the phase.
- Modulus is fixed at 4. There is no queue, no empty list, and no second implementation in another repository.
- "Empty" here means the start phase 0 before any step. It is not an empty collection. A reset and four ticks can land on that same phase.

The proof model is `src/Phase.lean` and `src/Lib.antt`. Both define the phase machine and the bit machine. Neither imports the other, and neither loads a third program.

## Minimal Test

Lean 4.35.0 elaborates `src/Phase.lean` and emits C. The caller is defined as the bit step. A `csimp` equation replaces that definition with the phase step. A second caller uses a copy of the bit step that has no `csimp` theorem. AnTT checks `src/Lib.antt` (35 declarations, 0 rejected). A mutant claims the swapped encoding commutes with tick and is rejected.

Replay: `sh docs/spikes/proof-boundary/repro-command.sh`. Captured output is `evidence.log`.

## Obligations

| Claim | Lean | AnTT | What breaks reuse |
| --- | --- | --- | --- |
| Round trip of the 2-bit encoding | Proved, `round_to` / `round_from`, no axioms printed for the tick lemma beside it | Proved, `from-to` / `to-from`, each a `refl` | Dropping either direction. Not rechecked. |
| tick commutes with the correct encoding | Proved, `tick_comm`, cases, axiom report: no axioms | Proved, `tick-hom`, four `refl`s | Swapped weights. See below. |
| reset commutes | Proved, `reset_comm` | Proved, `reset-hom` | Not given a second encoding. |
| due commutes | Proved, `due_comm` | Proved, `due-hom` | Observing only due does not fix the phase. |
| Start, reset from phase 2, and four ticks are all due | Proved, `stories_same_due` | Proved, `story-empty`, `story-reset`, `story-four` | These are the same final bit. The proofs do not record the intermediate dues, so they do not separate the three stories. |
| reset is always due; one tick from phase 1 is not | Proved, `reset_always_due`, `tick_from_p1_not_due` | Proved, `reset-always`, `tick-p1-not-due` | The reset lemma does not apply to tick. The changed assumption is which operation. |
| Phases 1 and 2 have the same due bit and different next codes (2 and 3) | Proved, `hidden_same_due`, `hidden_tick_differs`, no axioms | Proved, `hidden-same-due` by `refl`. `hidden-differ` uses `suc-ne-zero` after two successor injections. It does not use `dueP` | A proof of due equality is not a proof of the next phase. |
| Swapped weights fail at phase 0: tick goes to (true, false), the bit tick of (false, false) goes to (false, true) | Proved, `wrong_translation_fails`, no axioms | The two sides are separate `refl`s (`wrong-at-p0`, `wrong-tick-at-p0`). The false universal commutation is not a theorem in the good file. The mutant that asserts it by `refl` is rejected: TypeMismatch, exit 1 | The changed assumption is the translation, not the tick clauses. |
| Transport of phase 1 along the equivalence is (false, true) | Not a univalence proof. The Lean file is case analysis | Proved, `transport-p1`, `unfolding transport`, `refl` | Open if the encoding function changes and this line is not rechecked. |
| Packed tick (ignore the second argument) is carried by `ua-glue_op₂` | Not attempted | `tick-path` is accepted. `tick-at-zero` is `sym (tick-hom p0)`, so the bit fact at 00 is the phase proof | The packing is an adapter. `ua-glue_op₂` does not take a unary operation. Carrying this lemma does not show the bit machine was checked against another source. |
| Emitted caller versus the definition the text calls | Observed in C. `l_caller` calls `l_stepPhase`. `l_callerPlain` calls `l_stepBitsPlain`. `step_agree` depends on `propext` and `Quot.sound` | No code generation in this run | The plain caller still executes the bit step. Equality of the two functions is not what either caller executes. |

## Effort

Counted from the files in this directory, not from a timer inside the checkers.

- Adapter: encoding, inverse, bit operations, the swapped map, and the binary packing of tick. About 70 lines across the two sources (`toBits` through `dueB` in Lean; `toBits` through `tickB2` in AnTT).
- Proof: commutation, the three stories, the hidden-state split, and the wrong translation. Lean `tick_comm` is four `rfl`s. AnTT `tick-hom` is four `refl`s. The hidden difference in AnTT is the only proof that calls a library lemma (`suc-ne-zero`).
- Recheck: one Lean elaboration, one AnTT check, one mutant check. This run's AnTT line says 0.17 s and 35 declarations admitted. The shell's one-second clock reported Lean as 0 and AnTT as 1, so those shell numbers are only buckets. No second source program was rechecked, because none was an input.

## Evidence

`evidence.log` is the repro script's stdout with the temporary directory path removed.

Axiom lines from that log:

```
'tick_comm' does not depend on any axioms
'step_agree' depends on axioms: [propext, Quot.sound]
'wrong_translation_fails' does not depend on any axioms
'hidden_tick_differs' does not depend on any axioms
```

Caller bodies from that log:

```
LEAN_EXPORT uint8_t l_caller(uint8_t v_p_262_){
  v___x_263_ = l_stepPhase(v_p_262_);
}
LEAN_EXPORT uint8_t l_callerPlain(uint8_t v_p_268_){
  v___x_269_ = l_stepBitsPlain(v_p_268_);
}
```

Mutant from that log: exit 1, `TypeMismatch` at `false-comm`, expected `toSwap (tickP p) ≡ tickB (toSwap p)`, got a reflexivity type.

## Ancestry

- `tick_comm` and `tick-hom` do not cite a library arithmetic lemma. They compute.
- `step_agree` is `funext` plus cases. The axiom report names `propext` and `Quot.sound`. That equation is what `csimp` uses. It is not the body `l_caller` runs after the rewrite: the C body is `l_stepPhase`.
- `hidden-differ` reduces the code gap to `suc-ne-zero`. It does not mention `dueP`. Same due bit, different proof.
- `tick-at-zero` is `sym (tick-hom p0)`. The bit-side fact at 00 is the phase homomorphism, transported in the trivial sense of being the same `refl`. It is not new evidence about a separate bit implementation.

## Verdict: go

The split above is what the two checkers accepted and what the mutant rejected. Commutation of tick, reset, and due survives this one encoding change, as case analysis. The due bit does not determine the next phase. The swapped translation does not commute at phase 0. Univalence carried the packed binary form of tick; the unary source operation was not the thing `ua-glue_op₂` received.

This does not establish that a phase machine in some other repository is correct. Both files were written as the spec. A lemma carried along the equivalence depends on the homomorphism we supplied.

## Limits

- No intermediate trace. Final due equates start, reset, and four ticks.
- AnTT has no internal negation of the swapped commutation. The rejection is the checker refusing `refl`.
- Lean did not use univalence. The two tools did not check each other's files.
- `csimp` was observed in generated C for these two wrappers only.
- Shell timings are one-second buckets. The AnTT tool printed 0.17 s.
- No fresh reader looked at this directory.

## A continuation visible through the actual query

The earlier one-tick witness compares phase codes. A due-only reader
cannot see those numbers. The additional Lean theorem
`due_separates_after_two` checks that phases 1 and 2 still agree on
`due` after one tick, then disagree after two. This is a model result.

## Later change

2026-12-31. Three declarations were appended to each of `src/Phase.lean`
and `src/Lib.antt` for the atlas: a named start on each side and the
lemma that the mapping sends one to the other. Nothing above was
edited. The counts above describe the run of 2026-12-26. AnTT now
admits 38 declarations in `src/Lib.antt`, and `repro-command.sh` still
passes.
