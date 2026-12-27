# Which part of an improvement generalizes?

The training winner returned a correct answer on every new example.
It also lost to the runner-up on total cost. And two programs with
provably identical balance functions disagree under a plausible reading
of “withdrawal.”

These are three different claims. We can prove the first within a
grammar, measure the second on a workload and ask the people who own
the domain about the third.

## Try it

Start in `research/reflect` after [setting up the lab](README.md#try-it).

```sh
./lab.sh boundary 1 -1 -1
./lab.sh boundary 2 -1 -1
./lab.sh generate
./lab.sh verify-winner
./lab.sh generated-code | ./lab.sh run-winner +7 -5 -9 +1
./lab.sh inspect 0
./lab.sh inspect 1
./lab.sh inspect-successor | ./lab.sh reuse +7 -5 -9 +1
./lab.sh transfer | diff -u transfer.txt -
```

The [replay](transfer.py) checks the frozen selection, exported code,
independent answers and changes of interpretation. The [complete
results](transfer.txt) include losses. Both alternate paths are opt-in.
We have left the installed baseline and the selection workload intact.

## The most consequential failure was in the question

One independently proposed workload describes a household ledger with
refused overdrafts. Our arithmetic handles an unaffordable withdrawal
by taking everything left. Refusing the transaction could instead mean
leaving the account untouched.

The replay enumerates short unit transactions and finds a witness. Open
with one unit. Withdraw one twice. The first succeeds and the second
cannot. The compressed program withdraws two in one go.

| Rule | Two withdrawals of one | One withdrawal of two |
| --- | ---: | ---: |
| Take what remains | 0 | 0 |
| Decline the whole unaffordable withdrawal | 0 | 1 |

Both programs have **identical** final answers for every starting
balance under the first rule. Using the second rule, the original and
compressed histories disagreed on at least one sampled opening for
15 of the 29 evaluation histories. The samples were zero, one and the
threshold with its nearest natural neighbors. This is a search for
witnesses, not an estimated failure rate in real accounts.

We proved the exact boundary. Let `d` be the magnitude of the most
negative signed prefix, including the empty prefix. The usual summary
specifies `f(x) = max(0,x − d) + c`. [`transfers_iff`](Boundary.lean)
says **all programs with that summary agree under the decline rule at
opening x exactly when x ≥ d**. Above the threshold every withdrawal
is affordable. Two particular histories may still agree below it.

The proof below the threshold is constructive. For any natural `k`,
deposit `k`, withdraw `d+k`, then deposit `c`. The ordinary summary
stays the same for every `k`. If `x < d`, the decline rule leaves
`x+k+c`. So even the size of the possible error is unbounded when all
we retain is the old summary. A new example cannot repair information
that the representation erased.

A decision to support declined withdrawals would require a separate
contract. The new command diagnoses the difference. It never silently
changes the meaning of an existing certificate.

## What the search actually discovered

The [previous synthesizer](self-diagnosis.md) chose from supplied
builders. The new [generator](Generate.lean) reads the exact quoted
[probe engine](condense-probe.hom), aligns two recursive scans, and
constructs executable Reflect terms. We supplied the fusion template,
a zero-initialized triple, the de Bruijn variable layout, the record
format, arithmetic instructions and a possible shortcut. This is a
search for updates inside that template. The grammar was informed by
the previous solution.

For a deposit and a withdrawal independently, the search can keep, add
or subtract the amount in each of three registers. A separate bit permits
a deposit to reuse the computed lower answer for the upper answer while
total withdrawals are zero. That gives `3^6 × 2 = 1,458` candidates.
The generator preserves the extracted emitter, continuation and learned
inference operand. One control changes the operand to an extensionally
equivalent expression. Another omits evidence. Both are rejected.

On the four original training histories, 1,456 trials failed after
two runs each. We charged the failed runs 1,393,499 fuel out of
1,400,342 for the search. The two survivors rediscovered the supplied
fused recurrence. The direct primitive implementation cost 3,389 fuel
versus 3,454 with sharing. The supplied fused engine used 3,917.
The saving over the earlier implementation comes from how the operations
are expressed in Reflect. We did not discover a new recurrence.

### From tested proposal to proof

The optional [upstream module](https://github.com/WorldTreeNetwork/homoiconic/blob/c171434bf2ed37c0f57e52fdfff35c5d123d3557/kernel/Transform/Fused.lean)
proves a reusable rule for the actual recursive program. Supply a proof
about a single update under its concrete interpreter environment and
obtain the exact synthesis receipt for every finite chain in the
grammar. It also proves an input-dependent price threshold for the
modeled compiled machine. Below it the program cannot halt. At or above
it the program halts with the specified receipt.

[Winner.lean](Winner.lean) discharges that update obligation for the
generated direct implementation. `verify-winner` reruns the search and
checks structural equality between its actual engine and the proved
term. The theorem covers the bare engine and the specified inference
function. The parser, the search, the surrounding self-diagnostic driver,
host, and saved JSON are outside that theorem. `run-winner` requires
both the application and the copy of its template to match before it
runs the known program. It still checks every receipt. It does not
retrain. `generated` and `generated-batch` do train once per process.

A multiply-by-one quote demonstrates why the input grammar matters.
The surface guest processes that opcode like subtraction and emits a
plausible receipt. The source-bound checker rejects it. See the
[executable upstream contract](https://github.com/WorldTreeNetwork/homoiconic/blob/c171434bf2ed37c0f57e52fdfff35c5d123d3557/kernel/TransformGuestContract.lean).
It also checks all 1,555 histories through length four with amounts
0–2 at 745 fuel and a fifth-operation witness requiring 872. Those
numbers concern the bare surface guest, not the wrapped generated code.

## Where the price ranking changed

Claude Fable 5.2 wrote [seven workload families](challenges.json)
against the previous lab without seeing new implementations. The
generator author worked without access to the fixtures during design.
The frozen cases are at `eafa9cc` and the generator, inspector and
[winning quotation digest](selected.sha256) at `2baf31e`. The conductor
saw family descriptions before the freeze. The challenge author knew
the old algorithms. This is an independent stress test, not a random
sample or a fully blinded study.

Of 30 distinct histories, the empty history also appeared in training.
We excluded it from all transfer totals. The table counts one execution
of each remaining history. Each price includes the same self-inspection
wrapper. Lower is better.

| Implementation | Training fuel | Fuel across 29 cases | Cases where the selected engine was cheaper |
| --- | ---: | ---: | ---: |
| Original interpreter | 16,790 | 2,565,176 | 27 |
| Specialized probe | 6,998 | 1,999,586 | 27 |
| Previously supplied fused | 3,917 | 1,144,965 | 29 |
| Previously supplied reuse | 4,005 | 1,062,769 | 21 |
| Selected direct engine | 3,389 | 1,106,901 | — |
| Generated runner-up, retrospective | 3,454 | 1,025,751 | See below |

The selected engine beat supplied reuse on more cases, but its eight
losses outweighed the wins. Reuse won four of seven families by total
fuel. On a single deposit of `2^497` the selected engine tied the
original at 2,876 fuel. At `2^498` it lost by one. This is a measured
adjacent pair, not a universal price theorem.

The 29 histories differ from training by exact input. Some still have
familiar structure. After review we excluded any history with a training
summary, a summary in the small formula-discovery grid or a nonempty
training program as a prefix. On those 23 cases the winner still beat
the old fused engine on every case. It used 694,258 fuel in total,
compared with 650,118 for supplied reuse. This sensitivity check uses
the same evaluation set.

An independent review suggested replaying the generated sharing variant.
It won only 12 cases outright against the winner, yet used less total
fuel. Its score is retrospective. We kept the frozen selection. The
training set had only one positive deposit before any withdrawal and
no large deposit-only example. These cases are now regression tests.
Any new claim based on changing the objective or training mix needs
fresh evaluation families.

At the observed saving over the supplied fused implementation, the
search alone takes 37 repetitions of the entire 29-case batch to pay
back, or 38 including reference runs and replay.
Against supplied reuse it never pays back on this mix. Measuring
the four references costs another 31,710 fuel, replay costs 3,389 and
the separate malformed-output control costs 86. These counts omit host
generation, compilation, verification and the cost of designing the
grammar. A failed comparison stops the score rather than counting an
exhaustion as a win.

## Making the inspector cheaper

[Inspector.lean](Inspector.lean) delegates inspection of the original
template to a [specialized visitor](inspect-walk.hom). It dispatches
by node arity, skips literal contents and knows the pinned interpreter
is a lambda. The original driver remains in the emitted program. A
different language encoding or interpreter shape needs a new check.
The host independently validates the count, stable minimum, price and
exact successor. The exported quote matches the old command byte for
byte.

| Guest fuel across three incumbents | Original | Specialized walk | Warm cache |
| --- | ---: | ---: | ---: |
| Direct | 315,744 | 126,684 | 11,964 |
| Interpreted once | 12,009,442 | 5,886,098 | 95,428 |

Each row uses the original, probe and fused engines in turn. Only the
two cold implementations competed on direct fuel. The specialized
walk won. The second row tests transfer to a different execution layer.
The budgets are five million and thirty million fuel per invocation,
respectively. Every successful reply matched in full. Structural probes
include quoted decoys, multiple sites and calculator syntax.

The [cache](inspect-memo.hom) stores only a checked count keyed by the
exact engine and reference interpreter. Repricing still changes the
winner. Tests force a tie, a changed engine, a wrong reference and a
poisoned count. Lean checks the invariant for saved entries. The guest
comparison and selection are tested, and the host recomputes the count
on each validation. These are separate obligations.

Warm prices assume the count is already available. On the original
incumbent, two uncached walks cost 88,288 fuel. One walk and one hit cost
49,146 plus host cache construction. Changing engines made the memoized
call cost 47,357 against 45,865 for the plain walk. The three engines'
training prices cost 27,705 to establish, shared across the comparisons.

The relative cost can reverse **twice**. The replay varies a single
quoted array of zeros. A warm lookup ties the walk at 372 elements,
wins at 373 and 3,035, ties again at 3,036 and loses at 3,037. The
visitor skips the payload as code. The cache must compare the key as
data. These are measurements in a synthetic family on this kernel.
They are a reason to retain the plain walk as an option.

Run `./lab.sh inspection-time` for separate preparation, compilation
and execution, validation and cache write times. See the
[host sample](inspection-sample.csv). Each mode uses one warm-up and
nine timed rounds in fixed order on one host. The setup of the
candidate prices is excluded. A warm hit still incurs a full independent
check. Median total time for the original incumbent was 7.08 ms with
the original visitor, 4.85 ms for the walk including the cache write
and 2.13 ms on a warm hit. Median validation alone on the hit took
1.23 ms. These timings include host overhead specific to this lab.

## What should we keep?

Keep the verified direct engine and its loss cases, the cheaper uncached
visitor, and the distinction between withdrawal rules. Leave the earlier
baseline available. No result here justifies a universal automatic switch.

For future studies, freeze what a user can observe and where the cost
will be paid. Hold out entire families. Compare with the strongest
alternative, including the failures and setup costs. Ask what a caller
might have meant by a familiar word. When the answer changes the
contract, keep both meanings and search for the exact condition under
which knowledge travels between them.
