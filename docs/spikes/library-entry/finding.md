---
spike_id: library-entry
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 15
verdict: inconclusive
version-pinned: null
---

# Spike: Can a single discovery carry its meaning beyond its tools and its authors?

## Claim tested

A single discovery can carry its meaning beyond its tools and its authors. The test asked for here is narrower and unfinished: prepare one rights-cleared synthetic card and one ordinary README over the same offline source and examples, with a hand argument that still states the result if the checker is gone, a reuse boundary, a correction history, and a separation note for a later reader who is not given a solution key.

## Minimal test

The discovery is the retry observation, retold with invented integers. A store starts empty. `strict` accepts a write only when the new rank is greater. `tie` also accepts an equal rank. A repeated `(10, 7)` keeps the value `7` and changes the flag. The packet is `bundles/common/` (the same `register.py` and `examples.txt` for both readers), `bundles/baseline/README.md`, and `bundles/entry/README.md` plus `bundles/entry/corrections.md`. `bundles/SEPARATION.txt` says which files a later reader may receive. It is not inside those three folders. No held-out answer key was written.

`repro-command.sh` runs the six stated rows, checks that the entry's `CHECK` lines copy `examples.txt`, counts tokens, rejects a few identifying strings, checks that dissent and the failed alternative are only in the entry, and checks that C0 stays in the corrections file. Two negative controls edit a temporary copy: one flips the retry flag, one rewrites strict `>` as `>=`. Each must fail on the named rows.

## Evidence

Command: `sh docs/spikes/library-entry/repro-command.sh`

Saved output is [evidence.log](evidence.log). Every line was `PASS`, then:

```
words entry 1217 baseline 181 corrections 148
sha256 common/register.py 6c89bcc6e4761e96933f9f1cbee0b62556193e367a273da9aea1b0b79a3ffe0e
sha256 common/examples.txt bc77ac8854420e69b2fd8e3bbfb8df9ad7e00c9cf5af0b86aaa308284607fa99
ok
```

Token counts are whitespace-separated, not a typesetter's word count. Both notes are under 2000 tokens. The negative controls named `retry strict` for the flipped flag, and `retry strict` plus `hidden strict` for the relaxed comparison.

Hand check of the retry, independent of that script: empty accepts `(10, 7)` under both rules; `10 > 10` is false so strict rejects the second write; `10 >= 10` is true so tie accepts it and stores the same pair. Values agree. Flags do not.

Hand check of the losers row: after `(8, 1)`, rank `4` loses under both comparisons. Forbidding every equal rank would reject a case these two rules already treat alike. That sentence is C0 in `corrections.md`, marked withdrawn and still present.

## Preparation effort

Not instrumented with a timer. Estimate, separate from the claim: reading the bead and the retry sources took longer than the writing. Writing the baseline was a few minutes. Writing the entry, corrections, and checker, including two failed checker runs (a bad split on `|`, then a bytecode file that was not text), was on the order of fifteen minutes. That exceeds the six-minute hope. The baseline is 181 tokens. The entry is 1217 and the corrections file is 148. Those counts are the extra explanation on the page. They are not a measure of what a reader recovers.

## Verdict: inconclusive

The packet is internally consistent. The stated rows match `bundles/common/register.py`, the hand argument uses the same rows, and a one-character weakening of `strict` is detected. That is a portability control for the author, not a transfer to a new person.

No fresh reader saw the packet. This run does not show that a stranger can rebuild the operation, name the announcer's objection, or keep a correction after the writer is gone. It also does not show the failure mode in which a short README preserves the happy value and drops the flag: the baseline points at the shared examples, and those examples include the flags. Stacking the deck by hiding the flags would not have been a fair ordinary note.

## What blocked validation

Independent readers were intentionally not part of this pass. There is no withheld trace and no second implementation written by someone else. Meaning "beyond its authors" is untested until someone who did not write the card works from one bundle only.

## Recommended follow-up

Send `common/` with exactly one of the two notes, under the rule in `SEPARATION.txt`. Ask each reader to recompute one row that is already printed and to say which promise, Label or Announcer, the text fails to settle. A correction they append should keep C0. Do not treat agreement with the printed `CHECK` lines as evidence they understood the dissent.

## Limits

- The model is one register, integer rank, integer value, empty start, and two rules. It is not a clock with a replica id, and it is not a shipping store.
- The script imports `register.py`. A reader who only has the entry can ignore the script. This run did not delete the script and then ask a person to work.
- SHA-256 lines identify bytes in this tree. They are not an access mechanism.
- No claim is made about a reader who has not been given the packet.
