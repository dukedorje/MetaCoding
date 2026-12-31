# Tasks

- [ ] Fresh advise on `design.md` and the spec delta before activation
- [ ] Spike H1: write the `proof-boundary` and `compare-lean` entries by hand against the draft format, before any checker code
- [ ] Revise the format from what H1 showed
- [ ] Entry schema for machine, structure and edge
- [ ] `check.ts`: schema, reference resolution, the per-kind obligation rules, staleness by blob, derived costs, named status
- [ ] A contrast pair for every rule in the checker, using `src/testkit/discriminate.ts`
- [ ] `replay`: rerun proofs and mutants with pinned checkers, report admitted and rejected by name
- [ ] Seed machines: rank fold, sentinel fold, phase, bit pair, history, debit and credit summary, register
- [ ] Seed structures: regroupable with an empty
- [ ] Seed edges: rank fold to sentinel fold, phase to bit pair, history to summary, register to displayed value, the fits edges, and the two refuted mappings
- [ ] Point step 8 of the spellbook's mapping practice at the atlas

## Owed by advise (2026-12-31)

- [ ] Define and gate `checked` on a durable successful-replay record bound to the entry, cited inputs, checker/version and named proof/mutant outcomes. Pin statuses for absent, failed and invalidated replay evidence. Contrast matching evidence against no replay and changed obligation/mutant references; distinguish intended mutant rejection from tool or unrelated compilation failure. See review finding 1.
- [ ] Correct the projection evidence floor: require target coverage and a distinct merged source pair; define the observer and role of continuation evidence so valid projections need not separate through preserved shadow reads. Contrast a non-covering merging map, a valid projection and the refuted due-only two-tick candidate; retain `safe_iff` premises explicitly. See review finding 2.
- [ ] Make freshness mandatory before finalizing `refuted`, preserving historical witnesses while reporting `stale` on changed cited mappings/proofs and propagating staleness to dependents. Add the matching-blob/changed-blob contrast for a refuted entry. See review finding 3.

- The seed machines are models we wrote. Every one except the register
  will report `model-only` until it has an anchor. That is the expected
  result and the checker must say so.
