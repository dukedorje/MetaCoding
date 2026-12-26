# Independent replay of the two frozen successors

**The permutation score passed on both constructed splits. One batch lost 515 probes after development costs.** The revision rule is Python host code. The frozen data cannot emit the next executable policy. This test establishes neither self-revision nor a net gain on new workloads.

Run `sh docs/spikes/reflect-policy/independent/repro-command.sh` from the repository root with Python 3. The script checks the frozen files and holdout by SHA-256, recomputes the evidence in memory and compares every line with [evidence.json](evidence.json). It needs no Git history or sibling repository.

## What was blind

I designed both lists by hand before the builder froze the orders. During design I checked trial scores and chose a pair that illustrates the benefit of recalculating coverage. **The cases were unseen by the builder, but selected by the test designer for this effect.** This is a deterministic fixture for a mechanism, with no estimate of out-of-sample performance. The 28 [holdout masks](holdout.json) are disjoint from the 23 public masks. The compact JSON digest is the one in `policy.py` at `4a9d319fa5ecc1b14b432e0ec0d38bfe814f3a86`. No post-freeze tuning or order selection. These cases are now public.

## Independent checks

The judge pins that commit's exact bytes for `policy.py` and `orders.json`. It independently rebuilds both promotions from public masks, comparing counts, eligible cases, suffix tests and the full orders with the host and frozen output. Each step preserves the prefix, moves the earliest maximum to the next position and preserves the remaining order. Counting all hits promotes 64 on 23 cases and then 16 on 13 misses. Static promotion takes 64 and 32 from the original counts. A separate input `[128,129,130,8,12,16]` promotes 128 then 8. Equal coverage on `[1,2,4]` retains 1 then 2.

Every hit must be the earliest matching bit in that particular order. Sequential search is cross-checked against the minimum position of the mask's set bits and against the builder's cost. A last-position hit and exhaustion both cost eight, with distinct recorded witnesses. Different matching bits are allowed across orders. This would be unsuitable if the identity of the returned bit mattered.

| Cases | Initial | First | Second | Reverse | Static |
| --- | ---: | ---: | ---: | ---: | ---: |
| Training | 104 | 78 | 63 | 75 | 75 |
| Holdout | 85 | 71 | 57 | 63 | 67 |
| Every mask once | 510 | 510 | 510 | 510 | 510 |

The predeclared score requires strict decreases on each split and the second order beating both controls on each. The first loses to both controls. Across all masks each additional probe is reached by half as many cases as the previous one, so every permutation costs 256 + 128 + 64 + 32 + 16 + 8 + 4 + 2. This contrast shows the dependence on the distribution.

The independent gate rejects duplicate, short, foreign-bit, boolean, float and string orders. The frozen host accepts `true` and `1.0` in place of 1 due to Python equality and raises `TypeError` on a mixed string list. All three frozen orders are strict integer permutations. The host alone is insufficient for validating arbitrary submissions.

## Costs in mask–probe tests

| Work | Tests |
| --- | ---: |
| Generation zero coverage | 184 |
| Generation one prefix checks and suffix coverage | 23 + 91 |
| Verify all three training orders once | 245 |
| Optional exhaustive training search over 40,320 orders | 3,267,936 |
| Deploy second order on one holdout batch | 57 |
| Deploy initial order on one holdout batch | 85 |

Development plus one deployment costs 600 versus 85. Even proposal alone exceeds the 28 saved. Charging the optional search as well puts the deficit at 3,268,451. With identical savings every batch and one-time development, the first profitable batch would be 20, or 116,732 including enumeration. These are conditional arithmetic thresholds. Uniform masks never pay back the cost.

These are lower bounds on work. The comparison gives the fixed baseline free setup and charges the new policy one training verification of its lineage. One scoring pass over all five orders costs 395 training, 343 holdout and 2,550 uniform probes. These audit totals overlap the lineage and deployment rows. They are reported separately to avoid double counting. Extra diagnostics, reference checks, repeated runs, code generation, comparisons and elapsed time are outside this unit.
