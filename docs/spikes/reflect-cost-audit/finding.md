---
spike_id: reflect-cost-audit
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 20
verdict: no-go
version-pinned: homoiconic@3122521938cc8c953b0915eb0a52740af8a836f3, Lean 4.35.0 (eb6cafb7290e8bd5f2937522d8d804f58f02bafc) via the kernel toolchain
---

# Spike: measuring Reflect can change the conclusion

## Claim Tested

Agreement of `runSpace` and `runSpaceLeft` on the ended state, at the same fuel, is enough to conclude that a cost measurement did not change the admission decision and did not hide a charge perturbation.

## Minimal Test

`repro-command.sh` archives `kernel/` at `3122521938cc8c953b0915eb0a52740af8a836f3` into a private temp directory, copies `Audit.lean`, and runs `lake build audit` with the kernel toolchain. `Audit.lean` imports `Reflect.Arith`, `Reflect.Hold`, and `Reflect.HoldProof`, and applies `runSpaceLeft_fst`, so the file does not compile if that theorem no longer says the measured run's first component is `runSpace`.

The executable builds a `prim` state whose stack is a text and operation 8 (`codes`). It asks the real `arithCost`, `stepCost`, and `stepCostWithin`. It runs `runSpace` and `runSpaceLeft` on `Space.ledger` with the same fuel and credit. Shape 22 is a reached `prim` with two stack values (the step was not taken). Shape 11 is a reached `done` with one stack value (the step was taken).

Two sandbox controls sit beside those calls. They are not kernel functions. `chargeFull` walks `len` cells and then caps; `chargeEarly` stops at `cap + 1`. A one-unit error is `admitsAt`, which compares a supplied charge with fuel. The long case is length 200000 (true charge 200001). The exact-budget case is length 16 (true charge 17) at fuel 17. The neighbor is that same text at fuel 16.

No timer is an acceptance gate.

## Evidence

One run of `sh docs/spikes/reflect-cost-audit/repro-command.sh`. Stdout of the audit and the toolchain line are in `evidence.log`. The build also warned that `Reflect/HoldProof.lean:104` has an unused `simp` argument `hm`. That file was not edited.

Pinned behaviour of the real charge, operation 8 on a text:

- Length 16 costs 17. Length 200 costs 201. Length 200000 costs 200001.
- `stepCostWithin` at cap 16 returns 17 on both the length-200 text and the length-200000 text. At cap 17 it returns 18 on both.
- Asking that charge at cap 16 and comparing it with fuel 17 admits the length-200000 step (`wrong-cap-admits-big`). Asking it at cap 17 refuses the same step (`fuel-cap-refuses-big`).
- Cap and fuel 17 on the length-16 text admits. Cap and fuel 16 refuses.

`runSpace` and `runSpaceLeft` agreed on every pair that was run:

- Length 200000, fuel 17, credit 50: both shape 22. Credit left on the measured run stayed 50.
- Length 16, fuel 17, credit 1000000: both shape 11. Credit left was 999965.
- Length 16, fuel 16, credit 1000000: both shape 22.
- Empty text, fuel 1, credit 1000000: both shape 11. Credit left was 999997.
- Fuel 0 on the length-16 text: the two shapes agreed. The log does not print that shape.

The credit figures are the second component of `runSpaceLeft` only. This run does not explain the 35 or the 3. `runSpace` does not return a credit.

Sandbox controls, same run:

- At cap 16 and length 200000, the full walk and the early stop both return charge 17. Visits are 200000 and 17.
- A check that compares only the charge stays green. A check that compares visits does not.
- Charge 200001 and charge 200000 both refuse at fuel 16.
- Charge 17 and charge 16 both admit at fuel 17.
- At fuel 16, charge 17 refuses and charge 16 admits.
- At fuel 17, charge 17 admits and charge 18 refuses.

The link step reported four generated C files whose text contains `stepCostWithin`. The log does not name those files. That count says the within-charge function was compiled. It does not by itself say which call in `runSpace` was rewritten to it. The source of the pin defines `runSpaceWithin` as passing `fuel + 1` into `stepCostWithin`, with `@[csimp] theorem runSpace_eq_within`, and the same pattern for `runSpaceLeftWithin`. This run compiled that source. It did not print the csimp rewrite.

## Verdict: no-go

Ended-state agreement is the wrong instrument for this question. On the cases above, `runSpaceLeft` did not change the ended shape relative to `runSpace`. A probe that still calls `stepCostWithin` but with a cap one below the fuel does change the admission of the length-200000 codes step: cap 16 and fuel 17 admits it, and cap 17 refuses it. The kernel runners pass the fuel as the cap. A fixture that uses 16 and 17 together is not that call.

The result-preserving full walk keeps the charge and the refusal, and changes the visit count. The kernel equality does not return that count, so the equality stays true while the walk changes. A one-unit drop is invisible on the long refusal and on the exact affordable budget, and visible on the neighbor (fuel = true charge − 1) and as a one-unit rise at the exact budget. One meter cannot stand in for the others.

## Why the Hypothesis Is Wrong

The hypothesis treats one agreement as several. Output agreement of the two runners held while three other differences did not: the wrong cap changed admission, the full walk changed visits, and the one-unit drop changed admission only on the neighbor. A later optimizer that cites only `runSpaceLeft_fst` or only a shared refusal has not shown that the charge walk or the accounting is unchanged.

## Recommended Replan

Keep these cases as negative controls. Do not accept a charge probe whose cap is not the fuel it will compare against. Do not use a timing ratio on samples near the clock. Any later cost claim needs a visit count, or another observation the equality does not already imply, plus the exact-budget case and the fuel = charge − 1 neighbor. This brief does not choose a Reflect policy.

## What this run did not see

- Storage and allocation. Nothing in the log is a resident set or a heap count.
- Runtime. No duration was recorded, and none is an acceptance check. There is no performance conclusion, including no claim that the fuel-capped walk is faster.
- Which of the four C files contain the call, and whether the built `runSpace` is the csimp replacement. The name's presence is not that proof.
- A second measuring instrument inside the compiled kernel. The local counters were reviewed separately.
- The meaning of the credit deltas 35 and 3. They are printed, not interpreted.
- Any edit under `homoiconic/`. The archive was the only Lean source that was compiled.

## Limits

The visit model consists of two local list traversals in `Audit.lean` (`chargeFull`, `chargeEarly`). It was checked against `arithCost` at lengths 16, 200, and 200000 for the charge `length + 1`, not against a second instrument inside `stepCost`. The one-unit cases use that same charge number. They are not a mutated `Ops` instance.

`Space.ledger` counts every state as over the bar. A step whose answer does not fit the credit ends `full` rather than by a recount. The taken steps in this run fit the credit that was supplied. A host `count` was not tried.

The previous fixture in this directory compared a cap of 16 with a fuel of 17 and timed that Python loop. That comparison admits the long step for the reason above. It is withdrawn. `audit.py` is removed so that loop is not the replay.


The independent replay checks the exact type of the imported projection
theorem in `measuredResult` (axioms `propext` and `Quot.sound`). It
also asserts the paid, refused and neighboring shapes directly. Charge
agreement uses real calls. The two local controls traverse lists and count
the visited elements, separately from the instrumented kernel. No visit
count is inferred from a timing.
