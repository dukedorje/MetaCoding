# MetaCoding — design and use

MetaCoding helps developers and agents find the code a change affects.
Our research asks what those callers depend on and how to check that a
replacement preserves it.

## Start here

- [Vision](VISION.md) — discovering the rules behind working code.
- [Discussions](discussions/README.md) — what you can try today, how the two searches work together, and where they could lead. Includes a starting prompt for agents.
- [Tool reference](design/mcp-surface.md) — what you can query today.
- [Decision brief](briefs/interpretations.md) — when can a developer reuse an implementation?
- [Proposed architecture](design/interpretations.md) — how to compare behavior and replay the experiments.
- [Conditional theory exploration](spikes/conditional-theories/finding.md) — how search, AI suggestions and Lean proofs worked together on a real example.

## Foundation

SCIP supplies resolved symbol relationships, LSP supports live language-server
queries, Tree-sitter extracts syntax structure, and SQLite FTS5 covers identifiers,
strings and comments. The embedded ladybugdb graph stores typed relationships.
Optional analysis lanes have their own prerequisites; extraction coverage varies
by language and index health.

The core MCP surface includes `graph_neighbors`, `graph_implementers`,
`graph_callers`, `graph_diff`, `code_search` and `graph_cypher`, plus live LSP
tools. Compose traversals with `graph_neighbors`; `graph_path` is not a shipped
tool. See [the actual tool surface](design/mcp-surface.md).

The local index and queries work without sending source code to a remote
provider. Optional offline labeling can use a remote provider.

## Reference and research

- [design/architecture.md](design/architecture.md) — extraction/query architecture.
- [design/schema.md](design/schema.md) — graph/FTS schema design; consult current
  types and tool discovery when historical sketches differ from implementation.
- [design/storage-integration.md](design/storage-integration.md) — embedded graph
  and FTS storage, lifecycle and compatibility.
- [design/build-plan.md](design/build-plan.md) — original MVP build plan.
- [notes/](notes/) — working notes and historical experiments.
- [research/paper-2601.08773v1.md](research/paper-2601.08773v1.md) and
  [research/prior-art.md](research/prior-art.md) — motivation and comparisons.

## History and existing tools

The [CTKR retrospective](research/ctkr-retrospective.md) covers what we tried,
what helped with the farmOS port and why the direction changed.

- [Structural analysis](design/ctkr.md) and [batch commands](../ctkr/README.md)
- [Names and compatibility](design/structural-analysis-terminology.md)
- [Artifact formats](design/ctkr-artifacts.md) and [additional schemas](design/ctkr-l3-artifacts.md)
- [Original research plan](design/ct-pipeline.md) and [theoretical background](design/category-theory-research.md)

## Operating principles

- Prefer deterministic extraction and explicit evidence over inferred relations.
- Distinguish missing index coverage from an absence of dependencies.
- Return source locations, mapping ambiguity and measured coverage.
- Use graph algorithms for the questions they answer; verify behavior separately.
- Keep theory experiments optional. Promote them only with task evidence against
  simpler methods using comparable data and budget.
