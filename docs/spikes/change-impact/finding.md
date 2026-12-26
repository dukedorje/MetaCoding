---
spike_id: change-impact
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 15
verdict: no-go
version-pinned: null
---

# Spike: which claims lose relevance after a change of intention

## Claim Tested

Following explicit evidence links identifies the tests, proofs, permissions and downstream assignments that lose relevance after a change of intention, with fewer missed consequences and fewer needless rechecks than invalidating every active claim or matching by file name.

## Minimal Test

Twenty claims and hypothetical links were modeled by hand from the predecessor spikes into `evidence.code`. Dialogue, library-entry and proof-boundary match `a89fa6d` (an ancestor of this commit). `library-dissent` is absent at that commit; the copy matches `e30af72`, and `git diff e30af72` on that directory was empty. Nothing here edits those directories or a production decision.

Each claim has a file, a role, a status (`active`, `withdrawn`, `quarantined`), a truth bit, and typed links. Four changes run separately: the caller, the input convention, the bit-weight encoding, and a comment. Three strategies originally scored against an author key. A fourth baseline and an independent reading follow below. `repro-command.sh` reruns `evidence.code` with the standard library only.

The answer key, one line per change:

| Change | Revisit | Leave standing |
| --- | --- | --- |
| Caller now wants phase, not due | `due-after-one`, `assign-report-due` | `commute-tick` and `phase-step` stay true. `library-stays` is unaffected. |
| This caller may carry counts | `floor-value-10` as an acceptance, `obj-floor-count`, `deriv-quarantine`. The touch is `perm-no-travel`. | Arithmetic of 10 and of 14 stays true. `c0-equal-rank` stays withdrawn. `library-stays` is unaffected. |
| Bit weights swapped | `commute-tick`, `due-after-one` | `phase-step` stays true. Permissions unchanged. |
| Comment text only | nothing | Encoding, theorem, permissions, assignments. |

## Evidence

`evidence.log` is the run. Across the four changes the costs were:

| Strategy | Sum of rechecks | Missed consequences | Needless rechecks |
| --- | --- | --- | --- |
| explicit-links | 8 | 1 | 2 |
| full-invalidation | 68 | 1 | 62 |
| filename-match | 7 | 4 | 4 |

Per change, from that log:

- Caller. Links cost 2, missed 0, needless 0. Full cost 17, needless 15. File name cost 2, missed `due-after-one` and `assign-report-due`, and needlessly rechecked `commute-tick` and `phase-step` because they share `Phase.lean` with `caller-due`.
- Input convention. Links cost 4, missed 0, needless `plan-value-14` (the quarantined derivative cites both values, and the walk follows `cites`). Full cost 17, missed `deriv-quarantine` because that strategy only lists `active` claims, needless 15. File name matched the link walk on this change because the dependents share `check.py`.
- Model encoding. Links cost 2, missed `due-after-one` (the edge is `uses`, and this filter follows `represents` and `about` only), needless `phase-step`. Full cost 17, missed 0, needless 15. File name cost 0: `encode-high-low` lives in `Lib.antt`, and both gold dependents live in other files.
- Comment. Links cost 0. Full cost 17, all needless. File name cost 1, needless `encode-high-low`.

Value versus acceptance, on the convention change: `floor-value-10` stays `truth: true`. The link walk still lists it, because `perm-no-travel` guards it. That is a recheck of acceptance, not a proof that 10 is false. `plan-value-14` stays true and was listed anyway. `library-stays` was not listed. `c0-equal-rank` was not listed and its status stayed `withdrawn`.

Caller versus theorem: `commute-tick` stays true and is absent from the link revisit set. The due observation and `assign-report-due` are in that set. A theorem can survive and still be irrelevant to the new caller. File-name matching did the opposite on `Phase.lean`: it rechecked the theorem and missed the assignment, which is recorded under the dialogue finding.

Display versus reuse, from the governance block in the log: `obj-floor-count` displays `floor-value-10` (`objection_displays_floor_count: true`) and is not reusable (`objection_count_reusable: false`). `deriv-quarantine` stays `quarantined`, so its body is not a substitute. `c0-equal-rank` stays withdrawn and is still displayed through `preserves-text` on `dissent-only-entry`. Withdrawing a count did not propagate into a new acceptance, and displaying the objection did not restore permission to reuse the count. No account in this graph is marked as a decider.

Negative controls in `evidence.code` failed the run until these gaps were asserted as the outcome. The passing run checks: display is not reuse; C0 is not re-accepted; the caller change does not falsify or recheck `commute-tick`; a comment follows no link; file name still rechecks the encoding; full invalidation is wider than the key on every change and misses the quarantined derivative; links are exact only for the caller and the comment; the encoding walk misses `due-after-one`; file name on the encoding file misses both key dependents.

## Verdict: no-go

One explicit-link filter does not find exactly the claims that lose relevance. It did so for the caller change and the comment. On the convention change it rechecked a co-cited value the permission does not guard. On the encoding change it rechecked a theorem that still holds and missed the observation that uses the broken translation. It was much cheaper than full invalidation (8 rechecks against 68) and missed fewer items than file-name matching (1 against 4). Those comparisons hold inside this 20-claim graph only.

Full invalidation is the wrong blunt instrument for a second reason: skipping non-active claims dropped `deriv-quarantine`, which is the derivative a steward still has to review when the sharing rule changes. File-name matching cannot see `assign-report-due` from `Phase.lean`, and it cannot see `commute-tick` from `Lib.antt`.

## Why the Hypothesis Is Wrong

"Follow the links" still needs a decision about which relations count. `cites` is wider than relevance. `about` and `represents` are narrower than the observation that uses the theorem. Relevance is not truth: `commute-tick` stayed true when the caller changed, and `floor-value-10` stayed true when permission to substitute it changed. A method that only returns a stale bit cannot say which of those two sentences it means.

## Recommended Replan

Keep three marks, not one: still true, irrelevant to this caller, and not to be reused. Walk `for-caller` and `consumes` for a caller change. Walk `guards` and `reuse-blocked-by` for a permission change, and do not follow `cites` onto a value the changed permission does not guard. A translation change has to include the `uses` hop or the due test will be missed. Leave withdrawn text addressable and displayed. Do not treat a quarantined body, or an objection that quotes a count, as permission to reuse that count.

## Limits

The graph, the answer key and the strategies were written in this spike. The initial score alone cannot provide an independent confirmation. No live library, proof checker or assignment tracker was queried. Companion repositories were not opened. Token costs from the earlier spikes were not remeasured; the only cost here is the count of flagged claims. The rehearsal does not say what a person would choose to adopt.

## Independent challenge

A fresh AI reader received only the list of claims and relations, the
four changes and a request for the smallest downstream recheck set.
It did not receive the strategies, scores or first answer key. It agreed
on the caller and comment. It required checking the downstream reporting
assignment after the encoding changed, even if the new proof eventually
succeeds. It left the floor arithmetic alone and kept the derivative
quarantined because one caller's exception neither identifies the
affected use nor releases the derivative. It requested a review of the
displayed objection. That disagreement changes the cost estimate.

| Recheck policy | Flagged | Missed under independent reading | Needless under independent reading |
| --- | ---: | ---: | ---: |
| Explicit links | 8 | 2 | 4 |
| All active records | 68 | 0 | 62 |
| File name | 7 | 5 | 6 |
| Every record including historical ones | 76 | 0 | 70 |

The original label `full-invalidation` means active records only.
The independent reading is another interpretation with different
assumptions. A steward still has to decide whether a permission change
triggers a review of quarantined uses. Neither key supplies real consent.
The new evidence preserves both under `totals_flagged_missed_needless`.

The additional permission control changes one named caller's ability
to use the count. It checks the destination of the display link, a
no-change edit and an unrelated caller. The independent reader did
not see that caller's name when deriving the second key. The link
strategies still operate on a hand-built graph.
