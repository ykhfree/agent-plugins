#!/usr/bin/env bash
# Fork the calling OpenCode session and run one step in the fork.
# Run it from OpenCode's shell tool, which sets OPENCODE_SESSION_ID.
#
# Usage:  opencode_fork.sh [--agent AGENT] [--model PROVIDER/MODEL[#VARIANT]] <<'BRIEF' ... BRIEF
# Input:  the brief on stdin. Env: OPENCODE_SESSION_ID.
#         --agent runs the fork with that OpenCode agent (its system prompt and
#         permissions). When --model is omitted, this script resolves the agent's
#         configured model via `opencode api get /api/agent` because a fork keeps
#         the calling session's model, which otherwise wins over an agent's model.
#         --model runs the fork on that model (and overrides agent-model lookup).
# Output: the fork's reply on stdout, after the fork finishes. `opencode run`
#         writes tool activity and errors to stderr; this script shows that
#         log only when the fork fails.
# Exit:   the exit code of `opencode run`; 2 if OPENCODE_SESSION_ID is unset,
#         the brief is blank, the opencode CLI is not on PATH, an option is
#         unknown or has no value, or --agent lookup fails to find a model.
#
# Without --fork, `opencode run --session <id>` would send the brief into the
# calling session itself. This script always adds it.
set -euo pipefail

agent_name=""
model_val=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --agent)
      if [[ $# -lt 2 || -z "$2" ]]; then
        echo "--agent needs a value such as advisor." >&2
        exit 2
      fi
      agent_name="$2"
      shift 2
      ;;
    --model)
      if [[ $# -lt 2 || -z "$2" ]]; then
        echo "--model needs a value such as anthropic/claude-opus-5-5." >&2
        exit 2
      fi
      model_val="$2"
      shift 2
      ;;
    *)
      echo "Unknown option: $1. Usage: opencode_fork.sh [--agent AGENT] [--model PROVIDER/MODEL[#VARIANT]]" >&2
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

if [[ -n "$agent_name" && -z "$model_val" ]]; then
  if ! command -v python3 >/dev/null 2>&1; then
    echo "python3 is required to resolve --agent model from opencode api." >&2
    exit 2
  fi
  resolved_model=""
  # Retry briefly when a freshly booted OpenCode location returns an empty agent list.
  for attempt in 1 2 3; do
    api_err="$(mktemp)"
    agents_json=""
    if ! agents_json="$(opencode api get /api/agent -H "x-opencode-directory: $PWD" 2>"$api_err")"; then
      cat "$api_err" >&2
      rm -f "$api_err"
      echo "Failed to query OpenCode agents via 'opencode api get /api/agent'." >&2
      exit 2
    fi
    rm -f "$api_err"

    lookup_rc=0
    resolved_model="$(python3 -c '
import json, sys

target = sys.argv[1]
raw = sys.stdin.read()
try:
    payload = json.loads(raw)
except json.JSONDecodeError as exc:
    sys.stderr.write(f"Invalid JSON from '\''opencode api get /api/agent'\'': {exc}\n")
    sys.exit(2)

agents = payload.get("data", payload) if isinstance(payload, dict) else payload
if not isinstance(agents, list):
    sys.stderr.write("Unexpected response shape from '\''opencode api get /api/agent'\''.\n")
    sys.exit(2)

if len(agents) == 0:
    sys.exit(3)

matched = next((a for a in agents if isinstance(a, dict) and a.get("id") == target), None)
if matched is None:
    sys.stderr.write(f"Agent '\''{target}'\'' not found in OpenCode.\n")
    sys.exit(2)

model = matched.get("model")
if not isinstance(model, dict) or not model.get("providerID") or not model.get("id"):
    sys.stderr.write(
        f"Agent '\''{target}'\'' has no configured model; set model in its agent file or pass --model.\n"
    )
    sys.exit(2)

provider = model["providerID"]
model_id = model["id"]
ref = f"{provider}/{model_id}"
variant = model.get("variant")
if isinstance(variant, str) and variant:
    ref = f"{ref}#{variant}"
print(ref)
' "$agent_name" <<< "$agents_json")" || lookup_rc=$?
    if [[ $lookup_rc -eq 0 ]]; then
      break
    fi
    if [[ $lookup_rc -eq 3 ]]; then
      if [[ $attempt -lt 3 ]]; then
        sleep 0.25
        continue
      fi
      echo "OpenCode returned no agents from '/api/agent' (location may still be initializing)." >&2
      exit 2
    fi
    exit 2
  done
  model_val="$resolved_model"
fi

extra_args=()
if [[ -n "$agent_name" ]]; then
  extra_args+=(--agent "$agent_name")
fi
if [[ -n "$model_val" ]]; then
  extra_args+=(--model "$model_val")
fi

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
rc=0
# --archived keeps the fork out of the session list.
opencode run --session "$OPENCODE_SESSION_ID" --fork --archived ${extra_args[@]+"${extra_args[@]}"} <<< "$brief" 2>"$log" || rc=$?
if [[ $rc -ne 0 ]]; then
  cat "$log" >&2
fi
exit "$rc"
