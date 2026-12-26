# MetaCoding learnings

## 2026-12-26 · Discovering shared operations

- **Test what happens next.** Two registers can show the same value and respond differently to one more write. Check the proposed summary against allowed continuations before discarding state. [Register probe](spikes/discover-operations/finding.md)
- **Group by observations before comparing names.** A test that compares literal equations can miss a false equality when both sides share a third representative. Compare the representatives on the same input assignments. [Finite enumeration](spikes/explore-laws/enumerate.py)
- **Keep the input convention attached to a counterexample.** On our selector histories, strict and non-strict replacement diverged only when conflicting events shared a full timestamp. A valid tie under a coarser rank is a different case. [Tie controls](spikes/discover-operations/finding.md)
- **Certify the expression that survived search.** A capped candidate fit every training input. The generated history `[3]` refuted it. A failed proof attempt alone would have left the question open. [Generated theorem and refutation](spikes/search-to-proof/emit.ts)
- **Trace proof dependencies through transport.** The optional right unit transferred directly. The proof of optional associativity already used associativity of natural maximum, so carrying it back did not establish an independent result. [AnTT proof](spikes/compare-antt/src/Lib.antt)
- **Inspect the caller after a verified rewrite.** Lean left the exported reference body intact while changing the caller. A paired control showed the substitution. Its performance still needs measurement. [Lean control](spikes/compare-lean/finding.md)

## 2026-12-26 · First Elenchus campaign

- **Let the rival rule choose the next experiment.** The [fresh reading](spikes/campaign-elenchus/finding.md) reversed a guidance win by putting the other training-perfect answer first. The [independent proof](spikes/guided-inquiry/Independent.lean) of the good rule still holds. The quality of a suggestion and the reliability of the rule for accepting suggestions are different claims.
- **Scale a boundary test with the quantity it describes.** The HeyDJ test stopped separating programs when we changed tempo. Restoring the *two-period* condition exposed 28 differences on the shipped row, all on direct calls. The [frame control](spikes/heydj-clock/finding.md) kept its processing boundaries.
- **Keep the cost of deciding in the account.** The [Reflect replacement](spikes/reflect/RunnerBench.lean) preserves the entire priced runner result for every fuel and state. Work to compute a refused charge can still differ. The [policy experiment](spikes/reflect-policy/independent/finding.md) saved 28 probes per constructed batch while spending at least 543 on proposal and verification.
- **A record needs a history and a boundary.** Both [reconstructions](spikes/recover-the-library/finding.md) preserved the rule on small cases and lost precision on the same large integer. Only one had the earlier correction to carry forward. The [sharing exercise](spikes/library-dissent/finding.md) also found that a retained objection can expose a number removed from the recommendation.
- **Let autonomy expire with its scope.** In the [offline rehearsal](spikes/conductor-rehearsal/finding.md), approving an interval did not approve adopting a result. Restoring an earlier meaning needed a fresh revision so that work from the abandoned interpretation could not come back with it.

### A synthesis you can reproduce

The search for pooling rules tried 48 formulas. Two fit all ten examples.
Keep both. In ordinary numeric order, look for the first input where their
predictions differ. Only then ask the independent rule for its answer.

Run from the repository root with Python 3.

```python
import runpy
trial = runpy.run_path("docs/spikes/campaign-elenchus/evidence.code")
fits = [c for c in trial["base_order"]() if trial["errors"](c, trial["TRAIN"]) == 0]
def votes(a, b):
    return [trial["predict"](*c, a, b) for c in fits]
pairs = [(a,b) for a in range(1,10) for b in range(1,10)]
x = next(p for p in pairs if len(set(votes(*p))) > 1)
answer = trial["key"](*x)
survivors = [c for c,v in zip(fits, votes(*x)) if v == answer]
print(fits,x,votes(*x),answer,survivors)
assert len(fits)==2 and x==(1,5) and survivors==[(1,4)]
assert all(trial["predict"](*survivors[0],a,b)==trial["key"](a,b) for a,b in pairs)
```

For batches of one and five, separate packing needs two containers of
capacity five. Pooling still needs two. Only one survivor predicts that.
This costs a search over the grammar plus a new observation. We worked it
out after seeing the study, so it cannot establish that active questioning
is a cheaper strategy on an unseen task. If the missing observation is a
person's intention, the question belongs with that person.
