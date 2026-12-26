# MetaCoding learnings

## 2026-12-26 · Discovering shared operations

- **Test what happens next.** Two registers can show the same value and respond differently to one more write. Check the proposed summary against allowed continuations before discarding state. [Register probe](spikes/discover-operations/finding.md)
- **Group by observations before comparing names.** A test that compares literal equations can miss a false equality when both sides share a third representative. Compare the representatives on the same input assignments. [Finite enumeration](spikes/explore-laws/enumerate.py)
- **Keep the input convention attached to a counterexample.** On our selector histories, strict and non-strict replacement diverged only when conflicting events shared a full timestamp. A valid tie under a coarser rank is a different case. [Tie controls](spikes/discover-operations/finding.md)
- **Certify the expression that survived search.** A capped candidate fit every training input. The generated history `[3]` refuted it. A failed proof attempt alone would have left the question open. [Generated theorem and refutation](spikes/search-to-proof/emit.ts)
- **Trace proof dependencies through transport.** The optional right unit transferred directly. The proof of optional associativity already used associativity of natural maximum, so carrying it back did not establish an independent result. [AnTT proof](spikes/compare-antt/src/Lib.antt)
- **Inspect the caller after a verified rewrite.** Lean left the exported reference body intact while changing the caller. A paired control showed the substitution. Its performance still needs measurement. [Lean control](spikes/compare-lean/finding.md)
