# Can a search recover the state it needs?

The [earlier experiment](integration.md) gave the learner a running minimum
and asked when to record a row. This time we gave it a register initialized
to zero. It could overwrite the register at every step. We also withheld
the formula for joining blocks.

Run these commands from this directory after [setting up the lab](README.md#try-it).

```sh
./lab.sh synthesis
./lab.sh synthesize 2 2 -2 +1 -2
```

The second command opens with two units and splits after step two.
The left block ends one unit down. Its lowest balance relative to the
opening was −2 at step one. The right block reports a deficit of two
at its local step one. How should that second report be interpreted
in the context of the first?

The search selected a deficit of three at step three. Opening with two
units exactly covers the earlier withdrawal, then runs short at step three.

## What the learner saw

We supplied a signed running sum, a step counter, and a list of rows.
Each emitted row stores a deficit (the negative of the current sum,
clamped at zero) and a one-based position. Lookup returns the position
of the first deficit greater than the opening balance, or no shortage.
Each block also carries its length and signed total.

Training used just three histories. For each we asked for the first
shortage at opening balances 0 through 4. [Signed replay](https://github.com/WorldTreeNetwork/homoiconic/blob/a637407fcb952b4687aa7c2eaaa257d03fd533d3/kernel/Transform/History.lean)
gave the answers. No desired internal states or rows were supplied.

```text
-2 +1 -1 -1
+2 -1 -3
-1 -1 +2 -1
```

1. **Find an update.** Compare the new sum with the register using one
   of four inequalities. If true, emit a row. In either branch, independently
   choose the old register, new sum or zero for the next register. All
   36 programs were scored on the observations. Of the 18 that fit,
   one retained the fewest rows, five. It emits and stores the new sum
   when that sum is strictly smaller. Otherwise it keeps the old register.
   That is how the running minimum reappeared.
2. **Find a merge.** Keep the left rows and transform the right ones.
   For the local deficit, try the original value, addition or subtraction
   in either order with the left total. For the position, try either
   operand, addition or saturating subtraction in either order with the
   left length. Compare the negated transformed deficit against zero,
   the left total or the negated last left deficit (default zero), using
   one of four inequalities. Emit when true. Add lengths and totals.
   All 240 candidates were scored on all 14 splits of the same histories,
   including empty blocks. Six fit. The unique cheapest retained 24 rows
   across the 14 joined outputs. It subtracts the left total from each
   right deficit, adds the left length to each position and keeps only
   deficits greater than the last left deficit or zero when absent.

Each stage minimizes rows among programs that answer every training
question correctly. Enumeration order would break ties. The report
includes every survivor and its score. The pipeline commits to one
update before searching for a merge. Row count excludes the supplied
fields and says nothing about machine fuel or elapsed time.

## Could more examples teach the running minimum?

**All 18 surviving updates give the right first shortage for every
history and every opening.** We proved this after an independent review
challenged how much the examples could have taught us.

For any opening, until the first shortage the register contains either
zero or a prior running sum that the opening balance covers. When the
first shortage occurs, the new sum must be strictly below the register.
Both downward guards fire. Earlier rows cannot trigger a false answer
because their deficits were covered. Even the update that always resets
the register to zero works. It just records every negative prefix.

In [Synthesis.lean](Synthesis.lean), `fits_iff` checks that the training
set selects exactly the two downward guards with all nine choices of
assignments each. `all_fits_correct` proves the argument for arbitrary
inputs. `uniquely_cheapest` checks the five-row result. Once those 18
candidates survived, **the storage objective alone selected the running
minimum**. No number of additional first-shortage answers on completed
histories could have chosen it. This result depends on the supplied
register choices, row format and lookup rule.

## A distinction invisible to lookup

The first merge that fit training retained 26 rows. It used zero as
its reference even when the left block had a deficit. Split a new
history into the blocks `A = -1`, `B = +1`, `C = -1`.

| Grouping with that first fit | Rows (deficit, step) |
| --- | --- |
| `(A B) C` | (1, 1), (1, 3) |
| `A (B C)` | (1, 1) |

Every opening balance gives the same first shortage under both groupings.
The extra row can never win. A consumer that compares retained tables
for equality can still see the difference. It matters whether we require
an answer to be reproducible or also require its representation to be
stable across different ways of grouping the work.

## What the proofs cover

[The Lean code](Synthesis.lean) checks the actual search result by
reduction in `selection`. The resulting scan gives the established
profile. The merge produces exactly the profile of the concatenation.
`lookup_correct`, `append_law`, `split_lookup` and `grouping` extend those
claims to arbitrary histories, openings and regroupings of reachable
profiles. `fits_training` and `grouping_lost` check the counterexample.

The algorithm search runs in Lean. It uses the existing row format,
lookup and block structure. We designed that vocabulary with prior
knowledge of the solution. The search did recover the register update
and merge expressions within that vocabulary. An open question is
whether we can recover the need for the length and total fields
themselves using only observations of future continuations.
