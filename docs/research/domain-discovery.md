# Discovering a domain in conversation

*Research method under evaluation. Use what helps the inquiry. A glossary,
diagram or particular software architecture is optional.*

A DJ says **“Cue the other deck.”** A developer opens a list of functions
with *cue* in the name. Does the DJ want to hear that deck in the headphones,
or change where playback begins? What would be especially bad if the
software guessed wrong?

The answer determines which code to read, which effects to observe and
which theorem would be useful. This is where we want to bring
**domain-driven design (DDD)** into Elenchus.

## Three accounts of a domain

When two parts of a system seem to be describing the same event, try
the [paired observation practice](spellbook.md). Find a pair of traces
that look identical to one caller but demand different decisions from
another. Bring that pair to the conversation. Sharing data alone cannot
tell us which responsibilities ought to live together.

The *existing* domain is implicit in the software, data, workarounds and
practice we inherit. The *intended* domain is what people want to be able
to do, including deliberate changes. The *model* is our attempt to explain
enough of either one to reason and build. Keep a statement about one from
silently becoming a statement about the others.

For example, a reservation system may release stock immediately because
its original warehouse always had a connected scanner. A new warehouse
loads trucks offline. A developer could preserve every old test and still
answer the wrong question. The [reservation discussion](../discussions/requirements.md)
explores how to discover that missing assumption.

## Try the language on an event

Here is a way a practitioner and an agent might explore the DJ example.
The dialogue is illustrative. The [proving grounds](proving-grounds.md)
identify the source material for a real investigation.

> **Performer:** I need to hear the next track without changing what's playing.
>
> **Agent:** If I press Cue while the audience hears the left deck, should
> the right playhead move? Should the audience hear anything different?
>
> **Performer:** Leave both playheads alone. I meant the headphone switch.
>
> **Agent:** Then let's call this one “monitor the right deck.” When would
> you use the other Cue?

That last question is an Elenchus in miniature. The interviewer risks
losing a tidy account of what a word means in exchange for a better model.

| DDD practice to try | What it could reveal | How it could change a search |
| --- | --- | --- |
| Develop a shared language with the practitioner | “Monitor” and “return to cue” mean different actions | Search each family for its own observations and exceptions |
| Map bounded contexts, the situations in which a term has one meaning | Mixer routing and deck transport both use “cue” | Translate at the boundary and test what must remain untouched on each side |
| Lay out commands and domain events in time | A button press is a request. A change in monitoring is an outcome. A press can have no effect. | Generate repeated presses, holds, releases and interleavings with Play |
| Ask which changes must happen together | The selected deck's monitoring state and its reported status may have to agree at the point of observation | Test an invariant at that boundary before proposing how to group the state in code |
| Identify the core domain | The performer's ability to prepare a transition may matter more than matching every incidental detail of a control | Ask the performer which differences would spoil the transition and measure those first |

A name or module boundary is a clue. A bounded context earns its place
when it helps people predict a consequence, explain a disagreement or
change one concept without silently changing another. Giving every noun
its own service would itself be an expensive design choice.

## Turn the conversation into a claim somebody can break

Suppose the agreed operation is *monitor deck B*. A candidate rule in
plain language might be “Changing headphone routing leaves transport
alone.” That sounds clear until we notice that a running deck continues
to advance during the gesture.

A better experiment starts with two identical states. Apply the same
clock events to both, and the monitoring gesture to just one. Compare
transport after each event. Compare routing separately. Include a case
where the gesture must actually change routing. A disabled button could
otherwise pass the whole test.

In mathematical terms we are asking whether the two histories agree
**when viewed through the transport controls**, under the same timing
assumptions. A separate claim covers the requested change to monitoring.
A state-only application can test those state transitions. An audible
guarantee would require an additional observation of the audio path.

Now the model suggests useful work for a theorem explorer. Search for
the conditions under which operations commute, the state needed to predict
the next action, or the smallest exception to a proposed invariant. Ask
what happens if a relevant control is pressed while another is held.
The [conditional explorer](../spikes/conditional-theories/finding.md)
demonstrates that kind of search for a register. A DJ-specific adapter,
observations and proof model would be new work.

## Keep the smallest account that still explains the consequences

Start with a plain action table. Add a distinction when two histories
look identical in the table and a permitted next action separates them.
For each distinction, try removing it and ask what concrete prediction
now fails. For each proposed condition, look for a case it excludes even
though the intended behavior would still be safe.

For a small, fully enumerated system, we could make this precise. Group
states by what we can observe now. Split a group whenever a permitted
action leads two of its members to different observable groups. Repeat
until no such difference remains. Keep the sequence of actions behind
each split. If two groups can still be merged without changing any future
observation, the claim of minimality has failed. This reasoning assumes
a fixed set of legal actions and deterministic transitions. It would take
a new argument to extend it to an open-ended domain.

A smaller model can make a proof or an implementation cheaper. It can also
erase a person's only way to notice a mistake. Keep the adverse example
and the person who cares about it in view when simplifying. A model can
be smallest among the alternatives tried for a given purpose. Claiming
global optimality would require defining a cost, a search space and a
proof that nothing better exists in it.

## When to move the stake

| What the challenge reveals | What to revisit | What to preserve |
| --- | --- | --- |
| A valid input violates a promise people still need | Repair the implementation | The original promise and a failing example |
| The recording missed a state change or used the wrong clock | Repair the observation and repeat it | The suspect run and why it was misleading |
| A proposed restriction excludes a harmless case | Weaken the condition and recheck both directions | The case that was unnecessarily excluded |
| One word carries incompatible obligations | Split the contexts or change the representation | Both local meanings and a case where translation fails |
| The situation has changed, or affected people reject the old outcome | Ask who may revise the intention and what happens to existing users | The previous decision, objections, new authority and affected uses |
| Every proposed answer assumes knowledge nobody has | Reframe the question around what is knowable, when and by whom | The uncertainty and what would resolve it |

Until an authorized decision changes a commitment, measure the candidate
against the earlier one. A new promise deserves its own comparison.
An agent can propose a change and show its consequences. The person or
community with standing to decide may decline, defer, or supply an option
we never considered.

## Could we do just as well without DDD?

Give independent readers the same evidence and budget. One uses the
practices above. The other uses a plain action table. Freeze both models. Reveal the new input
sequences, record predictions of changed and unchanged fields, and allow
either reader to say when they cannot tell. Only then reveal the outcomes. Count time spent preparing materials, eliciting
answers, checking results and repairing the model. Ask a practitioner to
correct each explanation in their own words when one is available.

If both accounts predict equally well, prefer the cheaper one. If a
distinction improves the dialogue but adds nothing to a proof, keep it
in the conversation. Only repeated improvements on unfamiliar cases
would warrant making a practice routine.

[Research program](README.md) · [How human answers can change agent work](proving-grounds.md#intentionalagency)
