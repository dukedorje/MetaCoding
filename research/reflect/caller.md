# Which characters actually reach the classifier?

The [calculator study](routine.md) rejected a variant that treats the
colon as a digit. We have a useful theorem about that exact program
tree. It gives the right classification for every natural number other
than 58. Can the parser supply the missing premise?

Try these from the [Reflect lab](README.md#try-it).

```sh
./lab.sh caller '1:2'
./lab.sh caller '1 :2'
./lab.sh caller '0*1:'
./lab.sh caller
```

One space changes which characters get examined. In `1:2` the original
classifier sees `1` and `:`, then the parser returns 1. The proposal
continues to `2` and returns 202. In `1 :2` both classifiers see `1` and
a space. The parser skips the space while looking for an operator and
leaves the colon unparsed. The premise holds on that run even though
the text contains a colon.

Now consider `0*1:`. Both programs return 0. Both call the classifier
on exactly the same sequence of characters, `0`, `*`, `1`, `:`. The last
answer changes from 0 to 1. Multiplication by zero hides the change.
A test that checks every call argument and the final result would
still have missed it.

## What did Lean establish?

[Caller.lean](Caller.lean) models how the parser advances over code
points. It keeps the parsing phase and parentheses depth. Arithmetic
values and operator precedence can be left out of this model of the
cursor. Even the behavior on a missing closing parenthesis matters.
The example parser consumes the next available character when leaving
parentheses without first checking that it is a closing parenthesis.

- `arithmetic_safe` covers **every string over the arithmetic alphabet**
  of digits, parentheses, the four operators and ordinary space. It
  follows from the stronger property that the model can only pass a
  character from the input. It needs no proof of well-formedness.
- `events_iff` gives the exact condition in this model for identical
  sequences of classifier arguments **and answers**. The original
  must never ask about 58. This allows some inputs outside that
  alphabet. It makes no claim that callers care about every event.
- `call_boundary` uses this premise to prove equal direct outcomes of
  the original and proposed Reflect function trees for every argument
  reached by the model.
- `watch_fst` proves that observing the machine leaves its unpriced
  execution unchanged after any fixed number of steps.

**Trust boundary.** Connecting the control model to the entire parsed
calculator is an empirical check. Each probe splices only the question
and the classifier body into the pinned example. It checks the isolated
function trees against the proved trees. It then compiles and runs each
whole program, first with the regular meter, then again tracing the
primitive comparisons. Only this classifier uses `less` in the pinned
source. The watcher reads its two operands before the machine step and
the result after. Every comparison triple and its order must match the
model, including both tests when a code point passes the lower guard.
The original, conditional proposal and independently certified lower-first
replacement must all pass this trace check. The ordinary meter and traced
replay must return identical text for each program.

The alphabet proof would also hold for a cursor that asked about every
input character, including the opening parenthesis. It cannot establish
that the cursor follows the actual parser. Run `./lab.sh caller` and
inspect `negativeControls`. On `(1)` we insert a fictitious call on
`(` into the predicted events. On `1:2` we leave every call in place
and change just the predicted answer on `:`. Each control runs the same
conditional proposal twice. The ordinary prediction must pass, then the
changed one must fail with exactly the expected comparison mismatch.
An unrelated execution failure fails the experiment.

The CLI accepts up to 64 printable ASCII characters excluding double
quote and backslash for safe insertion into the example's literal. The
model theorems concern lists of natural code points of arbitrary length.
An unrestricted-text guarantee already fails on the short ASCII witness
`1:2`. The probe reports that failure without granting the proposal
an all-input certificate.

## Would we use the specialization?

| Question | Original fuel | Conditional proposal | Certified lower-first |
| --- | ---: | ---: | ---: |
| `10/2+9` | 2,574 | 2,474 | 2,474 |
| Bundled expression | 7,597 | 7,372 | 7,372 |
| `1 :2` | 1,223 | 1,198 | 1,198 |
| `0*1:` | 1,739 | 1,594 | 1,664 |
| `1:2` | 1,203 | 1,583 | 1,153 |

These are per-execution charges on the modeled machine. They exclude
the second, diagnostic replay and host work. The tempting advantage on
`0*1:` appears exactly where the premise fails. The certified replacement
already achieves the savings on the valid examples. Keep it. The narrower
theorem remains useful as a way to test a caller's obligations.

The next question is whether a different specialization offers enough
extra savings on *reachable* calls to justify establishing and maintaining
a narrower contract.
