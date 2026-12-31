## ADDED Requirements

### Requirement: Three kinds of entry
The atlas SHALL hold machines, structures and edges as separate entries,
each with a stable id. An edge SHALL name its kind as one of `fits`,
`isomorphic`, `projection`, `embedding`, `extends` or `agrees-on-tests`,
and SHALL name the entries it joins. An entry SHALL NOT carry a field
the checker does not know. A name taken from an entry SHALL be matched
only against names the atlas itself holds.

#### Scenario: An edge names a machine that is not in the atlas
- GIVEN an edge whose `from` is an id with no entry
- WHEN the checker runs
- THEN that edge's status is `incomplete` and the missing id is named

#### Scenario: An entry carries an unknown field
- GIVEN an edge entry with a `lines` field written by hand
- WHEN the checker runs
- THEN that edge's status is `incomplete` and `lines` is named

#### Scenario: A kind that is a property of every object
- GIVEN an edge whose `kind` is `constructor`
- WHEN the checker runs
- THEN that edge's status is `incomplete`

### Requirement: A citation names a declaration
A citation SHALL be a file and a declaration name. The checker SHALL
locate the declaration, and SHALL report `incomplete` when the file or
the name is not found. Text inside a comment SHALL NOT count as a
declaration. A Lean name SHALL be the full name, namespaces included.
A file checked by AnTT SHALL lie inside the project it is assigned to.
A cited path SHALL be written one way only, with no `.` or `..` part
and no `#`, and a cited name SHALL NOT be empty. A cited file SHALL be
UTF-8 text. Line counts SHALL be computed from the located
declarations. An entry SHALL have no field for a count or a line
number.

Each cited file's entry in `sources.json` names what replay runs. A
pin SHALL be a commit id, a Lean toolchain SHALL be a Lean release, and
a checker the atlas does not know SHALL make the citing entry
`incomplete`.

#### Scenario: A cited lemma was renamed
- GIVEN an edge citing `tick_comm` in a file that no longer declares it
- WHEN the checker runs
- THEN the edge's status is `incomplete` and `tick_comm` is named

#### Scenario: The name appears only in a comment
- GIVEN an entry citing a name that the file mentions only inside a comment
- WHEN the checker runs
- THEN the entry's status is `incomplete`

#### Scenario: A second spelling of a cited path
- GIVEN a refuted edge whose mapping cites `src/../src/Phase.lean`
- WHEN the checker runs
- THEN the entry's status is `incomplete`

#### Scenario: A pin that is a path
- GIVEN an entry citing a file whose pin in `sources.json` is `../../elsewhere`
- WHEN the checker runs
- THEN the entry's status is `incomplete` and replay runs nothing for it

### Requirement: A machine states its anchor
A machine entry SHALL describe its state in words, SHALL cite its
start, every step and every read, and SHALL carry a list of what was
left out. An empty list is a claim that nothing was. It SHALL either carry an anchor
(a source file, a trace command and the committed record of its output)
or have none. An anchor's record SHALL be non-empty and SHALL NOT be
the source file. An entry whose closure contains a machine with no
anchor SHALL NOT report `checked`. The words `state`, `unchanged` and
`start` SHALL NOT name a read or a step of a machine.

#### Scenario: Both sides were written as the specification
- GIVEN the phase machine and the bit-pair machine, neither with an anchor
- AND an isomorphic edge between them with a matching passing replay record
- WHEN the checker runs
- THEN the edge's status is `model-only`

#### Scenario: An anchor that observed nothing
- GIVEN a machine whose anchor names an empty record
- WHEN the checker runs
- THEN the machine's status is `incomplete`

### Requirement: An edge's kind is bounded by its evidence
For each kind the checker SHALL require the evidence below and SHALL
report `incomplete`, naming what is missing, when any of it is absent.

| Kind | Required |
| --- | --- |
| `isomorphic` | Mapping, inverse, start obligation, an obligation for every source step and every source read, every target step and read reached, both round trips, a mutant |
| `projection` | Mapping, start obligation, an obligation for every source step, every shadow step reached, an obligation onto every shadow read, proof that every shadow state is reached, a merged pair, a mutant |
| `embedding` | Mapping, start obligation, an obligation for every step and read of the part, the round trip through the whole, an unreached state of the whole, a mutant |
| `fits` | Every structure step bound, at least one proof for every law of the structure |
| `extends` | Each law of the weaker structure is a law of the stronger by name with the same statement, or has a proof. No proof of a law the weaker structure lacks. |
| `agrees-on-tests` | A test command and the committed record of its output, and no crossing results |

#### Scenario: An isomorphic edge omits one step
- GIVEN a source machine with steps `tick` and `reset`
- AND an isomorphic edge that carries an obligation for `tick` only
- WHEN the checker runs
- THEN the edge's status is `incomplete` and `reset` is named

#### Scenario: A merging map that misses a shadow state
- GIVEN a projection edge with every obligation and a merged pair
- AND no proof that every shadow state is reached
- WHEN the checker runs
- THEN the edge's status is `incomplete` and `covers` is named

#### Scenario: An equality cited from a checker that has none
- GIVEN an isomorphic edge whose `as_equality` cites a Lean file
- WHEN the checker runs
- THEN the edge's status is `incomplete`

### Requirement: A merged pair is told apart outside the shadow
A projection's merged pair SHALL cite a proof that two source states
share a shadow, and SHALL name what tells them apart. That observer
SHALL be a source read with no obligation onto the shadow, or the
source state itself. An edge whose merged pair is told apart by a read
the shadow keeps SHALL be `incomplete`.

#### Scenario: A valid projection whose hidden state never shows in the shadow
- GIVEN a projection edge whose merged pair is told apart by a source read the shadow does not keep
- AND every other required evidence
- WHEN the checker runs
- THEN the edge is not `incomplete`

#### Scenario: The observer is a kept read
- GIVEN a projection edge whose merged pair names a read that has an obligation onto the shadow
- WHEN the checker runs
- THEN the edge's status is `incomplete` and the read is named

### Requirement: A mapping is shown to be able to fail
Every `isomorphic`, `projection` and `embedding` edge SHALL name at
least one mutant. A mutant SHALL be a refuted edge between the same two
machines, of the same kind as the edge, with a different mapping. A
refuted entry SHALL give the obligation that fails and a witness, which
is a declaration that must be admitted or a project that must be
rejected with a stated message. The obligation SHALL be one that a
mapping of that kind carries. One mapping SHALL NOT be recorded as
holding and as refuted for the same kind between the same machines. A
refuted entry SHALL be kept and reported.

#### Scenario: The swapped bit weights
- GIVEN a refuted edge for the swapped-weight mapping from phases to bit pairs
- AND the witness `wrong_translation_fails` with a matching passing replay record
- WHEN the checker runs
- THEN the entry's status is `refuted` and it appears in the report

#### Scenario: A read that is not enough state
- GIVEN a refuted entry naming the `due` read of the phase machine as a view and `tick` as the step it cannot carry
- AND the witness `due_separates_after_two` with a matching passing replay record
- WHEN the checker runs
- THEN the entry's status is `refuted`

#### Scenario: The mutant is the edge's own mapping
- GIVEN an isomorphic edge whose only mutant cites the same mapping as the edge
- WHEN the checker runs
- THEN the edge's status is `incomplete`

#### Scenario: A projection refuted at a round trip
- GIVEN a refuted projection whose failing obligation is a round trip
- WHEN the checker runs
- THEN the entry's status is `incomplete`, because a projection carries no round trip

### Requirement: Checked means replayed and unchanged
The replay command SHALL write one record per entry holding the digest
of the entry's closure, the git blob of every file replay read for
that closure, the checker and pin per file, each expected outcome by
name with what was seen, and a result. For a file checked by AnTT the
files replay read are its whole project. An expected outcome that was
not observed SHALL make the result `fail`. The closure of an entry is
the entry and every entry it names, including mutants and their
machines. The
checker SHALL report `unreplayed` when an entry that cites something
has no record, `stale` when the record's digest or any blob differs
from the current one, and `replay-failed` when a matching record's
result is `fail`. It SHALL report `refuted`, `model-only` or `checked`
only on a matching record whose result is `pass`.

#### Scenario: Same entry, with and without a replay record
- GIVEN two copies of an anchored edge with identical content
- AND a matching passing record for the first only
- WHEN the checker runs
- THEN the first is `checked` and the second is `unreplayed`

#### Scenario: An obligation is repointed after replay
- GIVEN an edge with a matching passing record
- WHEN one of its obligations is changed to cite a different declaration in the same file
- THEN the edge's status is `stale`

#### Scenario: The cited file is edited
- GIVEN an edge with a matching passing record
- WHEN a file it cites changes
- THEN the edge's status is `stale`

#### Scenario: A refuted mapping's witness file changes
- GIVEN a refuted edge with a matching passing record, named as the mutant of an isomorphic edge
- WHEN the witness file changes
- THEN the refuted edge is `stale` and the isomorphic edge is `stale`

#### Scenario: A sibling module of a cited AnTT file is edited
- GIVEN an entry citing one file of an AnTT project, with a matching passing record
- WHEN another file of that project changes
- THEN the entry's status is `stale`

### Requirement: Replay separates a rejection from a broken run
For a project that must be rejected, replay SHALL record a pass only
when the checker ran, exited with a rejection and printed the stated
message. A rejection with another message SHALL be recorded as a
failure. A missing checker SHALL be reported as `tool-missing` and
SHALL write no record.

For a Lean declaration that must be admitted, replay SHALL NOT read
anything the cited file prints. It SHALL compile the file, replay the
file's declarations through the kernel, and ask a separate program
about each name. A name SHALL be admitted only when it is a theorem,
definition or type declared in the cited file, is not unsafe, and rests
on no axiom outside `propext`, `Quot.sound` and `Classical.choice` as
the core library declares them. An axiom of one of those names declared
anywhere else SHALL NOT count.

For a name in a file checked by AnTT, replay SHALL admit it only when
the checker's verdict on the whole project is accepted, with no axiom,
no hole and nothing taken on trust, and the cited file's own module
declares the name.

For a command, replay SHALL compare its output with the record byte for
byte and SHALL record a non-zero exit as a failure. A command that is a
bare tool name and is not installed SHALL be reported as `tool-missing`.
A command that is a path to a script that is not there SHALL be a
failure.

#### Scenario: A mutant that now passes
- GIVEN a refuted edge whose project is admitted by the pinned checker
- WHEN replay runs
- THEN the record's result is `fail`, the project is named and replay exits non-zero

#### Scenario: The checker is not installed
- GIVEN an entry citing a file whose checker is missing
- WHEN replay runs
- THEN the entry is reported `tool-missing` and its record is left as it was

#### Scenario: A file that answers for the checker
- GIVEN a Lean file holding `theorem cheat : False := sorry`
- AND text in that file that redefines the command replay would use to ask about axioms, or prints the answer itself
- WHEN replay runs on an entry citing `cheat`
- THEN the record's result is `fail` and `sorryAx` is named

#### Scenario: A proof the kernel never checked
- GIVEN a Lean file that switches the kernel check off and proves `False`
- WHEN replay runs on an entry citing any name in that file
- THEN the record's result is `fail`

#### Scenario: A file's own axiom named propext
- GIVEN a Lean file that declares `axiom propext : False` of its own and proves `False` from it
- WHEN replay runs on an entry citing that proof
- THEN the record's result is `fail`

#### Scenario: An axiom in an AnTT project
- GIVEN an AnTT project in which one module declares an axiom
- AND a second module whose proof rests on it
- WHEN replay runs on an entry citing any name in the second module
- THEN the record's result is `fail`

#### Scenario: An AnTT name that is only written in a comment
- GIVEN an AnTT file that is admitted and mentions `cheat` only inside a comment
- WHEN replay runs on an entry citing `cheat`
- THEN the record's result is `fail`

#### Scenario: The trace script was deleted
- GIVEN a machine anchored to `./t/trace.sh` with a passing record
- WHEN the script is removed and replay runs
- THEN the record's result is `fail`

#### Scenario: The same claim over the right mapping
- GIVEN the seed's rejected AnTT project with its swapped weights put right
- WHEN replay runs
- THEN the project is admitted and the refuted entry's result is `fail`

### Requirement: Status is a named tag
The checker SHALL report exactly one of `incomplete`, `declared`,
`unreplayed`, `stale`, `replay-failed`, `refuted`, `model-only` or
`checked` for every entry. It SHALL exit non-zero when any entry is
`incomplete`, `unreplayed`, `stale` or `replay-failed`. It SHALL NOT
reduce the report to a single pass or fail. An entry that names another
entry SHALL take the more urgent of its own status and that entry's, in
the order `incomplete`, `replay-failed`, `stale`, `unreplayed`.

#### Scenario: A clean seed
- GIVEN the seed atlas after a passing replay
- WHEN the checker runs
- THEN it exits zero and prints a count for each tag
