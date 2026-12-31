---
spike_id: atlas-format
hypothesis_id: H1
source_synthesis: openspec/changes/add-atlas/design.md
run_at: 2026-12-31
verdict: revise
---

# Spike: does the draft atlas format hold what two spikes already proved?

## Claim Tested

The draft entry format in `openspec/changes/add-atlas` holds every row of
the [proof-boundary](../proof-boundary/finding.md) Obligations table and
every claim in the [compare-lean](../compare-lean/finding.md) finding
with no free-text escape field.

## Minimal Test

Each row was written as an entry by hand against the draft, before any
checker code. A row counts as held when every part of it lands in a
field the checker could test. No tool was run. The source files read
were `proof-boundary/src/Phase.lean`, `proof-boundary/src/Lib.antt`,
`proof-boundary/mutant/src/Lib.antt` and `compare-lean/src/Compare.lean`.

## Result

The claim is false as stated. Ten rows or fields did not fit.

| # | What did not fit | Change to the format |
| --- | --- | --- |
| 1 | Neither spike states that the mapping sends start to start. `Phase.lean` has no start at all, only `reset`. The draft would report both isomorphic edges `incomplete`. | The seed adds a start declaration and a start lemma to each Lean file. The format keeps the start obligation. |
| 2 | Hand-written line spans and blobs. A span goes wrong the first time a line is added above it, and a blob typed by hand proves nothing. | A citation is a file and a declaration name. The checker finds the span. Blobs are written by replay only. |
| 3 | `tick_comm` relates `tick` to `tickB`. The draft obligation named the source step only. | An obligation names the source step, the target step and the proof. For isomorphic and projection edges every target step must be reached by some source step. |
| 4 | The swapped weights are refuted two ways. Lean admits a theorem that the mapping fails, `wrong_translation_fails`. AnTT rejects a file that claims it commutes, `false-comm`. | Two kinds of witness. One is a declaration that must be admitted. The other is a project that must be rejected with a stated message. |
| 5 | The draft asked a projection for "a merged pair and the continuation that separates it". For a real projection no continuation can separate a merged pair through the shadow's reads. `due_separates_after_two` is the opposite case. It shows the `due` read is not enough state to carry `tick`. | A projection needs proof that it reaches every shadow state, a merged pair, and what tells the pair apart, which must be a read the shadow does not keep. The `due` case becomes a refuted view with no target machine. |
| 6 | The number of surviving mappings has nothing to cite. It is a counting argument. | Left out of the format until a search tool computes it. |
| 7 | `stream_batch` is proved for the rank fold, not from the laws alone. No structure-level proof exists anywhere in the repository. | A structure holds named laws. Proved results live on the machine. A structure with no cited result reports `declared`. |
| 8 | `Phase.lean` and `Lib.antt` each define the phase machine. They are two transcriptions, and nothing proves them the same. | One machine entry per transcription. The AnTT edge is its own entry and carries the use-as-equality evidence. |
| 9 | The generated-C rows, where `caller` runs the phase step and `callerPlain` does not, are about which code runs. | No field. This belongs with the anchor and is left to the finding. |
| 10 | Two seeds from the proposal cannot be written. History to summary cites `summarize_append`, which lives in the pinned external kernel. Register to displayed value has traces and no proof that the mapping keeps the steps. | Both are deferred. The seed is the phase and rank machines, in Lean and AnTT. |

## What held

The five-list machine entry, one obligation per step and per read, both
round trips for an isomorphic edge, the refuted mapping kept as its own
entry, the fits edge with one proof per law, and derived line counts.

## What this does not show

Only two spikes were tried, both small and both written by us as the
specification. Nothing here tests the format on a machine carved from
code we did not write, on an embedding, or on a projection with a
proof behind it. The repository has no proved projection yet.
