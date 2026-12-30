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

- The seed machines are models we wrote. Every one except the register
  will report `model-only` until it has an anchor. That is the expected
  result and the checker must say so.
