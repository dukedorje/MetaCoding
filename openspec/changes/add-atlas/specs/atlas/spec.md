## ADDED Requirements

### Requirement: Three kinds of entry
The atlas SHALL hold machines, structures and edges as separate entries,
each with a stable id. An edge SHALL name its kind as one of `fits`,
`isomorphic`, `projection`, `embedding`, `extends` or `agrees-on-tests`,
and SHALL name the entries it joins.

#### Scenario: An edge names a machine that is not in the atlas
- GIVEN an edge whose `from` is an id with no entry
- WHEN the checker runs
- THEN that edge's status is `incomplete` and the missing id is named

### Requirement: A machine states its anchor
A machine entry SHALL list state, start, steps, reads and what was left
out. It SHALL either carry an anchor (source location, commit and the
trace command on which the lists and the running code agreed) or be
reported as `model-only`. An edge that touches a `model-only` machine
SHALL report `model-only` and SHALL NOT report `checked`.

#### Scenario: Both sides were written as the specification
- GIVEN the phase machine and the bit-pair machine, neither with an anchor
- AND an isomorphic edge between them whose proofs all pass
- WHEN the checker runs
- THEN the edge's status is `model-only`

### Requirement: An edge's kind is bounded by its evidence
For each kind the checker SHALL require the evidence below and SHALL
report `incomplete`, naming what is missing, when any of it is absent.

| Kind | Required |
| --- | --- |
| `isomorphic` | Start obligation, one commuting obligation for every step of the source machine, one obligation for every read, both round trips |
| `projection` | Start, every step, every read of the shadow, a merged pair and the continuation that separates it |
| `embedding` | Start, every step, every read of the part, one round trip, a state of the whole that is not reached |
| `fits` | One proof for every law of the structure |
| `extends` | One proof that each law of the weaker structure follows |
| `agrees-on-tests` | The test command and its counts, and no crossing results |

#### Scenario: An isomorphic edge omits one step
- GIVEN a source machine with steps `tick` and `reset`
- AND an isomorphic edge that carries a commuting obligation for `tick` only
- WHEN the checker runs
- THEN the edge's status is `incomplete` and `reset` is named

#### Scenario: A projection carries no merged pair
- GIVEN a projection edge with every obligation and no merged pair
- WHEN the checker runs
- THEN the edge's status is `incomplete`

### Requirement: A mapping is shown to be able to fail
Every `isomorphic`, `projection` and `embedding` edge SHALL name a
mutant of its mapping and the evidence that the mutant was rejected. A
refuted mapping SHALL be kept as an entry with status `refuted` and the
witness that refuted it.

#### Scenario: The swapped bit weights
- GIVEN an entry for the swapped-weight mapping from phases to bit pairs
- AND the witness `wrong_translation_fails`
- WHEN the checker runs
- THEN the entry's status is `refuted` and it appears in the report

### Requirement: An entry goes stale when what it cites changes
Every reference to a proof, a mapping or anchored source SHALL record
the git blob of the file it cites. When the current blob differs the
checker SHALL report `stale` for that entry and for every edge that
depends on it.

#### Scenario: The cited Lean file is edited
- GIVEN an edge whose commuting obligation cites `Phase.lean` at a recorded blob
- WHEN `Phase.lean` changes and the checker runs
- THEN the edge's status is `stale`

### Requirement: Status is a named tag
The checker SHALL report exactly one of `checked`, `model-only`,
`stale`, `incomplete` or `refuted` for every entry, and SHALL exit
non-zero when any entry is `incomplete` or `stale`. It SHALL NOT reduce
the report to a single pass or fail.

#### Scenario: A clean seed
- GIVEN the seed atlas with no stale or incomplete entry
- WHEN the checker runs
- THEN it exits zero and prints a count for each of the five tags

### Requirement: Costs are derived
An edge SHALL cite the line spans of its mapping, of each crossing
result and of the direct proof it was priced against. The checker SHALL
compute every line count from those spans. An entry SHALL NOT store a
count.

#### Scenario: A hand-written count
- GIVEN an edge entry with a `lines` field written by hand
- WHEN the checker runs
- THEN the entry is rejected by the schema

### Requirement: Replay reruns the cited proofs
The replay command SHALL run each entry's proofs with the checker and
version the entry pins, SHALL confirm that every cited declaration is
admitted and every cited mutant is rejected, and SHALL report by name
any that is not.

#### Scenario: A mutant that now passes
- GIVEN an edge whose mutant is admitted by the pinned checker
- WHEN replay runs
- THEN the edge is reported with the mutant's name and replay exits non-zero
