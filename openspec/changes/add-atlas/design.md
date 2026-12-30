# Design: add-atlas

## Layout

```
research/atlas/
  machines/<id>.json
  structures/<id>.json
  edges/<id>.json
  check.ts        static checks, no proof checker needed
  replay.ts       reruns proofs and mutants with pinned checkers
```

One file per entry, so two people adding entries do not edit the same
file. JSON, read by Bun.

## Two commands, on purpose

`check.ts` needs only the repository. It runs in the test suite.
`replay.ts` needs Lean and AnTT at pinned versions and takes longer. A
`checked` status from `check.ts` means the references resolve and
nothing has changed since the last replay. It does not mean the proofs
were rerun just now. The report says which of the two produced it.

## What an entry cites

A citation is a file, a declaration name, a line span and the git blob
of the file. The blob gives staleness. The span gives cost. The name
gives replay something to look for.

## Order of checks, and what holds on each path

The checker applies its rules in one order for every entry.

1. Schema.
2. References resolve to files and blobs.
3. Per-kind obligations.
4. Anchor.
5. Staleness.

| Outcome | Schema | References | Obligations | Anchor | Blobs |
| --- | --- | --- | --- | --- | --- |
| rejected | fails | | | | |
| `incomplete` | holds | at least one of these two is missing | | | |
| `refuted` | holds | hold | witness present | | |
| `model-only` | holds | hold | hold | absent | match |
| `stale` | holds | hold | hold | either | differ |
| `checked` | holds | hold | hold | present | match |

A `model-only` entry whose blobs differ reports `stale`. Staleness is
the more urgent of the two.

## How would I fake this?

- **Cite a lemma that says something else.** The static check sees a
  name and a span. Replay sees that the name is admitted. Neither reads
  the statement. The required mutant narrows this, because a mapping
  whose obligations are vacuous usually admits its mutant too. It does
  not close it. A fresh reader of each new edge is still required.
- **Leave a step out of the machine.** A mapping then need not commute
  with it. The left-out list and the anchor's traces are the defense,
  and both are written by the same person. Known limit.
- **Call a projection isomorphic by omitting the merged pair.** Refused:
  an isomorphic edge needs both round trips, and a projection cannot
  supply the second.
- **Keep an edge `checked` after the code moved.** Refused by blobs.

## Unverified hypotheses

- **H1.** Claim: the entry format holds every row of the
  `proof-boundary` Obligations table and every claim in the
  `compare-lean` finding with no free-text escape field. Confidence:
  medium. Verification: write those two sets of entries by hand before
  any checker code, and list each row that did not fit. Synthesis path:
  `docs/spikes/atlas-format/finding.md`.

## Open questions for the human

- Whether the atlas belongs under `research/` or beside the Living
  Library in `docs/library/`. This draft says `research/atlas/`, with
  routes linking to entries.
- Whether a `model-only` edge should block anything, or only be
  reported.
