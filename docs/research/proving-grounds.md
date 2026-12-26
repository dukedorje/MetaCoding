# Three places to challenge the same idea

“Both versions give the same result.” A performer can expose the next
gesture we forgot. An interpreter can expose the cost we forgot. A person
directing several agents can expose the decision we never had authority
to make.

These projects have distinct purposes and owners. We are proposing a
research relationship. They remain separate repositories. The references
below identify what we inspected on 26 December 2026. The examples can
be read without access to the other checkouts.

## HeyDJ

**Which clock does the performer depend on?**

HeyDJ studies the behavior of DJ controls and implements its own model.
Its evidence sheets distinguish sourced and estimated values, open
questions, observed scenarios and the behavior implemented in the meantime.
A limitation in a tool like REA is itself important evidence. A static
reading can suggest that a control has two paths. Only a suitable
observation can tell us which path a particular gesture took. Slowing a
gesture down to observe it can change its meaning.

The first challenge to a simpler loop implementation is the word *position*.
At an exact forward loop boundary, the visible counter wraps to the start.
Under a pre-existing loop, the hidden slip counter can retain the end.
Both can describe the same phase. A client that reads the actual coordinates
can distinguish them.

### A result that changed the question

A second challenge concerns time. We tried replacing two processing calls
with one call covering the same number of samples. In the local HeyDJ
working tree, we used the synthetic 120 BPM test row at 44,100 Hz, pitch
one, no bend or sync, sample 1 as the start and a 1/32-beat loop. The end
was sample 690. Each run started from a fresh deck.

| Input path | Calls to the transport update | Position in source samples |
| --- | --- | ---: |
| One direct call | 1378 | 689.9999999999998 |
| Two direct calls | 689, 689 | 1 |
| One frame of 1378 samples | 512, 512 | 335.9999999999999 |
| Two frames of 689 samples | 512, 512 | 335.9999999999999 |

On the two **direct** paths, doubling the loop length and advancing another
100 samples gave approximately 790 and 101. A tiny rounding difference
near the endpoint became consequential after a later action.

On the two **frame** paths, the scheduler retained 354 unprocessed samples
and dispatched the same two blocks. Comparing a frame with a direct call
would mix different amounts of processed time. This is a counterexample to
a proposed shortcut. It establishes no audible defect or failure in the
frame scheduler.

**What we ran.** We compiled the Svelte deck module in memory with Bun
and Svelte's `compileModule`, supplied the row above, called
`loadSelectedRow`, set the position and loop size, then used `pressLoop`
and `togglePlay`. The direct paths called `advanceTransport`. The frame
paths used `createTransportStream(advanceTransport)`. No audio device or
external DJ program was exercised.

**Provenance.** HeyDJ HEAD was `828b175`. The observed sources included
uncommitted work. These Git blob IDs identify the bytes we read and may
be unavailable from a fresh clone.

| HeyDJ file under `src/lib/deck/` | Local blob |
| --- | --- |
| `deck-state.svelte.ts` | `006d40f0244535439baf5438cbbcc9d3e7e32b68` |
| `transport-clock.ts` | `05a44f97d1542024443b21855257bac26a968559` |
| `loop-state.spec.ts` | `3578480f2cb6bc4dfe04c253478c51357aa71e29` |
| `slip-state.spec.ts` | `25a8eb4833b341e284fccdf5bcf688b3f6228d6f` |

The evidence convention is in `openspec/specs/evidence-sheets/spec.md`.
A new investigation should record its own revision and input. The
[integer model below](#a-small-proof-you-can-recheck) is available even
when that working tree is gone.

**What would matter next?** Find a sequence a performer can actually
produce. Vary the next gesture, including a resize, a direction change
and a pause. Ask whether phase, exact coordinate, audible continuity or
the next cue is the intended promise. Each answer suggests a different
test. A native observation, a HeyDJ observation and a model theorem
belong in three separate records.

## Reflect

**Can an interpreter help discover a better implementation of itself?**

In `homoiconic` at `3122521`, `kernel/Reflect/Correctness.lean` proves
`reflective` and `tower`. Programs can be represented as data and interpreted
at successive levels while preserving the specified direct evaluation
outcome. The mathematical setting lets us follow a claim unusually far.
It also gives us a precise place to ask what the claim omits.

An interpreter can compute the same answer and run out of steps before
delivering it. In one exploratory run of the existing host binary,
`examples/append.hom` returned `[1, 2, 3, 4]` directly with 500 steps.
At interpreter depth one it exhausted that budget. At 10,000 steps both
returned the array. The binary was already present and its build provenance
was unverified. The run used `host/out/run --interp=0 examples/append.hom 500`
and the corresponding `--interp=1` invocation. The observed binary's SHA-256
was `65be180e8ee2ce0673d6321d6786618b11896deea4b1c98f78dbbff28e3cd957`.
Treat this as a lead to reproduce with a pinned build.
The argument for a separate resource test stands even if the numbers change.

### A comparison worth making

The ordinary runner can cap its cost query at one more than the remaining
budget. See `runPriced_eq_within` in `kernel/Reflect/RunUntil.lean`.
There is a subtle second question. How much work does it take to find out
that a step is unaffordable?

At this revision, `kernel/Reflect/Arith.lean` uses a length-based charge
for text and code conversions. Compare computing the full length and then
capping the answer with counting only enough cells to settle affordability.
Try a third representation, such as a stored length, and include what it
costs to keep that information correct. A proof of equal charges alone
allows an implementation that walks the entire rejected input.

A convincing result would include the step and space outcomes, a bound
on the work of the cost query, inspection of the compiled caller and
measurements on real workloads. Check tiny inputs that can afford the
step as carefully as large ones that cannot. The [local Lean study](../spikes/compare-lean/finding.md)
shows one way to check a compiler substitution. Its result says nothing
about speed.

### A platform for recursive experiments

Start with a Reflect program whose job is to choose the next input that
might separate two candidate implementations. Let it read its own
representation and the counterexamples it missed. A successor can propose
a different choice rule. Then let that successor propose another revision.

Keep three comparisons in view. What did the original do? What could it
do with just a memory of old answers? What would ordinary enumeration
accomplish for the same total budget? Give a separate reader control of
the unseen cases, costs and conditions for reverting. Include the cost of
creating and checking successors.

If a gain disappears when old answers are withheld, we may have discovered
a useful cache. If it survives new problems, we have a reason to investigate
a better search procedure. Reflect's ability to interpret itself establishes
neither result in advance.

## intentional.agency

**How can a person steer an inquiry without having to run every experiment?**

The project at `2f392c9` describes a conductor who can stay with an intention
and drill down into work across repositories. See `docs/vision.md` and
`openspec/specs/workspace-member/spec.md` there. The following is a proposed
interaction to try on paper. It describes no deployed integration.

Imagine the intention is “Keep the next gesture predictable while we make
the deck more efficient.” An agent proposes combining blocks. Another
agent finds the loop example. A proof of the frame scheduler succeeds.

What should the conductor see?

> **The next gesture can change the answer.** Two direct updates and one
> combined update land nearly a loop apart after a resize. Normal frame
> delivery agreed. Does the promise cover direct processing calls too?
> We can keep the current path, narrow the proposed optimization to frame
> delivery, or look for a different account of what a performer notices.

A person might say “Keep both paths compatible,” “Only frame delivery is
public,” or “Neither. I need a guarantee about the next audible beat.”
The last answer changes the model and the evidence needed. No state-only
test can close that question.

A conductor should be able to see the old commitment, the observation,
the competing proposals and who can authorize a change. An answer could
release an experiment, stop a replacement, redirect a proof or leave a
decision open. An unrelated investigation can continue. If an answer
changes later, earlier work should remain readable with its original
premises.

Try this with two agents holding different pieces of the same problem.
Give one stale context. Can they tell which work to revisit and which to
leave alone? A finished run with a human decision outstanding is the
simplest case that should still look unfinished.

## A small proof you can recheck

This Lean 4.35.0 example uses exact whole samples and a fixed loop.
The first result identifies when two counters agree in phase and differ in
coordinate. The second concerns regrouping input to a fixed-block scheduler.
Neither justifies coalescing the processing calls. Run the block with
`lean +leanprover/lean4:v4.35.0 --stdin` through elan.

```lean
/-
  Two small models for discussing a transport optimization.
  Check with Lean 4.35.0. No dependencies beyond Lean core.

  d counts whole samples forward from the start of a fixed loop of width w.
  The visible counter uses the start on a positive exact lap. The hidden
  counter uses the end. "phase" forgets the distinction. "boundary" says
  exactly when a client reading the raw coordinates can see it.

  This model excludes fractional samples, changes to the bounds, floating
  point rounding and reverse playback. It proves no claim about the
  source of HeyDJ or the program it was compared to.
-/
def visible (w d : Nat) := d % w
def shadow (w : Nat) : Nat → Nat
  | 0 => 0
  | n+1 => n % w + 1

theorem phase (w d : Nat) : shadow w d % w = visible w d := by
  cases d with
  | zero => rfl
  | succ n => exact Nat.mod_add_mod n w 1

theorem boundary (w d : Nat) (hw : w > 0) :
    shadow w d ≠ visible w d ↔ d > 0 ∧ w ∣ d := by
  rw [Nat.dvd_iff_mod_eq_zero]
  cases d with
  | zero => simp [visible, shadow]
  | succ n =>
    have h : (n+1) % w = (n % w + 1) % w := (Nat.mod_add_mod n w 1).symm
    simp only [shadow, visible, h]
    have lt := Nat.mod_lt n hw
    by_cases edge : n % w + 1 = w
    · rw [edge, Nat.mod_self]; omega
    · rw [Nat.mod_eq_of_lt (show n % w + 1 < w by omega)]; omega
#print axioms boundary
#print axioms phase
#eval [88199,88200,88201,176400].map fun d => (10000 + visible 88200 d, 10000 + shadow 88200 d)

/-
  At the input to the scheduler, pending is the number of samples carried
  from the previous frame. The result is (number of fixed blocks, remainder).
  No intervening user actions. All arithmetic is on natural numbers.

  Every emitted block has the same size. This count equality therefore
  determines the sequence of block sizes. It says nothing about merging
  two calls to the underlying state update into one larger call.
-/
def deliver (samples : Nat) := (samples / 512, samples % 512)
theorem frame_batches (pending a b : Nat) :
    let one := deliver (pending + a)
    let two := deliver (one.2 + b)
    (one.1 + two.1, two.2) = deliver (pending + (a + b)) := by
  simp only [deliver, Prod.mk.injEq]
  constructor <;> omega
#print axioms frame_batches
#eval deliver 1378
```

[Research program](README.md) · [Domain discovery](domain-discovery.md) · [Living Library](../discussions/living-library.md)
