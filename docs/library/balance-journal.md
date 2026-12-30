# Logbook · How much history can a balance forget?

[Return to the route](balance.md) · [Living Library](../discussions/living-library.md)

## 26 December 2026 · A question worth keeping

The [warehouse example](../discussions/two-searches.md) began by asking
whether inventory ever ran short. A closing total forgot too much.
The Reflect experiments found the same pair of numbers in a different
setting, where each withdrawal stops at zero. The meanings were
different. The retained information coincided.

A later question concerned the step where stock first ran short.
Moving a zero transaction exposed the difference. Appending a single
withdrawal exposed a difference that no observation of the completed
histories could have shown. We kept both witnesses in the
[integration study](../../research/reflect/integration.md).

## 27 December 2026 · What made one method win?

A search rediscovered the running minimum. An independent Fable reading
asked whether any of the surviving algorithms actually needed it for
correctness. [Lean proved all 18 survivors correct](../../research/reflect/synthesis.md).
The storage objective chose the winner. A separate [transfer test](../../research/reflect/transfer.md)
showed how changing the workload could reverse a speed ranking.

## 27 December 2026 · What would a future reader want back?

Duke asked whether Shannon entropy could illuminate transformations and
the limits of generalization. We began by counting the histories hidden
behind a summary. That measured forgotten detail, but a detail might be
irrelevant. We changed the quantity to uncertainty about **a specified
answer** given what we kept.

A Fable reading suggested measuring the extra detail available to a
future observer. The four histories on the route show why capacity alone
is insufficient. A second reading identified a more basic problem.
When no distinct inputs collide in a sample, apparent recoverability
is automatic. We added collision counts and an independent check of
the actual rewritten programs.

Then came a useful change to the experiment itself. Add each proposed
replacement to the sample. For canonical compression, zero uncertainty
on this enlarged sample is **equivalent** to preserving the answer on
each original row. The [proof](../../research/reflect/Information.lean)
is `closed_iff`. The experiment has acquired a way to test its own
transformation without pretending to have seen the whole domain.

The [cubical version](../../research/reflect/cubical/src/Lib.antt) changed
too. At first we supplied a proof that two comparisons agreed. That
already did much of the job. The revised proof carries decidable equality
along an equivalence of label types. The result applies to any discrete
question on the same rows. The two proof systems remain independent.

## 29 December 2026 · A detour that returned a simpler proof

A summary and a history are different kinds of thing. Many histories
share one summary, so the cubical proof for relabelings did not apply.
We tried the standard repair. Treat all histories with one summary as
a single object, show that these objects correspond exactly to the
summaries, and carry results across.

It worked, and the checker accepted it. Then we rebuilt the same results
without the new objects and needed about 25 lines. Every statement we
cared about said one thing: **two ways of describing the inputs agree
whenever they merge the same pairs.** The Lean proofs had been using
that fact without stating it.

We removed the construction and kept what it showed us. Lean now states
the fact directly (`residual_same`), and the rule for a safe rewrite
has a version with no counting in it (`safe_iff`). One older proof
became shorter and lost its dependence on the axiom of choice. The
[lab notes](../../research/reflect/cubical/notes.md) record the attempt,
its cost and when it would be worth trying again.

## What we would ask next

If the extra detail we keep is expensive, which questions are worth
preserving room for? It matters whether the reader is trying to save
average work, avoid a catastrophic outcome, or preserve the ability to
ask a question nobody has yet thought of. We have deliberately left
that choice with the reader.
