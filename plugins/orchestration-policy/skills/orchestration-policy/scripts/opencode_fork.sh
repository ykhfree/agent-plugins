#!/usr/bin/env bash
# Fork the calling OpenCode session and run one step in the fork.
# Run it from OpenCode's shell tool, which sets OPENCODE_SESSION_ID.
#
# Usage:  opencode_fork.sh [--model PROVIDER/MODEL[#VARIANT]] <<'BRIEF' ... BRIEF
# Input:  the brief on stdin. Env: OPENCODE_SESSION_ID.
#         --model runs the fork on that model. A fork otherwise keeps the
#         calling session's model, which wins over an agent's model.
# Output: the fork's reply on stdout, after the fork finishes. `opencode run`
#         writes tool activity and errors to stderr; this script shows that
#         log only when the fork fails.
# Exit:   the exit code of `opencode run`; 2 if OPENCODE_SESSION_ID is unset,
#         the brief is blank, the opencode CLI is not on PATH, or an option
#         is unknown or has no value.
#
# Without --fork, `opencode run --session <id>` would send the brief into the
# calling session itself. This script always adds it.
set -euo pipefail

model=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --model)
      if [[ $# -lt 2 || -z "$2" ]]; then
        echo "--model needs a value such as anthropic/claude-opus-5-5." >&2
        exit 2
      fi
      model=(--model "$2")
      shift 2
      ;;
    *)
      echo "Unknown option: $1. Usage: opencode_fork.sh [--model PROVIDER/MODEL]" >&2
      exit 2
      ;;
  esac
done

if [[ -z "${OPENCODE_SESSION_ID:-}" ]]; then
  echo "OPENCODE_SESSION_ID is not set. Run this from the OpenCode shell tool, or do the step yourself." >&2
  exit 2
fi
if ! command -v opencode >/dev/null 2>&1; then
  echo "The opencode CLI is not on PATH. Do the step yourself." >&2
  exit 2
fi
brief="$(cat)"
if [[ -z "${brief//[[:space:]]/}" ]]; then
  echo "The brief on stdin is blank." >&2
  exit 2
fi

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
rc=0
# --archived keeps the fork out of the session list.
opencode run --session "$OPENCODE_SESSION_ID" --fork --archived ${model[@]+"${model[@]}"} <<< "$brief" 2>"$log" || rc=$?
if [[ $rc -ne 0 ]]; then
  cat "$log" >&2
fi
exit "$rc"
