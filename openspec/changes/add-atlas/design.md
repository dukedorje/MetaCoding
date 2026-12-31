# Design: add-atlas

Revised 2026-12-31 after the [format spike](../../../docs/spikes/atlas-format/finding.md)
and the [first advise](reviews/2026-12-31-advise.md).

## Layout

```
research/atlas/
  machines/<id>.json
  structures/<id>.json
  edges/<id>.json
  sources.json    the proof files, each with its checker and pin
  replay.json     written by replay.ts only
  lib.ts          loading, citation lookup, digests, the status rules
  check.ts        static report, needs only the repository
  replay.ts       reruns proofs and mutants with pinned checkers
```

One file per entry, so two people adding entries do not edit the same
file. JSON, read by Bun. Unknown keys are refused, so an entry cannot
carry a field the checker does not test.

## A citation

A citation is `{ "file", "name" }`. The checker finds the declaration
by name and takes its span as the lines from the declaration line to
the line before the next blank line. Line counts come from those spans.
A name that is not found makes the entry `incomplete`.

Lean and AnTT sources are separate transcriptions of a machine. Each
gets its own machine entries and its own edge.

## Entries

**Machine.** `caller` (prose), `state`, `start`, `steps`, `reads` (each
a citation to its definition, steps and reads keyed by name),
`left_out` (prose list, required), `results` (named citations to things
proved about this machine) and `anchor` (absent, or a source file, a
trace command and the committed record of its output).

**Structure.** `steps` (names), `laws` (name and statement) and
`results` (citations to things proved from the laws alone).

**Edge.** `kind`, `from`, `to` and the evidence its kind requires.

| Kind | Required evidence |
| --- | --- |
| `isomorphic` | `mapping`, `inverse`, `start`, an obligation for every source step and every source read, every target step and read reached, both round trips, at least one mutant |
| `projection` | `mapping`, `start`, an obligation for every source step, every shadow step reached, an obligation onto every shadow read, `covers`, a merged pair, at least one mutant |
| `embedding` | `mapping`, `start`, an obligation for every step and read of the part, the round trip through the whole, an unreached state of the whole, at least one mutant |
| `fits` | every structure step bound to a machine step or to start, at least one proof for every law |
| `extends` | each law of the weaker structure is a law of the stronger by the same name, or has a proof |
| `agrees-on-tests` | a test command and the committed record of its output. No crossing results. |

An obligation is `{ "to", "proof" }`. In a projection a source step may
map to `unchanged`, with a proof that the mapping ignores it.

`covers` is a proof that the mapping reaches every shadow state. A
merged pair is two citations. `same_shadow` proves two source states
share a shadow. `told_apart` names the observer and cites the proof
that it differs on the two states. The observer is a source read with
no obligation onto the shadow, or the word `state`. A read the shadow
keeps cannot be the observer. If a kept read separates two states with
one shadow, the mapping is not a projection and the entry belongs in
the refuted form below.

An isomorphic edge may add `as_equality`, citations showing the mapping
used as an equality in a checker that allows it. Other kinds may not.

Edges may add `crossed` (results carried over, each with its proof) and
`priced_against` (the direct proofs they were compared with).

**Refuted entries.** An edge with a `refuted` block claims the mapping
is not of that kind. It gives the failing obligation and a witness. A
witness is a declaration that must be admitted, or a project that must
be rejected with a stated message. A refuted entry needs no further
obligations and may not list mutants. A second refuted form has `view`
in place of `to` and `mapping`. It says that one read of the source is
not enough state to carry one of its steps. The `due` read of the phase
machine is the example.

A mutant is the id of a refuted edge between the same two machines.

## Replay record

`replay.ts` writes one record per entry to `replay.json`. Nothing else
writes that file. A record holds

- the digest of the entry's closure: the entry and every entry it
  names, including its mutants and their machines,
- the git blob of every file cited anywhere in that closure,
- the checker and pin used for each file,
- each expected outcome by name, admitted or rejected, and what was
  seen,
- the result, `pass` or `fail`.

`check.ts` computes the closure digest and the blobs again and compares.
Changing an obligation, a mutant or a cited file therefore makes the
old record useless, even if the proof file is untouched.

Replay tells three things apart for a project that should be rejected.
Rejected with the stated message is the expected outcome. Rejected
with some other message is a failure. A missing checker is reported as
`tool-missing` and writes no record.

## Status

Eight tags. `check.ts` exits non-zero when any entry is `incomplete`,
`stale`, `unreplayed` or `replay-failed`.

| Tag | Meaning |
| --- | --- |
| `incomplete` | The entry breaks the schema, names something missing, lacks evidence its kind requires, or depends on an incomplete entry |
| `declared` | A structure, or an edge between structures, that cites nothing. It is vocabulary. |
| `unreplayed` | No replay record |
| `stale` | A record exists and its digest or a blob no longer matches |
| `replay-failed` | A matching record whose result is `fail` |
| `refuted` | A refuted entry with a matching passing record |
| `model-only` | A matching passing record, and a machine in the closure has no anchor |
| `checked` | A matching passing record, and every machine in the closure has an anchor |

## Order of checks, and what holds on each path

Every entry goes through the same order.

1. Schema.
2. Names resolve: entry ids, files, declarations.
3. Evidence required by the kind.
4. Dependencies: an entry takes the most urgent of its own status and
   the statuses of the entries it names. The order of urgency is
   `incomplete`, `replay-failed`, `stale`, `unreplayed`.
5. Nothing cited: `declared`.
6. Replay record: absent, mismatched, failed, or matching and passed.
7. Refuted block, then anchor.

| Outcome | 1 to 3 | Cites something | Record | Record matches | Result | Refuted block | Every machine anchored |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `incomplete` | fails | | | | | | |
| `declared` | hold | no | | | | | |
| `unreplayed` | hold | yes | absent | | | | |
| `stale` | hold | yes | present | no | | | |
| `replay-failed` | hold | yes | present | yes | fail | | |
| `refuted` | hold | yes | present | yes | pass | yes | |
| `model-only` | hold | yes | present | yes | pass | no | no |
| `checked` | hold | yes | present | yes | pass | no | yes |

Freshness comes before `refuted`, `model-only` and `checked` on every
path. A refuted entry whose mapping or witness file changed reports
`stale`, and so does every edge that names it as a mutant, because the
mutant is in that edge's closure.

## How would I fake this?

- **Cite a lemma that says something else.** The checker finds a name
  and replay sees it admitted. Neither reads the statement. The mutant
  narrows this and does not close it. A fresh reader of each new edge
  is still required.
- **Leave a step out of the machine.** A mapping then need not commute
  with it. The left-out list and the anchor are the defense, and both
  are written by the same person. Known limit.
- **Name an unrelated refuted mapping as the mutant.** The checker
  requires the same two machines and cannot tell whether the mutant
  differs in one detail. Known limit.
- **Edit `replay.json` by hand.** The record is bound to digests and
  blobs, which catches ordinary and accidental edits. It does not stop
  someone who forges the whole record. That shows in the git history.
- **Call a projection isomorphic.** Refused: the second round trip
  cannot be supplied.
- **Call a merging map that misses shadow states a projection.**
  Refused: `covers` is required.
- **Keep a status after the code moved.** Refused by blobs.

## Found while seeding

- A projection's read obligation does not say whether the shadow keeps
  a source read exactly or computes a coarser one from it. In
  `rank-to-raw` the rank fold's one read is its whole state, and the
  shadow's read is coarser. The pair is recorded as told apart by
  `state`. Naming the read would be reported as a refutation, which
  would be wrong there. Tracked as a follow-up.
- A structure, or an edge between structures, that cites a proof has no
  machine in its closure and reports `checked`. That is intended: a
  result proved from laws alone is about no code.
- The seed gained one proved projection, `rank-to-raw`, from short
  lemmas added to `Compare.lean`. The proposal said no new research;
  these lemmas give `collapse_confuses` a home and let the projection
  rules run on a real entry.

## Verified by the spike

H1 was tested and found false as stated. The ten changes it forced are
in the spike finding and are applied above.

## Decisions taken, open to reversal

- The atlas lives in `research/atlas/`. Living Library routes link to
  entries.
- `model-only` is reported and blocks nothing.
- The seed is smaller than proposed. History to summary and register
  to displayed value are deferred, for the reasons in row 10 of the
  spike finding.
