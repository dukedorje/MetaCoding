# The atlas

A checked record of machines, structures and the edges between them.
The words are defined in the [spellbook](../../docs/research/spellbook.md#words).
The practices that produce an entry are there too.

```sh
bun research/atlas/check.ts     # a named status for every entry
bun research/atlas/replay.ts    # rerun the cited proofs and mutants
bun test research/atlas         # the checker's own tests
```

## What a status means

| Status | Meaning |
| --- | --- |
| `incomplete` | Breaks the format, names something missing, or lacks evidence its kind requires |
| `replay-failed` | The last replay ran and a cited proof or mutant did not behave as the entry says |
| `stale` | The entry, an entry it names, a cited file or a checker pin changed since the last replay |
| `unreplayed` | It cites something and has never been replayed |
| `declared` | A structure, or an edge between structures, that cites nothing. Vocabulary. |
| `refuted` | A mapping shown not to work, with its witness replayed |
| `model-only` | Replayed and unchanged, and a machine involved has no anchor to running code |
| `checked` | Replayed and unchanged, and every machine involved is anchored |

`check.ts` exits non-zero on the first four. It never reruns a proof. It
confirms that the last replay passed and that nothing replay read has
moved. `replay.ts` is the only writer of `replay.json`.

## What replay asks

For a Lean file, replay compiles it, replays its declarations through
the kernel with `leanchecker`, and runs [Probe.lean](Probe.lean) on
the compiled result. A cited name is admitted when it is a theorem,
definition or type declared in that file, is not unsafe, and rests on
nothing outside `propext`, `Quot.sound` and `Classical.choice` as the
core library declares them. Replay reads nothing the file prints. A
file in the module system is refused.

For an AnTT file, replay asks `antt report --declared` about its whole
project. A cited name is admitted when the project's verdict is
`accepted` with nothing on trust and the cited file's module declares
the name. A project that must be rejected passes only with exit 1 and
the stated message.

A command must reproduce its record byte for byte and exit 0.

Replay needs the pinned Lean through elan and the pinned AnTT build.
Without one it reports `tool-missing` and leaves the old record. The
tests that run the checkers are skipped by name in that case.

Every seed machine is a model we wrote as the specification, so the
seed has no `checked` entry. That is the honest state.

## Adding an entry

1. Follow a spellbook practice until you have the machine lists, the
   mapping and its proofs.
2. Write one JSON file per entry under `machines/`, `structures/` or
   `edges/`. The file name is the id. Copy the nearest existing entry.
   A citation is a file and a declaration name. Write the path one
   way, from the repository root, with no `..`. Add the file to
   `sources.json` with its checker and pin if it is new. A pin is a
   commit id. A Lean toolchain is a release, `leanprover/lean4:vX.Y.Z`.
3. Run `check.ts`. It names whatever is missing.
4. Add a refuted entry for a mutant of your mapping, with the lemma
   that shows it fails, and list it under `mutants`. The mutant has
   your edge's kind and a different mapping. If the witness is a
   project that must be rejected, put the correct mapping into it once
   and see it admitted, so you know the rejection is about the mapping.
5. Run `replay.ts`, then `check.ts` again, and commit the entries with
   `replay.json`.
6. Ask someone who did not write the entry to read it. The checker
   finds declarations by name. It does not read what they say.

After editing a cited proof file, run `replay.ts` again. Until then
every entry that cites the file reports `stale` and the test suite
fails.

## What each edge kind must carry

| Kind | Required |
| --- | --- |
| `isomorphic` | Mapping, inverse, start, every source step and read, every target step and read reached, both round trips, a mutant |
| `projection` | Mapping, start, every source step, every shadow step and read reached, proof that every shadow state is reached, a merged pair and what tells it apart, a mutant |
| `embedding` | Mapping, start, every step and read of the part, the round trip through the whole, an unreached state of the whole, a mutant |
| `fits` | Every structure step bound, a proof for every law |
| `extends` | Each law of the weaker structure, by name with the same statement or by proof |
| `agrees-on-tests` | A test command and the committed record of its output |

A refuted entry gives the obligation that fails and a witness. The
witness is a declaration that must be admitted, or a project that must
be rejected with a stated message. The failing obligation must be one
that kind of mapping carries. A refuted view says one read of a
machine is not enough state to carry one of its steps.

An anchor's record must be non-empty and must not be the source file.
`state`, `unchanged` and `start` cannot name a read or a step.

## Known limits

- The checker cannot tell whether a cited lemma states the obligation
  it is filed under.
- A machine that leaves out a step makes its mappings easier. Only the
  left-out list and the anchor guard against that.
- A projection's read obligation does not say whether the shadow keeps
  a source read exactly or computes a coarser one from it. In
  `rank-to-raw` the shadow's read is coarser, so the pair is recorded
  as told apart by `state`.
- A file can redefine a word its own lemma uses. One macro line makes
  `False` mean `True`, and `theorem cheat : False` is then a checked
  proof of `True`. Replay admits it. Read the whole file, not only the
  cited declaration.
- A project witness shows that one written proof is rejected. That is
  weaker than a declaration proving the mapping fails. The AnTT mutant
  of the seed is of the weaker sort and its Lean twin of the stronger.
- A Lean file that imports a sibling file cannot be cited: replay
  compiles each cited file alone. A project with a second mounted
  library cannot be replayed either.
- Declarations are located by reading text. Some forms are missed and
  the entry is then `incomplete`: in Lean `def foo.{u}`, `nonrec
  theorem`, `set_option … in theorem` and names local to a `where`; in
  AnTT a signature whose colon is on the next line, `unfoldable pub`,
  `instance pub`, `pub record` and members of `mod X where`. A string
  holding `/-` hides what follows it.
- A project that must be rejected is matched by the message its author
  wrote, and it holds its own copy of the machines. A loose message, or
  a claim that fails for an unrelated reason, passes. The seed's AnTT
  mutant had exactly that fault until 2026-12-31.
- An anchor's command is not checked to run the machine it anchors,
  and a `tests` command is not checked to test the two machines.
- Compiling a Lean file runs the code in it. Replay defends against a
  forged answer and an unchecked proof. It does not defend against a
  file that attacks the machine it runs on.
- `ANTT_BIN` and `ANTT_LIB` can point replay at another build while
  the record names the pin.
- An `agrees-on-tests` edge with no `source` does not go stale when
  the code under test changes.
- `replay.json` is bound to digests and blobs. That catches ordinary
  edits and does not stop someone forging the whole record.
- A fresh judge broke the first version of these rules in 14 ways, and
  a second judge broke the fixed version in ten more. The findings and
  the fixes are in the
  [first](../../openspec/changes/add-atlas/reviews/2026-12-31-judge.md)
  and [second](../../openspec/changes/add-atlas/reviews/2026-12-31-judge-2.md)
  reviews. Expect a third to find more.
- No embedding and no agrees-on-tests edge exists yet outside the
  tests. No machine is anchored.
