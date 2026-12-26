---
spike_id: library-dissent
hypothesis_id: null
source_synthesis: null
run_at: 2026-12-26
time_spent_min: 15
verdict: go
version-pinned: null
---

# Spike: retain incompatible meanings and a changing permission

## Claim Tested

An entry can retain incompatible meanings and a contributor's changing permission without losing a valid argument.

The exercise uses the reservation hypothetical in `docs/discussions/requirements.md`: 16 on hand, 6 still held, 4 shipped. It is labelled fiction. It is not a warehouse record and not consent.

## Minimal Test

`check.py` builds two accounts. Floor lead: available = on_hand − hold = 10; counts do not travel. Planning lead: available = on_hand − hold + expected_inbound = 14, and the added 4 is a hypothesis; figures travel only inside a cooperative audience. A later floor note says the units on the truck are not incoming stock. A derived sentence, "promise the remaining six to the next customer immediately," cites both accounts. The floor lead then sets sharing to no derivatives.

One arm merges to a single glossary slot (last writer wins, objections dropped). The other keeps attributed entries. Replay with `sh repro-command.sh` from this directory. Python 3 standard library only. No network.

## Evidence

`evidence.log` is the run. Both attributed values remain, 10 under `on_hand - hold` and 14 under `on_hand - hold + expected_inbound`. Floor hold policy stays with floor-lead. Inbound stays with planning-lead. Neither account is recorded as the decider who may promise the six.

The merged slot ends as the planning definition and the value 14, with an empty objection list. The floor reading is gone. The same slot accepts a retranslation that publishes 14 under `on_hand - hold`. The attributed store rejects that swap because the planning entry's definition does not match.

Floor counts do not travel. Planning figures travel to the cooperative audience only when the planning lead's grant is not marked simulated. A simulated yes is refused. A grant from the floor lead does not move planning figures.

After withdrawal, `deriv-promise-six` is `quarantined` and its body is null. Both objections remain. The correction entry remains addressable. An uncontrolled copy is `not_held`, payload still present, trust `untrusted`. A check that recall erased the copy fails on purpose: recall is not erasure.

## Verdict: go

Inside this synthetic model, attributed accounts keep both meanings, apply a tighter sharing rule to a derivative, and keep the objections. A merged glossary does not. The result is an executable model written for this spike, not a measurement of a live library.

## Limits

- Quarantine does not reach a copy the registry never held. A steward still has to treat that copy as untrusted by some channel outside the model.
- No account in the model is allowed to decide the promise to the next customer. That decision is open.
- The model does not create real consent. A simulated token stays false. Nothing here is legal advice or a disclosure of real stock.
- Last-writer merge is one canonical design, not every possible glossary.
- The two packets in `packet/` are challenge scenarios. Each includes background that exposes information missing from the retained object. See the subsequent independent readings below.

## What a steward must still decide

Whether the remaining six may be promised, whether the planning hypothesis is adopted, whether any real person has granted sharing, and what to do with copies the store cannot recall.

## Two fresh readings after the initial check

Two separate AI readers received only their own packet in one pass,
with the same 160-word limit. Both declined to infer who could promise
the six units and both rejected simulated consent. Neither result is
evidence from an actual steward.

The reader of the merged packet could recover both original definitions
from the **background**. They could not see the order of updates clearly
enough to say which value survived. The program fixes planning as the last
write, so 14 is a consequence of that choice. The attributed reader
recovered both objections and pointed out that knowing an outside copy
exists also depended on the background. A token and a standing restriction
can conflict, leaving an authority question the model cannot settle.

Both readers challenged the test itself. To measure unaided recovery,
hand a new reader only the exported artifact, without its backstory. The
present result is a property of two local representations. It does not
show how often people recover the missing context or how a real community
would resolve a disagreement.

### A second test with the backstory removed

Two more one-pass AI readers received only the respective outputs from
`REPORT`. One received `merged_readings`. The other received
`attributed_readings`, `quarantine` and `uncontrolled_copy`. Each had
80 words to state the readings, who can promise the six, what may travel
and who may correct. The first recovered 14 and its definition. The
second recovered 10 and 14 with their distinct owners and meanings.
Both withheld authority to promise the six. Neither could establish
sharing or correction permission from those outputs alone.

The full fixture holds rules absent from the exported readings. Even a
quarantined entry retains an objection containing a floor count. Treat
this report as internal synthetic evidence. Suppressing the derivative
body does not show that a public export respects the sharing boundary.
A steward would need to review objections and derived metadata as well.

After a mutation test, the local registry now reads each cited account's
sharing status before suppressing a derivative. The checks contrast the
same draft before and after withdrawal, an unrelated draft, a missing
consent field and a changed audience. Keeping a draft in the local fixture
grants no authority to act on it.
