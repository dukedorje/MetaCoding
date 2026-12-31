# Tasks

- [x] Fresh advise accepts `design.md` and the spec delta
- [x] Spike H1: write the `proof-boundary` and `compare-lean` entries by hand against the draft format, before any checker code. Finding: `docs/spikes/atlas-format/finding.md`
- [x] Revise the format from what H1 showed
- [x] Entry schema for machine, structure and edge
- [x] `check.ts`: schema, name resolution, the per-kind evidence rules, the replay record match, derived costs, the eight named statuses
- [x] A contrast pair for every rule in the checker, using `src/testkit/discriminate.ts`
- [x] `replay`: rerun proofs and mutants with pinned checkers, report admitted and rejected by name
- [x] Add the start declarations and start lemmas the spike found missing to `Phase.lean`, `Compare.lean` and `proof-boundary/src/Lib.antt`
- [x] Seed machines: phase and bit pair in Lean and in AnTT, rank fold, sentinel fold and raw fold in Lean
- [x] Seed structures: regroupable with an empty, and the reorderable one that extends it
- [x] Seed edges: phase to bit pair in Lean and in AnTT, rank fold to sentinel fold, the fits and extends edges, the rank fold's projection onto the raw fold, the refuted swapped weights and the refuted `due` view
- [x] Point step 8 of the spellbook's mapping practice at the atlas

## Owed by advise (2026-12-31)

- [x] Define and gate `checked` on a durable successful-replay record bound to the entry, cited inputs, checker/version and named proof/mutant outcomes. Pin statuses for absent, failed and invalidated replay evidence. Contrast matching evidence against no replay and changed obligation/mutant references; distinguish intended mutant rejection from tool or unrelated compilation failure. See review finding 1.
- [x] Correct the projection evidence floor: require target coverage and a distinct merged source pair; define the observer and role of continuation evidence so valid projections need not separate through preserved shadow reads. Contrast a non-covering merging map, a valid projection and the refuted due-only two-tick candidate; retain `safe_iff` premises explicitly. See review finding 2.
- [x] Make freshness mandatory before finalizing `refuted`, preserving historical witnesses while reporting `stale` on changed cited mappings/proofs and propagating staleness to dependents. Add the matching-blob/changed-blob contrast for a refuted entry. See review finding 3.

## Owed by the judge (2026-12-31)

- [x] Close the 14 reproduced findings in [the judge's review](reviews/2026-12-31-judge.md), each with a test that fails when the fix is taken out
- [x] Ask Lean from outside the cited file: compile, kernel replay, `Probe.lean`
- [x] Bring the spec delta, the design and the README in line with the stricter rules
- [x] A second fresh judge, at the new tree, confirms the fixes and reports what it can still break. It confirmed all 14 and broke ten more: [second review](reviews/2026-12-31-judge-2.md)
- [x] Close the second judge's ten findings, each with a test
- [x] A test for every rule the second judge found untested, each failing for its own reason, and tests that run the replay and check commands on a copy of the seed
- [x] Correct the four spec sentences the code did not enforce

- The seed machines are models we wrote. Every one will report
  `model-only` until it has an anchor. That is the expected result and
  the checker must say so.
- Deferred, each with a bead: history to summary (needs citations into
  the pinned external kernel), register to displayed value (needs a
  proof that the mapping keeps the steps), a proved embedding, a
  structure-level proof of fold order, an anchored machine.
