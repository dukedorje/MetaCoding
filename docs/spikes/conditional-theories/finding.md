---
spike_id: conditional-theories
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 19
version-pinned: leanprover/lean4:v4.35.0
verdict: go
---

# Which requirements actually make a rewrite valid?

Two registers receive the same event twice. They show the same value.
One reports that the second write was accepted, the other that it was
ignored. Can a caller replace one with the other?

The answer depends on what the caller reads. This experiment searches for
the condition that makes two results agree, then asks Lean to check **both
directions**. That second direction matters. Requiring all ranks to be
unique would exclude legitimate replays and could hide a useful optimization.

## Claim tested

A small explorer can discover helper equations, generalize a stalled
induction and infer conditional requirements. An AI can suggest what to try
first. A proposed equation earns a universal claim only after a separate Lean
file containing the definitions, statement and proof checks.

## Replay

From the repository root with Bun and elan available, run

```sh
bash docs/spikes/conditional-theories/repro-command.sh
bash docs/spikes/conditional-theories/test.sh
```

The first command prints a private scratch path. Open `max.lean` there to
see the generalized induction, `Characterization.lean` and `Order.lean` for
the two generic results, and `Traces.lean` for the conditional theorems.
The runner pins Lean 4.35.0. Elan may download it on first use. The tests
repeat the search with bad guidance and try to invalidate its conclusions.
[Saved output](evidence.log) includes both runs. No model call is required.

## Three observations of one operation

[The adapter](oracle.ts) runs the existing TypeScript `LwwRegister` and a
challenger that replaces the winner on equality. It fixes the logical
counter and replica, so comparing clocks reduces to comparing physical ranks.
Each of the old and new events has a rank and a payload in `{0,1,2}`.
[The explorer](Guards.lean) checks all 81 rows against both Lean transition
models before doing any search.

The grammar contains 578 predicates over **inputs**. It includes constants,
24 comparisons, and conjunctions or disjunctions of two different comparisons.
After a failed predicate, keep its distinguishing input and try that input
first on the next candidate. Search also chooses a relation between the two
states that makes induction work.

Lean proves the following for any initial event shared by the two machines
and every finite sequence of subsequent writes with natural ranks and
payloads. Each condition is necessary and sufficient for the entire sequence
of the indicated observations to agree.

| What the caller reads after each write | What must hold at every write | Relation used in the proof |
|---|---|---|
| Winning rank | Always agrees | Equal ranks |
| Winning payload | Incoming rank differs from the current winning rank, or their payloads match | Equal states |
| Whether the write won | Incoming rank differs from the current winning rank | Equal ranks |

The guard compares against the **current winner**. With `(2,7)` already
stored, writes `(1,4)` and `(1,9)` conflict with one another but both lose.
Conversely, from `(1,7)`, writes `(1,9)` then `(2,4)` give payload traces
`[7,4]` and `[9,4]`. A final read alone misses the conflict.
[Lean checks these cases](TraceExamples.lean). Conflicting payloads at an
identical full timestamp violate the existing kernel convention. An exact
duplicate with the same payload can still distinguish the acceptance flags.

The supplied [induction rule](Model.lean) requires the proposed state
relation to hold initially. It then checks that observation agreement is
equivalent to the predicate, and that an allowed step preserves the relation.
The generator supplies the predicate and relation. Lean checks these
obligations over all natural inputs. The TypeScript bridge remains 81 tests.

## Recovering an induction hypothesis

[The previous proof](../compare-lean/src/Compare.lean) supplied the missing
lemma. This run extracts just four definitions. A direct induction using
the discovered algebraic laws stalls because its induction hypothesis starts
at empty, while the next recursive call starts with an accumulated value.

[The search](Folds.lean) groups 32 expressions by their values under 64
assignments. It finds unit, commutativity, associativity and idempotence
equations for optional maximum. It tries 12 ways to summarize a fold from
an arbitrary seed, across four seeds and 40 histories. Two fit. The first
gives this helper, which Lean proves by induction.

```lean
xs.foldl observe s = join s (batch xs)
```

Specializing to the empty seed solves the original problem. The same search
and proof procedure works with addition. Idempotence disappears. With
truncated subtraction it finds `[0,1]` and Lean verifies the disagreement.
This is a small port of [HipSpec's theory exploration idea](https://research.chalmers.se/en/publication/175485).
The expression grammar, decision to generalize the seed and proof procedures
are supplied. The explorer does not read HipSpec output or import old theorems.

## From properties to requirements

**One type with a two-sided identity.** Which of the discovered maximum laws
does comparing the folds actually require? [The first search](Requirements.lean)
tries every operation on three elements with a fixed two-sided identity.
Nine of 81 tables agree on every list up to length three. Four subsets of
the five laws classify these tables exactly, since the unit laws already
hold by construction. The smallest consists of associativity and commutativity.

Lean then proves an equivalence for arbitrary types with that identity.
Starting at the identity, processing every list in forward and reverse
order gives the same final state **if and only if** the operation is
associative and commutative. The reverse traversal passes the accumulator
as the first operand, just like the forward traversal. This detail
distinguishes reversal from merely changing parentheses.

**Different state and event types.** An AI-suggested reframing removed the
assumption that two inputs must combine into another input. For a pure update
`step : S → E → S`, what matters about two events? [The second search](Actions.lean)
enumerates all 729 transitions on three states and two events. Of these, 141
agree under reversal from every state on words through length four. Exactly
one of 105 equations between words through length three classified them.

```text
step (step s x) y = step (step s y) x
```

Lean proves this local swap law for every state and event pair is equivalent
to reversal invariance of the final state for all finite lists from **every**
start. The proof template tests a two-event history for necessity and moves
one event across the rest by induction for sufficiency.

That quantifier matters. [A checked example](Examples.lean) has an absorbing
initial state and order-sensitive updates elsewhere. Another shows why the
interpretation of subtraction matters. Repeated truncated subtraction from
a supplied natural seed is order independent. Taking the first event as
the initial value changes that conclusion. A further proof reuses the local
swap law to show equality under **every permutation** for any update that
passes the all-starts reversal theorem. Lean checks this for truncated
subtraction from a supplied balance. Intermediate balances may differ.

## What AI guidance bought

An independent Grok 4.7 high consultation received [the brief](brief.md)
and the 81 anonymous rows. Its [four-line reply](guide.txt) proposes two
comparisons and one predicate per observation. The first line alone is the
feature experiment. The last three lines are a separate experiment that
puts each full guess first. All modes enumerate the same grammar.

| Order | Rank | Payload | Accepted |
|---|---:|---:|---:|
| Plain enumeration | 1 | 257 | 8 |
| Prefer comparisons between corresponding fields | 1 | 29 | 4 |
| Prefer expressions using the two suggested comparisons | 1 | 5 | 3 |
| Try the complete suggestion first | 1 | 1 | 1 |

Cells count candidates visited through the first exact finite match. One
informed guess on this small table can solve the problem directly. These
counts exclude model inference, grammar construction, hypothesis checking
costs and Lean time. They establish neither a speedup nor a general advantage
over deterministic heuristics. The feature hints were extracted from the
same reply as the full guesses. There was no blinded test on another task.

Try a different adviser without granting it proof or execution privileges.

```sh
cd docs/spikes/conditional-theories
bash repro-command.sh --brief
bash repro-command.sh --guide poor-guide.txt
```

Give the first output to a person or model and save four lines in the format
shown in the brief. Pass that file with `--guide`. Only known grammar names
are accepted. Bad guesses produce witnesses. The [poor guide](poor-guide.txt)
even makes the feature search longer. It produces byte-identical proofs
in this experiment. An unproved candidate remains unresolved. Failure of
a tactic alone never establishes a counterexample.

## Verdict

**Go for further experiments.** Keep a deterministic search and checker.
Let a model propose priorities and alternative interpretations. The latter
still required writing a second grammar and proof procedure. This is a
research harness for these families, with no general source translation,
automated proof strategy synthesis, runtime speed claim or production rewrite.
The Lean checks report their axioms, including standard `propext`,
`Classical.choice` and `Quot.sound`. The next useful comparison freezes the
grammar and measures decisions and total effort on an unseen operation.
