# A Reflect program examines its own synthesizer

**Our intention is to spend less work producing exactly the same checked
rewrite.** A candidate that changes the question, omits its evidence or
weakens the check does not qualify. A caller that requires identical
syntax, fuel exhaustion or intermediate events needs a different study.

We picked an expensive operation in the existing balance synthesizer.
[condense.hom](condense.hom) reads a quoted balance program, walks its
syntax to calculate a bound, and runs a general interpreter once or twice.
Could it exploit the structure of the programs it already understands?

## Run it

Follow the [lab setup](README.md#try-it). From this directory run

```sh
./lab.sh diagnose
./lab.sh improve +7 -5 -9 +1
file=$(mktemp)
./lab.sh successor > "$file"
./lab.sh reuse +7 -5 -9 +1 < "$file"
./lab.sh self-test | diff -u self-evidence.txt -
```

The input `+7 -5 -9 +1` becomes `-7 +1`. Both synthesizers return
the exact same four-part report. It contains the replacement's quoted
tree, withdrawal bound 14, answer 1 at zero and answer 8 at 14.

`diagnose` runs the experiment. `improve` repeats selection and compares
both versions on one input, also running budget controls. `successor`
writes the proposed Reflect application as JSON data. `reuse` checks
that the whole quote matches a known driver and engine, runs that
program and checks its output again. This avoids running the search on
every use. The quote is a program, not authorization or proof of how
it was selected. All three known engines are eligible for reuse. The
original `optimize` command stays available as a baseline.

## What changed itself?

The synthesizer is a closed Reflect application. Its template applies
[a driver](self.hom) to the engine. The host builds the program by
applying that template to a literal containing the template's own
quotation. In Reflect's data representation the complete form is
`[0, template, [2, template]]`. The diagnostic request supplies measured
costs, a reference interpreter tree and replacement builders. The program
already carries its own template. No request supplies its self-description.

The driver walks the code of the engine in its template, skipping
literals. It detects one embedded interpreter subtree. That counts
syntax sites, not dynamic calls. The same site can be called at multiple
inputs. It chooses the cheapest supplied builder by aggregate training
fuel, keeping the earlier entry on a tie. It extracts its existing learned
arithmetic rule, applies the new builder to that same rule and constructs
the complete successor, including the successor's own quotation.

[The host](Diagnostic.lean) checks the count, price, stable minimum and
complete tree against the measured offers. It decodes the emitted program
and runs it before export. This is deliberately redundant. If the guest
lies, the run fails instead of silently falling back to a host solution.

An independent Fable review caught a bad assumption in the
[first pass](https://github.com/WorldTreeNetwork/MetaCoding/blob/9d5db1c/research/reflect/self.hom).
The old selector stopped whenever it found zero interpreter sites.
That would keep the probe engine even with the cheaper fused one on
offer. The old second pass could only confirm its own stopping rule.
We removed that pass. Counting sites is now diagnostic only.
`./lab.sh controls` starts from the site-free probe engine, checks the
improvement, exercises a tie and challenges the validator with a false
site count, unmeasured price, slower winner and unauthorized quote.

The driver performs inspection, selection and program construction in
Reflect. We supplied the alternatives. The host runs and measures the
trials. It also supplies the executable [synthesized arithmetic rule](Discovery.lean)
and independently validates every result. The program cannot rewrite
the judge or install itself. We have not automated inventing the engines
or recursively changing the search policy.

## What earned the improvement?

We fixed the observation, price, cases and tie rule in
MetaCoding-klkv before measuring candidates. Training used the empty
chain, `+7 -5 -9 +1`, `-3 +8` and eight repetitions of `-1 +1`.

| Engine | Work | Training fuel |
| --- | --- | ---: |
| [Original](condense.hom) | General interpretation of quoted code | 16,790 |
| [Probe](condense-probe.hom) | Interpret just the two operations in this fragment | 6,998 |
| [Fused](https://github.com/WorldTreeNetwork/homoiconic/blob/c171434bf2ed37c0f57e52fdfff35c5d123d3557/examples/condense-fused.hom) | One traversal for the bound and both answers | 3,917 |

The key observation is that a starting balance covering all withdrawals
makes every withdrawal affordable. The final balance at that input is
exactly the sum of deposits. The fused scan carries this sum, the sum
of withdrawals and the running result from zero. All engines still
apply the supplied arithmetic rule.

The [independent replay](self_test.py) checks the saved quote, exact
output and price thresholds. Across 23 cases outside selection, including
the old A/B/C examples and 16 seeded histories, the successor used
90,317 fuel compared with 406,278 originally. It won all 23. These
were known research examples and generated cases, not a blind study.

The revised diagnostic cost 135,998 fuel. This includes 27,705 for
measuring three candidates, 104,376 for inspection and proposal, and
3,917 for replay. Saving 12,873 per four-program batch would repay those
charges after **11 further batches** if the result
were reused. This excludes host work, compilation, proof checking,
transport, candidate development, the additional evaluation cases and
negative and budget controls. It is
a machine-fuel estimate. Inspection and proposal together
cost much more than measuring the candidates. That is a new target.

### A reversal we kept

With a single deposit of `2^512` the winner spends 2,976 fuel against
2,937 for the original. The first scan adds a large integer twice.
A [retrospective fourth candidate](condense-reuse.hom) reuses the result
when no withdrawals have occurred. It costs 2,454 there but loses to
the fused engine on 64 repetitions of `-1 +1`. Use `stress` to compare
all four on a new chain. Only the first three competed in selection.

A different observation also reverses the verdict. At a budget of
828 on the opening example the successor finishes but the original
needs 3,365. A caller that observes exhaustion can tell them apart.

## What the proof covers

The independent [Transform library](https://github.com/WorldTreeNetwork/homoiconic/blob/a637407fcb952b4687aa7c2eaaa257d03fd533d3/docs/TRANSFORMS.md)
lives in homoiconic. Its direction of dependency matters. It can
validate the quote and report without installing MetaCoding or trusting
a search procedure.

- `upper_probe` proves the arithmetic shortcut for all balance programs.
- `receipt_iff` binds acceptance to the source quote, exact canonical
  replacement and both probe answers. `checked` connects it to
  `certify_sound` and `certify_priced` for every natural input at every
  interpreter depth, with sufficient fuel.
- This experiment checked a result **when accepted**. The
  [next study](transfer.md) proves the bare fused guest and the
  direct generated engine for arbitrary chains. The wrapper and other
  implementations still require separate checks.
- The Lean proofs concern the modeled arithmetic machine and its data.
  The native compiler, surface reader and JSON transport remain trusted.
  Use small local inputs. The reified-data interface is not a network
  service.

### Why code as data helps

In [Meaning.lean](https://github.com/WorldTreeNetwork/homoiconic/blob/a637407fcb952b4687aa7c2eaaa257d03fd533d3/kernel/Transform/Meaning.lean)
Lean proves both round trips between **classes of programs agreeing on
every final balance** and two-number summaries. Combining summaries
corresponds to concatenating programs. The empty chain and adding zero
belong to one class, yet their quotes differ. No function of that class
can always recover the input quote. Keeping the quote allows the program
to inspect precisely what was forgotten when comparing answers.

The [separate cubical experiment](../../docs/spikes/compare-antt/finding.md)
uses AnTT to transport laws across an equivalence of representations
after proving compatibility of the operation. Here the many-to-one step
is choosing an observation and grouping programs by it. The two-way
correspondence is between those classes and summaries. The new library
proves it in Lean and does not rely on a univalence axiom.

## Which question comes next?

Can we make inspection itself cheaper without changing the winner,
tie order, observable evidence or ability to detect a bad proposal?
Start by measuring how often inspection revisits the same code. Test
whether sharing a summary of a subtree is safe when the engine or
objective changes. Keep the [earlier lesson about withdrawal](withdrawal.md)
in scope. A cached decision is only as good as the premises that survive.
