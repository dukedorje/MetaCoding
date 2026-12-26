# Campaign replay

One offline command for the MetaCoding-dw2q studies. It is integration
support (MetaCoding-k55k), not a new research conclusion.

```sh
bash docs/research/replay.sh --list
bash docs/research/replay.sh
bash docs/research/replay.sh domain-predictions
bash docs/research/replay.sh --companion --proof
bash docs/research/replay.sh --all --skip reflect --skip reflect-cost-audit
```

## What exit 0 means

`SCRIPT_OK` means that lane's script exited 0. Several lanes are recorded
no-gos: the checks ran and the hypothesis failed. A green script is not a
successful research claim. `REPLAY_RESULT ok` covers only lanes that were
selected and not skipped.

`NOT_RUN` is an opt-in lane left out of this invocation. `SKIP` is an
explicit omission. `UNAVAILABLE` is a selected lane whose file or Lean
binary is missing. None of those three are passes. If every selected lane
is skipped, or none is selected, the process exits 2. A failed or missing
selected lane exits 1. The runner does not use `eval` and does not fetch
anything.

## Lanes

Default is the portable subset. Each script lives under `docs/spikes/` and
is expected to stay offline:

`domain-predictions`, `intention-dialogue`, `library-entry`,
`guided-inquiry`, `question-the-method`, `recover-the-library`,
`conductor-rehearsal`, `change-impact`, `minimal-state`, `library-dissent`.

Dialogue and the conductor rehearsal need `bun`. Recovery needs Python 3
and `node` or `bun`. The others need Python 3. Domain predictions can also
check a HeyDJ checkout when `HEYDJ_REPO` is set; the score itself does not
require it.

Companion lanes are not in the default run. They need a sibling tree or a
trusted local cache, and two of them rebuild Reflect:

| Lane | Needs |
| --- | --- |
| `heydj-clock` | `HEYDJ_ROOT`, bun |
| `proof-boundary` | local AnTT binary and library, lean |
| `reflect-cost-audit` | `HOMOICONIC` or `../homoiconic`, lake |
| `reflect` | same Lean tree as the cost audit |
| `transfer` | `CONDUIT_DIR` or `../Conduit` |

Do not start `reflect` or `reflect-cost-audit` while another builder is
already running those jobs.

`--proof` runs `docs/spikes/guided-inquiry/Independent.lean` with
`lean +leanprover/lean4:v4.35.0`. Set `LEAN` to a trusted binary if it is
not on `PATH` or under `~/.elan/bin`. A missing binary is `UNAVAILABLE`,
not a pass. This check is separate from `guided-inquiry`'s Python replay.

`reflect-policy` and `campaign-elenchus` are on the fixed campaign list and
have no script here yet. `--all` or a named run reports them `UNAVAILABLE`
and exits 1 until a script exists at the path `--list` prints. `--skip`
names them without calling that a pass.
