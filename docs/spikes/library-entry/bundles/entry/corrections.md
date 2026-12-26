# Corrections

Append only. Mark an old block withdrawn with a new line. Do not remove it.

## C0 — withdrawn

Claim: any two writes that share a rank are a disagreement between strict and tie, so equal ranks should be forbidden outright.

Counterexample: empty, then `(8, 1)`, `(4, 2)`, `(4, 3)`. Both rules accept only the first write and leave `(8, 1)`. The shared rank `4` never ties the current winner.

Withdrawn in this snapshot. Kept so a later reader can see the change.

## C1 — current

For the strict and tie rules in the card, a retry of `(10, 7)` keeps the stored value and changes the flag. A later write that ties the current winner can also change the middle value. Two losing writes that share a rank do not split these rules. The card does not decide whether a flag must notify anyone.
