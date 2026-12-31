# add-atlas

> **ACTIVE BUILD**

## Why

The spellbook now has two practices that end in "record the edge" and
"record the fit", and nowhere to record them. Our results about which
machine maps to which live in spike findings as prose tables. Nothing
rechecks them, nothing notices when the code under them changes, and
nothing can answer which proofs a mapping lets us reuse. The atlas is
the checked record of machines, structures and the edges between them.

## What

- A data set under `research/atlas/` with three kinds of entry:
  machine, structure and edge. Vocabulary is the spellbook's
  ([Words](../../../docs/research/spellbook.md#words)).
- A checker, `research/atlas/check.ts`, that gives every entry a named
  status and refuses an edge whose kind claims more than its evidence.
- A replay command that reruns each entry's proofs and mutants with the
  pinned checkers.
- Seed entries taken from existing spikes. No new research.
- Capability touched: `atlas` (new).

The checker is an instrument. It decides which claims the library
reports as checked, so this change needs a fresh reader before act.

## Impact

- Capabilities: ADDED `atlas`
- ADRs: none

## User journey & surfaces

No new UI because the outcome reaches a practitioner through step 8 of
the spellbook's mapping practice and through `bun research/atlas/check.ts`
on the command line.

## Out of scope

- Searching for mappings (`correspond`). Later change, after the seed
  shows the format holds.
- Probing laws on generated inputs. Later change.
- Queries over the graph: cheapest route to a result, and which proofs
  need rechecking after a code change. Later change.
- Suggesting machine pairs from the code graph. Later change.
- An MCP surface for agents. Later change.
- Carving a machine from code we did not write. This is the open
  research question and is tracked in the spellbook, not here.
