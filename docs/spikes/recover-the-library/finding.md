---
spike_id: recover-the-library
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 12
verdict: no-go
version-pinned: null
---

# Spike: What can another generation recover after losing the original toolchain?

## Claim tested

After library-entry, a reader who did not write the packet can rebuild the register from the portable account, without the original language, a network, or the author, and that account preserves more than the ordinary README given the same offline source, examples, and limits. Equal recovery from the shorter note argues for simpler preservation of the rule.

## Minimal test

The orchestrator had already run two separate one-pass readers. Each saw only `bundles/common/` plus one note (baseline README, or entry README and `corrections.md`). Neither executed code. Each wrote a JavaScript `run(tie, writes)` before any new history was shown. Both then predicted the same two histories. A third reader saw only the entry reader's prose, from the worked retry through the synthetic scope sentence, and was asked about an offline ticket board. This spike did not re-contact those readers.

This run copied both functions into `evidence.code` and `score.mjs` and scored them, under Node and Bun, against `docs/spikes/library-entry/bundles/common/register.py`. The rows are the six printed examples, the two revealed histories, and one pair of ranks at `2**53` and `2**53 + 1`. Two negative controls sit in the same file: tie forced to use a strict comparison, and the trace recording the offered value instead of the value left in the store. Each control is required to miss a named row and to keep a row it should still get right.

## Evidence

Command: `sh docs/spikes/recover-the-library/repro-command.sh`

Saved output is [evidence.log](evidence.log). Node and Bun each printed `PASS` on every check, then `ok`.

On the five finite histories, both reconstructions matched Python for strict and tie: flags, final pair, and the value list. The four compact predictions both readers gave after the reveal also match Python:

| history | rule | flags | final | values |
| --- | --- | --- | --- | --- |
| `(-1,2),(-1,2),(-2,6),(0,2),(0,9)` | strict | 10010 | `[0,2]` | `2,2,2,2,2` |
| same | tie | 11011 | `[0,9]` | `2,2,2,2,9` |
| `(3,5),(1,7),(1,4),(3,5)` | strict | 1000 | `[3,5]` | `5,5,5,5` |
| same | tie | 1001 | `[3,5]` | `5,5,5,5` |

The two functions differ only in the local name `seen` versus `values`. The comparisons are the same.

Past the safe integer, Python strict on `(2**53, 1)` then `(2**53+1, 2)` accepts both writes and finishes at rank `9007199254740993` with values `1, 2`. Both JavaScript functions, once those integers have been read as IEEE numbers, reject the second write and stay at rank `9007199254740992` with values `1, 1`. Tie diverges on the stored rank for the same reason. That split is in the number representation, not in which note the reader saw.

Negative controls: replacing `>=` with `>` misses `retry tie` and `held1 tie` and still matches every strict row. Recording the offered value misses `hidden strict` (the trace becomes `7, 9, 4` while the store still shows `7, 7, 4`) and still matches `retry strict`.

What the notes carried, from the readers' own words, not from a rescore:

- Baseline reader: worked the hidden strict row correctly (`[[true,false,true],[2,4],[7,7,4]]`). Said the packet records no correction history and no reuse restriction. Left equal-rank policy as a user decision. Said execution was unverified.
- Entry reader: worked the retry correctly for both rules. Named C0's blanket ban as withdrawn, C1's point that equal losing ranks do not split the rules, and the permission to copy, teach, correct, and stop distribution. Said the synthetic card is not testimony and covers one empty register, integer pairs, and these two policies. Left notification of a second acceptance undecided.
- Third reader, entry prose only: a same-version retry leaves the displayed status unchanged; strict emits one notification and tie emits two. Deduplicating alerts can hide the second emission while tie still counts two successes. An exact retry keeps its replica id, so that id does not break the tie. A newer winner still rejects an older retry under both rules. The analogy stops at version order, offline reconciliation, and delivery. Whether a retry deserves another alert stays a product decision.

## Verdict: no-go

The longer account was not required to recover the operation. Both blinded reconstructions implement the same rule, both match the Python register on all printed and held-out rows in the safe-integer range, and both predicted the revealed histories the same way. The ordinary README plus the shared examples was enough for that. The portable account is what carried the withdrawn claim, the reuse boundary, and the explicit statement that a flag is not a notification. Those sentences are absent from the baseline reader's report because that packet did not contain them. Simpler preservation fits the executable rule. It does not fit a requirement to keep the correction history or the rights limit.

The third reader transferred those limits from the entry prose into a ticket board and marked where the analogy stops. An additional fresh reader received the baseline prose only and the same ticket-board prompt. Both recovered the distinction between an emission and a delivered alert, conditional on their interpretation of the tie rule. The baseline handoff did not actually specify the tie implementation. See [recorded responses](responses.txt).

## Why the hypothesis is wrong

The hypothesis that the portable card outperforms the short note at rebuilding the rule treats extra explanation as extra recoverable behavior. On these inputs the behavior was already in `examples.txt` and in the two comparison sentences. Both readers wrote it down. The card's extra content is a different object: dissent, a withdrawn ban, and who may reuse the text.

## Recommended replan

Keep the short note and the shared examples as the way to rebuild `strict` and `tie`. Keep `corrections.md` and the rights paragraph only where a later reader must see a withdrawn claim or refuse to treat the card as testimony. Recheck any port that uses JavaScript numbers once a rank or value exceeds `2**53 - 1`. The crossed transfer was a follow-up, with a single additional AI reader. Do not treat this no-go as a reason to delete the entry. It is a reason not to require the entry in order to recover the rule.

## What survived

- The two rules, the empty start, the flag, the final pair, and the value-after-each-write trace, from either note.
- Held-out predictions, including negative ranks and a tie that changes the value (`0` then `9`) and a tie that does not (`3,5` retried).
- From the entry only: C0 withdrawn, C1, copy/teach/correct/stop, not testimony, one register, notification left open.
- In the third reading: the flag/notification split, dedup hiding an alert without erasing a success, and the stop conditions above.

## What could only be reconstructed

- A second implementation. The readers were not given `register.py` as a language they could run. They wrote JavaScript from the supplied Python text, prose and examples. This spike then executed those functions. They did not.
- The safe-integer failure. Neither reader was shown a rank above `2**53`. The divergence showed up only when this open check compared them with Python.

## What requires rechecking

- Any claim about ranks or values that are not safe JavaScript integers.
- Whether the two findings transfer without a prompt mentioning notification and deduplication.
- Real callers, clocks with more than one field, and any tie policy other than `>=`. Out of the packet on purpose.
- That these readers were fresh. The transcript says two native one-pass readers, identical prompts except paths, only a file read, word caps about 190 then 65, and a third reader capped at about 150 words on the entry excerpt. This spike did not see the prompts or the sessions. It scored the functions and the four quoted prediction rows.

## Who may challenge or restrict reuse

The entry's own boundary, as the entry reader restated it: copying, teaching, correcting, and ending distribution are permitted; presenting the card as testimony is not. Scope is one initially empty register, integer pairs, and these two policies. A person still decides whether a true flag must notify anyone. The baseline packet, as that reader reported it, states no reuse restriction at all. This directory does not add one.

## Open controls versus the blinded pass

The two reconstructions and the later predictions were written before this score, and the transcript says the histories were revealed only after the functions were frozen. Both readers then gave the same four rows. That agreement is independent in the sense of two packets and one shared answer, not in the sense of two different algorithms. The ticket-board reader did not see `register.py`, the baseline note, or the score. The checks in `score.mjs` are an open control: the author of this file had the Python reference and wrote the assertions to match it. Those checks can show the frozen functions agree with Python. They are not a third blinded reconstruction.

## Limits

- Model trials, not a human maintainer. No claim that a person with the same packet would write the same function.
- Cost is the stated word caps only. Wall-clock and token totals were not in the transcript and were not measured here.
- `reference.json` is produced by the script and deleted. It is not a second source of the rule.
- Library-entry remains `inconclusive` about a reader. This note is the reader pass for the operation, and a no-go for needing the long card to recover that operation.
