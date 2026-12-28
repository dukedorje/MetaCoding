# Logbook · When can I skip a write that changes nothing?

[Route 02](register.md) · [Spellbook](../research/spellbook.md) · [Measured results](../../research/reflect/overlap.txt)

## 28 December 2026 · Follow the repeated value

Duke asked whether shared information could obscure the observations
that distinguish domains. We looked at the last-writer-wins register
already in MetaCoding. A writer returns a decision and a reader
sees a value. How much does each tell us about the next decision?

We chose a fixed next write and deliberately changed the middle write.
The input histories are constructed. The responses come from the
actual TypeScript kernel. The counts describe these cases, with one
vote each. We planned the challenges before the run. This was an
illustration with known implementation details, not a blind study
of production traffic.

From the repository root with Bun and the [Reflect prerequisites](../../research/reflect/README.md#try-it),
try

```sh
cd research/reflect
bun register.ts base | ./lab.sh overlap
bun register.ts challenge | ./lab.sh overlap
bun register.ts physical | ./lab.sh overlap
bun register.ts clock | ./lab.sh overlap
bun register.ts clock-check | ./lab.sh overlap
./lab.sh overlap-test | diff -u overlap.txt -
```

The context says whether the middle payload repeats A. The left
observation is the visible value after that delivery. The right
observation varies. The question stays fixed throughout.

| Run | Right observation | Cases | Pairs agreeing on all three fields | Unresolved bits about the next decision |
| --- | --- | ---: | ---: | ---: |
| `base` | Middle write accepted | 4 | 0 | 0 |
| `challenge` | Middle write accepted | 12 | 20 | 0.809125 |
| `physical` | Physical time of winner | 12 | 6 | 0.459148 |
| `clock` | Full winning clock | 12 | 0 | 0 |

The first and last rows look equally good by entropy. Neither sample
had a collision on the complete key. The first hypothesis broke on a
new input. The last has a separate justification in the register's
implementation. With a current winner, the return value of `set` is
determined by comparing its clock with the incoming one.

## A reader asks how a row ID would score

Fable pointed out that a unique row identifier would also get zero
unresolved bits. We added a fifth run after reviewing the four above.
`clock-check` adds a second stale delivery at 7 in each context. Like
the one at 5, it leaves the winning clock at 10. Across the 14 rows,
two pairs now share the full key and agree on the answer. The row ID
control still has no matching pairs. The checker labels that distinction
explicitly. Even the new matches test only two stale deliveries.

Notice that all three 12-row runs give the same shared information
within context, about 0.325 bits. In this setup the context and any
one of the three right observations already determine the visible value.
The right observations differ in what they tell us about the *next*
write. That is why a decision belongs in the experiment.

## What the join would invent

In the four-case study, keep the context and visible value in one
table, and the context and acceptance in another. Rejoin them on
context alone and four observed triples become six. The two extra
ones claim that a different payload won while A remained visible, or
lost while B became visible. Both contradict this experiment's setup.
Preserve the event pairing or a constraint that reconstructs it.

The [controls](../../research/reflect/overlap_test.py) also try the
converse. All four pairs of two binary flags occur, one much more
frequently than the others. The join reconstructs the set of pairs
exactly. Knowing one flag still tells us something about the other.

The next useful challenge would use a trace from another implementation
with different tie rules, and a second caller that cares about a
notification rather than the winning value. Neither conclusion about
that caller follows from this route.
