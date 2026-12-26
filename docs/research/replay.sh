#!/usr/bin/env bash
# Offline replay entry for the MetaCoding-dw2q campaign (MetaCoding-k55k).
# A script exit of 0 means the recorded checks ran. It does not affirm the
# research hypothesis: several lanes record a no-go and still exit 0.
# No network. No shell eval. Invokes only the paths listed below.
set -euo pipefail

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$ROOT"

# class|name|relative-path|note
# portable: default. companion and proof: opt-in.
STAGES=(
  'portable|domain-predictions|docs/spikes/domain-predictions/repro-command.sh|python3'
  'portable|intention-dialogue|docs/spikes/intention-dialogue/repro-command.sh|bun'
  'portable|library-entry|docs/spikes/library-entry/repro-command.sh|python3'
  'portable|guided-inquiry|docs/spikes/guided-inquiry/repro-command.sh|python3'
  'portable|question-the-method|docs/spikes/question-the-method/repro-command.sh|python3'
  'portable|recover-the-library|docs/spikes/recover-the-library/repro-command.sh|python3 and node or bun'
  'portable|conductor-rehearsal|docs/spikes/conductor-rehearsal/repro-command.sh|bun'
  'portable|change-impact|docs/spikes/change-impact/repro-command.sh|python3'
  'portable|minimal-state|docs/spikes/minimal-state/repro-command.sh|python3'
  'portable|library-dissent|docs/spikes/library-dissent/repro-command.sh|python3'
  'companion|heydj-clock|docs/spikes/heydj-clock/repro-command.sh|needs HEYDJ_ROOT and bun'
  'companion|proof-boundary|docs/spikes/proof-boundary/repro-command.sh|needs a trusted local AnTT cache and lean'
  'companion|reflect-cost-audit|docs/spikes/reflect-cost-audit/repro-command.sh|needs sibling homoiconic or HOMOICONIC; lake rebuild'
  'companion|reflect|docs/spikes/reflect/repro-command.sh|needs sibling homoiconic or HOMOICONIC; lake rebuild'
  'companion|transfer|docs/spikes/transfer/repro-command.sh|needs sibling Conduit or CONDUIT_DIR'
  'proof|guided-independent|docs/spikes/guided-inquiry/Independent.lean|lean +leanprover/lean4:v4.35.0; not a campaign script'
  'portable|reflect-policy|docs/spikes/reflect-policy/repro-command.sh|python3, frozen training replay'
  'portable|policy-judge|docs/spikes/reflect-policy/independent/repro-command.sh|python3, held-out evaluation'
  'companion|quoted-policy|docs/spikes/reflect-policy/reflect/repro-command.sh|trusted sibling homoiconic host/out/run and python3'
  'portable|campaign-elenchus|docs/spikes/campaign-elenchus/repro-command.sh|python3'
)

usage() {
  cat <<'EOF'
usage: bash docs/research/replay.sh [--list] [--all] [--companion] [--proof] [--skip NAME] [NAME ...]

Default runs the portable lanes only.
--companion  sibling checkouts, local caches, and Reflect lake rebuilds
--proof      guided-inquiry Independent.lean with a local Lean
--all        portable, companion and proof checks
--skip NAME  do not run NAME; a skip is not a pass
NAME         run that lane (repeatable). With no NAME, the selected classes run.

Exit 0: every selected lane that was not skipped exited 0, and at least one ran.
Exit 1: a selected lane failed, or its file is missing.
Exit 2: nothing ran (empty selection, or every selected lane was skipped).
A passing script can still be a failed research hypothesis. See replay.md.
EOF
}

want_portable=1
want_companion=0
want_proof=0
do_list=0
declare -a names=()
declare -a skips=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --list) do_list=1; shift ;;
    --all) want_portable=1; want_companion=1; want_proof=1; shift ;;
    --companion) want_companion=1; shift ;;
    --proof) want_proof=1; shift ;;
    --skip)
      [[ $# -ge 2 ]] || { echo "replay: --skip needs a name" >&2; exit 1; }
      skips+=("$2")
      shift 2
      ;;
    --skip=*)
      skips+=("${1#--skip=}")
      shift
      ;;
    --) shift; break ;;
    -*) echo "replay: unknown option $1" >&2; usage >&2; exit 1 ;;
    *) names+=("$1"); shift ;;
  esac
done
while [[ $# -gt 0 ]]; do
  names+=("$1")
  shift
done

skipped() {
  local n="$1" s
  for s in "${skips[@]+"${skips[@]}"}"; do
    [[ "$s" == "$n" ]] && return 0
  done
  return 1
}

known() {
  local n="$1" row name
  for row in "${STAGES[@]}"; do
    IFS='|' read -r _ name _ _ <<<"$row"
    [[ "$name" == "$n" ]] && return 0
  done
  return 1
}

for n in "${names[@]+"${names[@]}"}" "${skips[@]+"${skips[@]}"}"; do
  if ! known "$n"; then
    echo "replay: unknown lane $n" >&2
    exit 1
  fi
done

if [[ "$do_list" -eq 1 ]]; then
  printf '%s\n' 'class name path note'
  for row in "${STAGES[@]}"; do
    IFS='|' read -r class name path note <<<"$row"
    printf '%s %s %s %s\n' "$class" "$name" "$path" "$note"
  done
  exit 0
fi

selected() {
  local class="$1" name="$2"
  local n
  if [[ ${#names[@]} -gt 0 ]]; then
    for n in "${names[@]}"; do
      [[ "$n" == "$name" ]] && return 0
    done
    return 1
  fi
  case "$class" in
    portable) [[ "$want_portable" -eq 1 ]] ;;
    companion) [[ "$want_companion" -eq 1 ]] ;;
    proof) [[ "$want_proof" -eq 1 ]] ;;
    *) return 1 ;;
  esac
}

lean_bin() {
  if [[ -n "${LEAN:-}" && -x "$LEAN" ]]; then
    printf '%s\n' "$LEAN"
    return 0
  fi
  if command -v lean >/dev/null 2>&1; then
    command -v lean
    return 0
  fi
  if [[ -x "${HOME}/.elan/bin/lean" ]]; then
    printf '%s\n' "${HOME}/.elan/bin/lean"
    return 0
  fi
  return 1
}

ran=0
failed=0

report_not_selected() {
  local class="$1" name="$2"
  [[ ${#names[@]} -eq 0 ]] || return 0
  if selected "$class" "$name"; then
    return 0
  fi
  echo "NOT_RUN $name class=$class (not selected; not a pass)"
}

for row in "${STAGES[@]}"; do
  IFS='|' read -r class name path note <<<"$row"
  if ! selected "$class" "$name"; then
    report_not_selected "$class" "$name"
    continue
  fi
  if skipped "$name"; then
    echo "SKIP $name class=$class (not a pass)"
    continue
  fi
  if [[ ! -f "$ROOT/$path" ]]; then
    echo "UNAVAILABLE $name missing $path ($note)"
    failed=1
    continue
  fi
  case "$name" in
    reflect|reflect-cost-audit|guided-independent|proof-boundary)
      elan_bin="$(command -v elan || printf '%s/.elan/bin/elan' "$HOME")"
      if [[ ! -x "$elan_bin" ]] || ! "$elan_bin" toolchain list | grep -Eq '^leanprover/lean4:v4\.35\.0( |$)'; then
        echo "UNAVAILABLE $name needs a preinstalled elan Lean 4.35.0"
        failed=1
        continue
      fi ;;
  esac
  echo "RUN $name class=$class"
  set +e
  if [[ "$class" == "proof" ]]; then
    if ! lean=$(lean_bin); then
      echo "UNAVAILABLE $name no local lean ($note)"
      failed=1
      set -e
      continue
    fi
    ( cd "$(dirname "$ROOT/$path")" && "$lean" "+leanprover/lean4:v4.35.0" "$(basename "$path")" )
    rc=$?
  else
    bash "$ROOT/$path"
    rc=$?
  fi
  set -e
  if [[ "$rc" -eq 0 ]]; then
    echo "SCRIPT_OK $name (checks replayed; the research hypothesis may still be a no-go)"
    ran=1
  else
    echo "SCRIPT_FAIL $name exit=$rc"
    failed=1
  fi
done

if [[ "$failed" -ne 0 ]]; then
  echo "REPLAY_RESULT fail"
  exit 1
fi
if [[ "$ran" -eq 0 ]]; then
  echo "REPLAY_RESULT nothing_ran"
  exit 2
fi
echo "REPLAY_RESULT ok selected_scripts_only"
exit 0
