# Lab notes

## 2026-12-29: quotients of histories, tried and removed

**Question.** `invariant` in [`src/Lib.antt`](src/Lib.antt) needs a bijection
between label types. Histories and their summaries are not in bijection. Does
the standard repair help us: form the set quotient of histories by "same
summary", prove it equivalent to the summaries, and transport along that
equivalence?

**Answer.** It works and it gives us nothing we lacked. The development was
built, checked and deleted. Commits `88cb70e` and `6e5a553` hold it (bead
`MetaCoding-zl56`).

### What the checker confirmed

The case was the debit and credit summary of deposit and withdrawal histories,
mirroring `Transform/Normal.lean` in the pinned Reflect kernel. 87 declarations
were admitted with no holes, and four planted false claims were rejected, in 3.3
seconds.

- A representative for each summary makes the quotient equivalent to the
  summaries. `invariant` then gave equal factors for the two views with no new
  counting.
- The factors computed by `refl` through the quotient type: `(256, 16)` for a
  timing question and `(256, 256)` for a balance question on four histories,
  matching Lean's `wrong_bit`.
- The timing question could not be lifted to the quotient. The pair is the one
  in Lean's `timing_lost`.
- Associativity, both identities and one existence law crossed between classes
  and summaries along a path of monoids. A carried witness computed.

### Why it is gone

Rebuilt without the quotient and without `ua`, everything we use is five short
declarations, about 25 lines. They were checked in scratch against the
unchanged `Lib.antt` and not kept, because each is already a Lean theorem.

| Rebuilt statement | Lean theorem |
|---|---|
| Two views that merge the same pairs of rows have equal factors, for every sample and question | `all_samples_iff`, one direction; now `residual_same` |
| A recoding with a one-sided inverse keeps the factors | `residual_recode` |
| With a representative for each summary, rewriting to it is safe for a question exactly when the question respects the summary | `canonical_iff`, `compression_criterion`; now `safe_iff` |
| A property of every summarized history is a property of every summary | follows from `Meaning.to_from` |

- **The quotient is a packaging of "respects".** A function out of the quotient
  is exactly a question whose answer is fixed by the summary. That is the
  condition in `recoverable_iff`.
- **The elementary statement is the stronger one.** It does not need either
  label type to be covered, so unused labels are harmless. It also yields
  `shortage` in `Lib.antt` without a path between label types. The sentence in
  `information.md` that this "could also be proved directly for counts" was
  confirmed by that rebuild.
- **One result did need the quotient and univalence:** carrying any statement
  about a carrier, unit and operation between classes and summaries. It did not
  pay.
  - Each law still needs a proof on one side.
  - Proving three laws directly took 7 lines in AnTT, and Lean's
    `thenDo_assoc` is 5. Transport took 28 generic lines plus the homomorphism
    `summarize (a ++ b) = thenDo (summarize a) (summarize b)`, which Lean
    already has as `summarize_append`.
  - The claim is about classes. A caller that holds a raw history is outside
    it.

### What it changed in Lean

The rebuild showed two statements our Lean proofs were using without naming.
Both are now theorems in [`Information.lean`](../Information.lean).

- `residual_same`: the factors depend on a view only through the pairs it
  merges. Its proof is one `simp`. `residual_recode` became a one-line
  corollary and no longer depends on `Classical.choice`.
- `safe_iff`: the counting-free core of `canonical_iff`. It uses no axioms.
  `canonical_iff` went from nine proof lines to three.

### When to try again

- The laws are numerous, easy to prove on the concrete side, and not decided by
  arithmetic on the summary side.
- We compute several different functions of a view and want invariance for all
  of them from one argument. Today there is one, `factors`.

### Facts about the tool

- AnTT has `omega`, and it handles truncated subtraction. It works on native
  naturals only. It needs a `native` mount and `"native-extensions": ["nat"]`
  in `antt-project.json`, and that extension then joins the trusted base.
- `std.Sip` provides `raw_monoid_univalent`. `std.Quot.Lemmas` provides kernel
  quotients, normalizers and decidable equality on a quotient.
- A `refl` proof often needs an `unfolding` line. The checker names the missing
  definitions after a trial run.
- Only the fast kernel was run.
