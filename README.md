# MetaCoding

**What must stay true when we change this program? Who would notice
if we were wrong?**

MetaCoding builds a local code graph for developers and AI coding agents.
Find who calls a function, which classes implement an interface, or how a
request reaches the database. Follow those connections back to the people
and decisions that give the code its purpose.

We call the practice behind our [research](docs/research/README.md)
**Elenchus**. State what you think the program does. Invite someone fresh
to find the case that would change your mind. Then decide together whether
to revise the code, the rule or the question.

[What survived our first 17 studies?](docs/research/results.md) Try the
[offline conductor](docs/spikes/conductor-rehearsal/index.html), replay
the experiments, and see why a faster search sometimes found the wrong
answer sooner.

[Try the Reflect lab](research/reflect/README.md). Ask a hidden program
one question, see what follows, or run a [synthesizer that examines its
own engine](research/reflect/self-diagnosis.md) and emits a successor.

[Read the vision](docs/VISION.md) · [Try an example](docs/discussions/try-it.md) ·
[Explore the Living Library](docs/discussions/living-library.md) · [Install](#install)

The [code analysis spellbook](docs/research/spellbook.md) shows how
to challenge a proposed abstraction with paired traces. Try it on
[a write that appears to do nothing](docs/library/register.md).

## How it works

Five complementary lanes feed one embedded graph store:

| Lane | Purpose |
|---|---|
| **SCIP** | resolved symbol graph for committed code (TS / Python / Java / Go) |
| **LSP** | live overlay for dirty buffers and SCIP-missing languages |
| **Tree-sitter** | universal fallback; configs; pattern queries; bootstrap |
| **SQLite FTS5** | string DI, reflection, ORM table names, route literals — the AST blind spots |
| **Joern** (opt-in) | interprocedural dataflow / taint, on demand |

All five write into a single [ladybugdb](https://github.com/ladybugdb/ladybugdb)
graph (the maintained Kùzu fork) plus a SQLite FTS5 sidecar. One process,
two files on disk, no servers.

Agents can query the graph and search source through MCP. Start with
`graph_callers`, `graph_implementers`, `graph_neighbors` and `code_search`.
Call `describe_api` for the live list or see the [tool reference](docs/design/mcp-surface.md).

## Status

Phases 1–4 of the build plan are wired and exercised by a smoke
gauntlet:

- Tree-sitter extractor (TS + Python), SCIP loader (TS + Python), LSP
  overlay (multilspy-style), FTS5 sidecar with a code-aware splitter.
- ladybugdb store with a single swap-boundary and the Bun finalizer
  mitigation lifted from Dreamball's spike (see
  [storage-integration.md](docs/design/storage-integration.md)).
- MCP server (stdio transport): seven core graph/FTS tools, four live
  LSP tools, and `ctkr.*` structural-analysis tools over derived corpus
  artifacts. Call `describe_api` for the current list and compatibility aliases.
- Incremental re-indexing keyed on AST hash; file watcher; branch
  auto-detect.
- `metacoding export` dumps the graph to JSONL for downstream analysis.

## Discovering what a change must preserve

Two implementations can store the same value and disagree about whether
a write succeeded. Our [offline experiments](docs/spikes/conditional-theories/finding.md)
use examples to find such differences, search for rules that explain them
and check those rules in Lean. The [proposed design](docs/design/interpretations.md)
explains which claims still need evidence from the running program.

The [discussions](docs/discussions/README.md) connect a warehouse report
to a text editor. Our [three proving grounds](docs/research/proving-grounds.md)
ask what we can learn from HeyDJ's controls, Reflect's executable mathematics
and the human decisions we want to explore with intentional.agency.

## Install

MetaCoding is a [Bun](https://bun.sh) program — install Bun ≥ 1.1 first,
then install globally:

```bash
bun add -g @identikey/metacoding
metacoding --help
```

If `metacoding` isn't on your PATH, add Bun's global bin folder:

```bash
export PATH="$HOME/.cache/.bun/bin:$PATH"   # add to ~/.zshrc / ~/.bashrc
```

> `bunx @identikey/metacoding ...` is **not** supported — bunx skips the
> `optionalDependencies` and lifecycle scripts that ladybugdb's native
> binary depends on. Use `bun add -g` instead.

Wire it into Claude Code from inside a repo you've indexed:

```bash
metacoding index . --scip                       # indexes into XDG data dir (~/.local/share/metacoding/<repo-id>/)
claude mcp add metacoding -- metacoding serve   # writes .mcp.json
```

`--scip` needs no extra setup: the `@sourcegraph/scip-typescript` /
`scip-python` indexers ship as dependencies, so a global install already
has them. (To override with your own, `bun add -g` them onto PATH.)

Rust (a repo with a root `Cargo.toml`) is indexed with `rust-analyzer scip`,
which comes from rustup rather than npm: `rustup component add rust-analyzer`
— for the toolchain the repo's `rust-toolchain.toml` pins, if it has one
(`metacoding doctor` checks). rust-analyzer names symbols by module path; the
loader rebuilds them under the file (`src/shapes.rs::Circle::unit`, impl members
under their self type) so they merge with the tree-sitter Rust nodes, and turns
`impl Trait for Type` into IMPLEMENTS edges.

Equivalent hand-rolled `.mcp.json`:

```json
{
  "mcpServers": {
    "metacoding": {
      "command": "metacoding",
      "args": ["serve"]
    }
  }
}
```

`metacoding serve` resolves `--data-dir` using the same order as `index`:
`--data-dir` flag first, then `./.metacoding/` if it already exists (legacy),
then the XDG per-repo location (`~/.local/share/metacoding/<repo-id>/`).
`--workspace` defaults to `.`.

### Give Claude the `/metacoding` skill

The MCP server exposes the tools; the bundled skill teaches an agent *when
and how* to reach for them. Install it once per machine:

```bash
metacoding install-skill        # copies the skill into ~/.claude/skills/
                                # (or --dir <path> for another harness)
```

Then restart Claude Code so `/metacoding` registers. Or install it as a
plugin without a global binary:

```
/plugin marketplace add WorldTreeNetwork/MetaCoding
/plugin install metacoding
```

## Quick start

```bash
# Index a codebase (writes to XDG data dir by default; adds SCIP resolved edges)
metacoding index . --scip

# Watch for changes (incremental re-index)
metacoding watch .

# Serve over MCP (stdio) — point Claude Code at this
metacoding serve

# Ad-hoc Cypher (escape hatch — prefer the typed MCP tools)
metacoding query 'MATCH (n:Symbol) RETURN count(n)'

# Dump the graph to JSONL for ctkr / external analysis
metacoding export ./out
```

Data dir resolution order: `--data-dir <path>` wins; then `./.metacoding/` if
it already exists (legacy, keeps existing installs working); otherwise
`$XDG_DATA_HOME/metacoding/<repo-id>/` (default
`~/.local/share/metacoding/<repo-id>/`), where `<repo-id>` is a 12-char
sha1 of `remote.origin.url` (or the repo toplevel for remotes-less repos),
shared across all worktrees of the same project. `metacoding index` prints
the resolved `dataDir` in its JSON output. `--workspace` (for `serve`)
defaults to `.`.

### Navigate one package at a pinned revision

Run `metacoding index-package . src/packages/example --commit <sha>` to build a TypeScript/JavaScript package in a private checkout. The command returns its artifact path, Git revision, compiler version and document coverage. Repeating it reuses the cache. Supply the same workspace and data directory to the MCP server. Use `--force` to rebuild.

Use `source_lookup` to locate a declaration, then pass its repository-relative file, one-based line, package directory and commit to `package_references`. The result follows the compiler identity through renamed imports and includes use-site spellings, locations, enclosing functions and pinned excerpts. Use `column_utf16` to select among declarations on one line, and `next_offset` to request another page. References cover indexed global symbols in that package. Dynamic dispatch, untracked dependencies and callers in other packages require further investigation.

### From a clone (hacking on MetaCoding itself)

```bash
git clone https://github.com/WorldTreeNetwork/MetaCoding.git
cd MetaCoding
bun install
bun run src/cli/main.ts index <path> --data-dir <path>/.metacoding
```

A single shipped smoke command runs every lane end-to-end against a
test fixture:

```bash
bun run smoke
```

## Design principles

- **Deterministic before probabilistic.** AST / SCIP / LSP first; LLM
  extraction only where structure runs out of signal. The 2026 paper
  that motivated this (see
  [docs/research/paper-2601.08773v1.md](docs/research/paper-2601.08773v1.md))
  found probabilistic extraction was dominated 2× to 45× on cost,
  latency, and recall. Don't add it back without a reason that fits
  in one sentence.
- **Local-first, embedded core.** No database server or Docker required.
  The graph and FTS sidecar stay on disk. Optional LLM labeling is separate
  and can send source context to the configured provider; enable it deliberately.
- **Typed MCP surface.** Specific tools the agent will reach for
  (`graph_implementers`, `graph_callers`) over raw Cypher passthrough.
  Compose, don't bloat.
- **Layered fidelity.** Tree-sitter ships immediately at low fidelity;
  SCIP and LSP upgrade specific languages without reshaping the API.
- **Defer what is not needed.** Start with graph queries and source evidence.
  Add optional analysis only when repeated tasks show a gap, then compare it
  with the simpler baseline.

## Layout

```
metacoding/
├── src/                          TypeScript / Bun — the indexer + MCP server
│   ├── extractor/                Tree-sitter walkers (TS, Python)
│   ├── scip/                     SCIP loader + runner
│   ├── lsp/                      Live LSP overlay
│   ├── store/                    ladybugdb + FTS5 single swap-boundary
│   ├── mcp/                      MCP server + tool handlers
│   └── cli/                      `metacoding` CLI entry points
├── ctkr/                         Python — the structure-mining overlay
├── docs/
│   ├── design/                   architecture, schema, MCP surface, build plan
│   ├── discussions/              worked examples and open questions
│   ├── research/                 research program, methods, prior art
│   └── spikes/                   runnable experiments and findings
└── scripts/                      Smoke tests, peek-scip helpers
```

Design docs are the prose source of truth:

- [docs/design/architecture.md](docs/design/architecture.md) — the
  five-lane stack and why each lane earns its slot.
- [docs/design/schema.md](docs/design/schema.md) — graph node / edge
  schema (Joern CPG flattened) and the FTS table.
- [docs/design/mcp-surface.md](docs/design/mcp-surface.md) — concrete
  MCP tools.
- [docs/design/storage-integration.md](docs/design/storage-integration.md)
  — ladybugdb + FTS5 lifecycle, Bun finalizer mitigation, format
  compatibility notes.
- [docs/design/build-plan.md](docs/design/build-plan.md) — MVP order
  of operations and what each phase ships.
- [CTKR retrospective](docs/research/ctkr-retrospective.md) — what we learned
  from comparing code structure. The [structural analysis reference](docs/design/ctkr.md)
  and [batch commands](ctkr/README.md) remain available.

## Stack

| Component | Choice |
|---|---|
| Runtime | Bun |
| Graph DB | ladybugdb (embedded Cypher; Kùzu fork) |
| Text index | SQLite FTS5 (trigram + code-aware splitter) |
| Parsers | Tree-sitter (every language) |
| Symbol resolution | SCIP indexers for HEAD; LSP for dirty / extra languages |
| Optional dataflow | Joern, out-of-band |
| Transport | MCP stdio |

## License

MIT — see [LICENSE](LICENSE). Copyright (c) 2026 World Tree Network
Foundation. MetaCoding is a local-first dev tool (not a network
service); MIT is the Foundation's license for consumer / client
artifacts. The npm scope `@identikey/metacoding` is a historical
package name, not the copyright holder.

---

*Built on the premise that the map already exists; you just have to read it.*
