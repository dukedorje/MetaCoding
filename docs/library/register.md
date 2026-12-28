# When can I skip a write that changes nothing?

*Living Library · Route 02 · [Logbook](register-journal.md) · [Analysis practice](../research/spellbook.md)*

We wanted to avoid redundant work when the same value arrives twice.
A screen shows **A**. A newer write says **A** again. Can we skip it?

Imagine that the value is written on the front of a card and the time
of the winning write is on the back. A reader at the counter sees the
front. The person sorting the incoming mail needs the back.

## A letter arrives late

The [register](../../src/kernel/lww.ts) keeps the write with the latest
clock. Messages can arrive out of order. Start with A stamped 10.

| Delivery | Ordinary register | Skip equal values |
| --- | --- | --- |
| A stamped 20 | A, stamp 20 | A, stamp 10 |
| C stamped 15, delivered later | A, stamp 20 | C, stamp 15 |

The shortcut appears safe until the letter arrives. The register already
does the right thing. The shortcut is a proposed optimization we tested
outside it.

Try the [executable witness](../../research/reflect/register.ts) from the
repository root with `bun research/reflect/register.ts witness`.
It runs the same register twice. The second run omits a call when the
new value matches the current value.

## What does each observer know?

We gave the register four equally weighted cases. Each begins with A
at 10. Each ends with C stamped 15. The middle delivery varies.

| Middle delivery | Visible immediately | Did the middle write win? | Will C win? |
| --- | --- | --- | --- |
| A at 5 | A | No | Yes |
| A at 20 | A | Yes | No |
| B at 5 | A | No | Yes |
| B at 20 | B | Yes | No |

When the incoming value differs, the screen tells us whether the write
won. When it repeats, the screen tells us nothing about that decision.
The same two observations share one bit in the first context and zero
in the second. Across the equally weighted contexts they share half
a bit on average. Pooling all rows without context gives about 0.31 bits.

Suppose we keep only whether the payload repeated and what the screen
shows. Half a bit of uncertainty remains about C. Adding the result
of the middle write resolves it in this sample. That makes the result
look like an adequate substitute for storing the clock.

## A test the shortcut did not earn

Replay the experiment with a middle write stamped **12**. It wins,
just as the write stamped 20 did. If both carry A, the display, the
context and the result of the middle write all agree. Yet C at 15 wins
after 12 and loses after 20.

Even keeping the physical time can fail. The actual [clock comparator](../../src/kernel/hlc.ts)
breaks ties by a logical counter and then a replica identifier. In a
tie at physical time 15 and logical count zero, C from replica `m`
beats an earlier delivery from `a` and loses to one from `z`.

For the single question “Will this fixed write win?”, one bit can
encode the answer. For an arbitrary future write, the register uses
the entire winning clock. Read the comparator to see why that is
sufficient. A finite sample with a different clock on every row
would be weak evidence for the same conclusion.

## Where the abstraction leaks

The display can forget the clock when its entire job is showing the
current value. A component responsible for reconciling the next message
must still preserve the ordering information. If repainting is the
expensive part, consider skipping the repaint after applying the write.
First check whether a caller also observes notifications or acceptance.

This is one productive reading of “every abstraction leaks.” Ask
**which distinction was hidden, which observer needs it, and what
next event makes it visible?** Sometimes the answer is to keep one
piece of state and give two callers different views of it.

[Route 01](balance.md) reached a related conclusion when a later
withdrawal exposed a missing step number. Here it was an older message
arriving late that exposed a missing clock.
