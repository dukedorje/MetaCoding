# Reflect asks a question, then rewrites a program

Can one observation unlock a whole set of deductions? Can the resulting
rule become executable code that we can check before we use it?

This lab takes two routes through the same small domain. With a **hidden
program**, we can ask questions and learn what follows *if our assumptions
hold*. With **source as data**, Reflect can inspect those assumptions,
run the program inside itself and emit another program. Lean gives us a way
to check the exact proposal even when the proposer is wrong.

**[What can we still conclude?](integration.md)** The second experiment
feeds the first optimizer's output into stronger tests. Try a change
that only becomes visible in the future, or find the input that makes a
[real calculator](routine.md) return 802 instead of 4.

**[Both predictions were wrong. Their difference was right.](withdrawal.md)**
The third experiment makes substitutions reversible, [searches for the
state and merge rules](synthesis.md) and [checks which calls actually
occur](caller.md). It also shows why more examples can stop teaching
us anything about which algorithm to choose.

**[Can a synthesizer improve its own engine?](self-diagnosis.md)**
A Reflect program carries a quotation of its template, inspects it and
emits an executable successor. The [upstream checker](https://github.com/WorldTreeNetwork/homoiconic/blob/c171434bf2ed37c0f57e52fdfff35c5d123d3557/docs/TRANSFORMS.md)
validates each result independently.

**[Which part of an improvement generalizes?](transfer.md)** A generated
engine matches a Lean proof for every supported input. Its cost advantage
reverses on new workloads. A plausible change in the meaning of a
withdrawal exposes a second, mathematically exact boundary.

**[What information did the transformation forget?](information.md)**
Lean checks finite information identities and a test for preserving
a question on a given sample. AnTT transports the count factors across
equivalent label types. [Try the four histories](../../docs/library/balance.md)
or run `./lab.sh entropy 0 < histories.json` from this directory.

## Try it

For traces from other software, the [code analysis spellbook](../../docs/research/spellbook.md)
describes the `overlap` command. After setup, run
`bun register.ts base | ./lab.sh overlap` from this directory to
analyze [a real register](../../docs/library/register.md).

You need Bash, Git, elan, Lean 4.35.0 and a local clone of
`homoiconic` at `../homoiconic` or pointed to by `HOMOICONIC`.
Start in the MetaCoding repository.

```sh
cd research/reflect
./lab.sh discover
./lab.sh optimize +7 -5 -9 +1
./lab.sh run 12 +7 -5 -9 +1
./lab.sh compare +7 -5 -9 +1 -- -7 +1
./lab.sh compare -4 +6 -3 +1 -- -3 +1 -4 +6
```

Start with 12 units. Add 7, subtract 5, subtract 9, add 1. Every
subtraction stops at zero. The answer is 6. The optimizer proposes
`-7 +1`. The checker accepts it for **every natural starting balance**.
The last comparison finds a counterexample to swapping two blocks.
At zero the two programs return 4 and 6.

```sh
./lab.sh optimize +7 -5 -9 +1 |
  python3 -c 'import json,sys; print(json.dumps(json.load(sys.stdin)["reflectData"]))' |
  ./lab.sh certify +7 -5 -9 +1
```

That pipe passes the replacement's actual Reflect code tree. Try a
different proposal with `echo '[1,0]' | ./lab.sh certify +7 -5 -9 +1`.
It encodes the identity function. The checker rejects it without running it.

## What should we ask next?

```sh
echo '{"bound":12,"menu":[0,1,3,5,6,7,8,9],"observations":[[4,5]],"prefer":[9,0,5]}' |
  ./lab.sh ask
```

Suppose the program might subtract any amount `d` from 0 through 12,
then add any amount `c` in that range. That gives 169 possible functions
`f(x) = max(0, x − d) + c`. Seeing `4 → 5` leaves 13. For each legal
question, group the survivors by the answer they would give. Choose the
question whose largest group is smallest. An adviser can break ties.
Here the adviser prefers 9. Try adding `[9,6]` to the observations.
One model survives and it tells us the answers to **seven** other legal
questions. We can go straight to checking the model.

[Questions.lean](Questions.lean) works with any finite list of models
predicting natural numbers at natural inputs. Lean checks that the choice
is legal, minimizes the worst survivor count for one step and shrinks the
list for every answer. When no choice exists, the models agree on every
legal input. [Experiment.lean](Experiment.lean) records which predictions
follow from agreement. The `deduced` field omits inputs already observed.
If no models survive, the result is
`inconsistent` and no predictions. `requestOnly` suggests an input
outside the menu for review. The runner never executes that suggestion.

### What the blind pilot taught us

An agent chose three synthetic targets. A separate adviser saw only
the family, seeds and menus. We froze the [public packets](public.json),
first guesses, preferences and selection rule at `652a357` before
[revealing the chains](reveal.json). Each policy could request two more
legal observations per target. Both one-shot guesses (first fit and AI)
missed the true function in all three cases.

| Case | What happened | What we can conclude |
| --- | --- | --- |
| A | Ascending inputs left eight models. Minimax needed 8 then 9. Guided minimax asked 9 first. | One good question identified `(8,5)` within the family. |
| B | All policies asked 7 and got 3. Four models survived. | All four agree everywhere on the menu. Ask for access to 0 or keep the alternatives. |
| C | Same seed, menu and advice as B. Minimax and guided minimax both asked 7 then 12. | They found a unique, wrong model `(12,6)`. It predicted three other legal answers incorrectly. The real debit was 15. |

The most instructive failure is C. Unanimity can turn a bad assumption
into many errors at once. Here is a **retrospective** test using just the
seed and first answer, before spending the second query.

```sh
echo '{"bound":12,"menu":[7,8,9,11,12,15,20,24],"observations":[[10,6],[7,6]]}' |
  ./lab.sh challenge 24
./lab.sh run 24 -5 +1 -6 +2 -7 +3 +3
./lab.sh compare -5 +1 -6 +2 -7 +3 +3 -- -12 +6
./lab.sh optimize -5 +1 -6 +2 -7 +3 +3
```

Inputs 12 and 24 tie under the declared bound. `widerTieBreak` prefers
24 because it also separates the rivals under the larger bound. The
actual answer, 15, rules out the original family. Add `[24,15]` to the
observations and run `challenge` again. Only `(15,6)` survives in the
wider family. Source inspection independently justifies a debit bound
of 18 and the checker accepts `-15 +6`. The command displays the original
and alternative assumptions side by side. It never changes the packet or
runs a probe. This policy arose *after* the reveal. A new blind test is
needed to assess it.

[Replay output](evidence.txt) records every probe, deductions, seed and
probe fuel, and the number of model predictions needed to score inputs in
queried rounds. Counts exclude filtering, computing deductions, reporting
and the cost of model advice. These are equal query budgets. Total cost
and a general advantage from AI guidance remain open questions.

## How discovery becomes a checked rewrite

1. **Supply the vocabulary.** We chose fixed additions and saturating
   subtractions, the two-parameter family, and the idea of observing zero
   and a high input. [Normal.lean](https://github.com/WorldTreeNetwork/homoiconic/blob/c171434bf2ed37c0f57e52fdfff35c5d123d3557/kernel/Transform/Normal.lean) proves that every chain
   belongs to that family. Given a positive debit bound `B` and unrestricted
   credit, a pair of inputs separates the entire family exactly when one
   is zero and the other is at least `B`. No single input suffices.
2. **Search for a rule.** [Discovery.lean](Discovery.lean) enumerates 237
   expression trees with up to two additions or subtractions over `B`,
   `f(0)` and `f(B)`. Over 75 examples it selects `d = B + f(0) − f(B)`
   and `c = f(0)`. Lean checks the selection, rules out shorter expressions
   in this grammar and proves the selected formula for *all* chains with
   a justified bound. The tempting shortcut `B − f(B)` works for zero
   credit and fails for `d = c = B = 1`.
3. **Run the rule in Reflect.** [Runner.lean](Runner.lean) emits the
   selected formula as an executable Reflect lambda. [condense.hom](condense.hom)
   receives that lambda and the source as data. It walks the syntax to
   sum all withdrawals, interprets the source at zero and that bound
   (once if they coincide), applies the formula and builds replacement code.
4. **Check the proposal independently.** [Certify.lean](https://github.com/WorldTreeNetwork/homoiconic/blob/c171434bf2ed37c0f57e52fdfff35c5d123d3557/kernel/Transform/Certify.lean)
   decodes the exact Reflect data, checks its shape and re-encoding, and
   compares both programs at zero and a bound covering **both** chains.
   Checking only the source bound would accept `-2` for `-1`. Lean proves
   acceptance exactly characterizes equivalent code in the fragment.
   `optimize` additionally checks the reported answers and requires the
   shortest normal form. It has zero, one or two operations. `certify`
   also accepts longer equivalents.
5. **State what survives.** [Bridge.lean](https://github.com/WorldTreeNetwork/homoiconic/blob/c171434bf2ed37c0f57e52fdfff35c5d123d3557/kernel/Transform/Bridge.lean) and `certify_sound`
   give the same final outcome at every interpreter depth. `certify_priced`
   gives equal readback with sufficient fuel for each input and depth.
   They leave open timing, intermediate states, equal resource exhaustion
   and whether the guest always succeeds. The proof concerns Reflect data
   and the modeled machine. The JSON transport, host compiler and native
   executable remain trusted in a run.

## A second use of the same knowledge

The [warehouse example](../../docs/discussions/two-searches.md) permits
negative inventory. [Composition.lean](https://github.com/WorldTreeNetwork/homoiconic/blob/c171434bf2ed37c0f57e52fdfff35c5d123d3557/kernel/Transform/Composition.lean) proves its signed
ledger summary is exactly `(total = c − d, lowest prefix = −d)`. Adjacent
blocks combine associatively in order. A signed ledger starting at `x`
avoids shortages exactly when `x ≥ d`. Only then does its closing balance
agree with the saturating program.

This gives us a useful test for a change of intention. Start at 3.
`-4 +4 +0` and `+0 -4 +4` have identical summaries and identical final
results for every start. The first shortage occurs at different steps.
Lean checks this witness in `timing_lost`. If the question becomes
*when did the shortage occur?*, keep the original data and reopen the
choice of representation.

## Replay and limits

```sh
./lab.sh --rebuild proofs
./lab.sh test | diff -u evidence.txt -
./lab.sh integrate | diff -u integration.txt -
./lab.sh wave | diff -u wave.txt -
./lab.sh self-test | diff -u self-evidence.txt -
./lab.sh transfer | diff -u transfer.txt -
./lab.sh entropy-test | diff -u entropy.txt -
./lab.sh overlap-test | diff -u overlap.txt -
```

[lab.sh](lab.sh) archives the kernel, its optional Transform
library, fused guest and updated calculator at
`c171434bf2ed37c0f57e52fdfff35c5d123d3557`. The original calculator
measurements use the earlier `examples/calc.hom` from
`3122521938cc8c953b0915eb0a52740af8a836f3`. Both commits must be
available locally. The lab builds in a temporary directory.
It builds offline and caches the executable and [proof audit](Proofs.lean)
under `${XDG_CACHE_HOME:-$HOME/.cache}/metacoding/reflect`. It leaves
both working trees alone. The tests require Python 3. [check.py](check.py)
uses an independent signed ledger, recomputes the questions and replays
the pilot through `trial`. It checks all 85 chains of length zero through
three over `±1, ±2`, six additional programs and rejection cases.

[Meter.lean](https://github.com/WorldTreeNetwork/homoiconic/blob/c171434bf2ed37c0f57e52fdfff35c5d123d3557/kernel/Transform/Meter.lean) connects the fuel readings to Reflect's priced
machine. On inputs 0, 1, 3, 7, 12 and 100 the opening example costs 303
fuel before and 152 after. The guest itself costs 3,290. It takes 22
repetitions of that six-input workload to cover the guest alone if the
result is reused. The lab does no automatic deployment. This excludes
host search, compilation, certification and proof costs. It says nothing
about wall-clock speed. An already short program may save nothing.

The CLI accepts up to 128 operations per chain and 512 levels of code
data. `ask` accepts natural numbers, a bound through 32, up to 128 menu
entries, 128 optional preferences and 256 observation pairs. `trial` adds
a `target` array of signed strings and a `budget` through 128. It checks
the seed separately and exposes only an observation callback to the
policies. `challenge` requires a larger bound through 32. The runner
allows five million fuel per machine call. Use this local experiment
with small inputs. Enumeration and the host JSON reader are unsuitable
for an untrusted network service.

The [second study](integration.md) takes up the first shortage. It proves
what must survive a rewrite for completed histories and what changes
if we can append transactions later. The [third study](withdrawal.md)
asks how much of that representation a search could recover with less help.
