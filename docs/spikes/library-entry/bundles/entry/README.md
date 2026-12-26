# When a repeated save is not the same event

Synthetic card. Invented integers. No product, no person, and no restricted log.
Read it beside the shared files in `common/`. Those files are the same ones a
shorter note would use. This card adds who is affected, a hand argument, a
failed shortcut, a disagreement, and a way to correct the text later.

## Local terms

- **Rank.** An integer. The larger rank is the later one in this card.
- **Value.** The integer being saved.
- **Store.** Either empty or one pair `(rank, value)`.
- **Flag.** True when this write replaces the store. False when it does not.
- **Retry.** The same rank and the same value written again while that pair is current.
- **Current winner.** The rank sitting in the store.

## Stakeholders

Roles only.

- **Label.** Reads the stored value and ignores the flag.
- **Announcer.** Does something when the flag is true.
- **Shortcut.** Says a retry is harmless because the stored value stays `7`.
- **Dissenter.** Says "harmless" depends on whether anyone promised to treat the flag as a new event.

This card does not choose Label's promise or Announcer's promise.

## Purpose

Say what still has to be true if someone replaces a rule that rejects a tie
with a rule that accepts a tie. Keep that claim readable if the small program
is lost.

## The two rules

Both start from an empty store. Ranks and values are integers. One register.

- **Strict.** Accept when the store is empty or the new rank is greater. On accept, store the new pair. On reject, leave the store.
- **Tie.** Accept when the store is empty or the new rank is greater or equal. Same update.

## Proof argument you can do by hand

No program is required for this argument.

**Retry.** Start empty. Write `(10, 7)`, then `(10, 7)` again.
The first write fills an empty store under both rules, so both stores are `(10, 7)` and both flags are true.
The second strict write asks whether `10 > 10`. That is false, so strict rejects it. The store stays `(10, 7)`. The flag is false.
The second tie write asks whether `10 >= 10`. That is true, so tie accepts it and stores `(10, 7)` again. The flag is true.
The stored value is `7` either way. The flags are `true, false` under strict and `true, true` under tie.
So "the value is unchanged" does not mean "the flag is unchanged."

**Final read can hide a split.** Start empty. Write `(1, 7)`, then `(1, 9)`, then `(2, 4)`.
Strict rejects the middle write because `1 > 1` is false, so the values after each write are `7`, `7`, `4`. Flags: `true, false, true`.
Tie accepts the middle write, so the values are `7`, `9`, `4`. Flags: `true, true, true`.
Both finish at `(2, 4)`. A reader who looks only at the end misses the middle value and the middle flag.

**Losers that share a rank.** Start empty. Write `(8, 1)`, then `(4, 2)`, then `(4, 3)`.
After the first write the store is `(8, 1)`. Each later rank is `4`, and `4 > 8` and `4 >= 8` are both false.
Both rules reject both later writes. Flags: `true, false, false`. The store stays `(8, 1)`.
Equal ranks are not, by themselves, a split between these two rules.

## Rows restated for a later check

These lines are the same sequences as `common/examples.txt`. A checker outside this packet may compare them. The argument above does not need that checker.

```
CHECK retry strict | 10 7 | 10 7 => true false | 10 7 | 7 7
CHECK retry tie | 10 7 | 10 7 => true true | 10 7 | 7 7
CHECK losers strict | 8 1 | 4 2 | 4 3 => true false false | 8 1 | 1 1 1
CHECK losers tie | 8 1 | 4 2 | 4 3 => true false false | 8 1 | 1 1 1
CHECK hidden strict | 1 7 | 1 9 | 2 4 => true false true | 2 4 | 7 7 4
CHECK hidden tie | 1 7 | 1 9 | 2 4 => true true true | 2 4 | 7 9 4
```

## Provenance

The pattern is a teaching observation: a repeated save can keep a displayed value while changing a success flag. The numbers, role names, and wording in this packet were written for an offline exercise. They are not a witness statement. Nothing here was copied from a private review, a customer record, or a named codebase.

## Reproduction

Use `common/register.py` and `common/examples.txt` if you have them. Any language is fine if it follows the two rules above. Work the six rows on paper and compare. There is no network step.

## Failed alternative

An earlier wording said every repeated rank is unsafe, so a checker should ban all equal ranks. The losers row is a counterexample. The two writes of rank `4` never become the current winner, and both rules already agree. A ban on every equal rank would reject a pair of writes these rules both ignore. The split that matters here is a tie with the **current** winner, as in the retry and in the middle write of the hidden row.

## Dissent

Shortcut says the retry is safe to ship because both rules still store `7`.
Announcer says the second flag changed, so anyone who acts on the flag was not held harmless.
This packet records both sentences. It does not vote.

## Rights and reuse boundary

You may copy this card, teach from it, correct it, or stop distributing it.
You may not present it as the testimony of a warehouse, a product, or a named author.
You may not put the withdrawn sentence in the corrections file back into service without saying it was withdrawn.
The claim covers one register, integer ranks and values, an empty start, and only the strict and tie rules defined above. It does not transfer to another tie policy, a clock with more fields, or a caller you have not described.

## How to challenge it

Give a finite list of writes. Say which observation you dispute: the flag list, the final pair, or the value after a chosen write. Compute that observation from the rules with a pencil. If your result and this card disagree, the card is wrong about that case. If you disagree only about which observation a caller cares about, add that to the dissent. That is not a withdrawn theorem.

## Correction history

History lives in `corrections.md` beside this file. The current mathematical claim is the hand argument in this file. Withdrawn sentences stay in the history file.

## Without perpetual access

This packet is a snapshot, not an account on a server. To preserve a correction, copy the entry folder, append a new block to `corrections.md`, and point this file at it. Do not delete the old block. You do not need the writer, a network, or a hidden key. If you cannot publish the copy, the copy you hold is the record. Nothing here can prove you will still have it later.
