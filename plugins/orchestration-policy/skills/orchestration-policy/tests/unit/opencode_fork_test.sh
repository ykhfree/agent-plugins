#!/usr/bin/env bash
# Unit test: opencode_fork.sh forks the calling OpenCode session with
# `opencode run --session <id> --fork --archived`, sends the brief on stdin,
# passes --agent AGENT and --model MODEL on, auto-resolves --agent's model via
# `opencode api get /api/agent` when --model is omitted, shows the fork's
# activity log (stderr) only when the fork fails, and refuses to run without
# a session ID, a brief, or the opencode CLI, with an unknown option, or when
# --agent cannot be resolved to a model.
# A fake `opencode` on PATH records its arguments and stdin.
set -euo pipefail

skill_root="$(cd "$(dirname "$0")/../.." && pwd)"
fork="$skill_root/scripts/opencode_fork.sh"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/bin"
cat > "$work/bin/opencode" <<'FAKE'
#!/usr/bin/env bash
if [[ "${1:-}" == "api" ]]; then
  printf '%s\n' "$@" > "$FAKE_LOG.api.args"
  count=0
  if [[ -f "$FAKE_LOG.api.calls" ]]; then
    count="$(cat "$FAKE_LOG.api.calls")"
  fi
  count=$((count + 1))
  printf '%s\n' "$count" > "$FAKE_LOG.api.calls"
  if [[ "${FAKE_API_EXIT:-0}" -ne 0 ]]; then
    echo "api error" >&2
    exit "${FAKE_API_EXIT}"
  fi
  if [[ "${FAKE_API_EMPTY_FIRST:-0}" -eq 1 && "$count" -eq 1 ]]; then
    printf '{"data":[]}\n'
  elif [[ -n "${FAKE_AGENTS_JSON:-}" ]]; then
    printf '%s\n' "$FAKE_AGENTS_JSON"
  else
    printf '{"data":[]}\n'
  fi
  exit 0
fi
printf '%s\n' "$@" > "$FAKE_LOG.args"
cat > "$FAKE_LOG.stdin"
echo "tool: read src/main.py" >&2
echo "fork reply"
exit "${FAKE_EXIT:-0}"
FAKE
chmod +x "$work/bin/opencode"
fake_path="$work/bin:/usr/bin:/bin"

fail() { echo "$1" >&2; exit 1; }

# (1) Happy path: exact arguments, the brief arrives on stdin unchanged,
#     the fork's reply goes to stdout, and the exit code is 0.
brief='Return the list of "files" with $HOME and `ticks` unexpanded.'
out="$(printf '%s\n' "$brief" | PATH="$fake_path" FAKE_LOG="$work/1" OPENCODE_SESSION_ID="ses_123" "$fork" 2>"$work/1.err")" \
  || fail "(1) expected exit 0"
[[ ! -s "$work/1.err" ]] || fail "(1) expected no activity log on success, got: $(cat "$work/1.err")"
[[ "$out" == "fork reply" ]] || fail "(1) expected the fork reply on stdout, got: $out"
expected_args=$'run\n--session\nses_123\n--fork\n--archived'
[[ "$(cat "$work/1.args")" == "$expected_args" ]] \
  || fail "(1) wrong arguments: $(tr '\n' ' ' < "$work/1.args")"
[[ "$(cat "$work/1.stdin")" == "$brief" ]] \
  || fail "(1) brief changed on the way: $(cat "$work/1.stdin")"

# (2) On failure, the exit code of `opencode run` passes through, and the
#     activity log goes to stderr so the caller can see what went wrong.
rc=0
err="$(printf 'step\n' | PATH="$fake_path" FAKE_LOG="$work/2" FAKE_EXIT=3 OPENCODE_SESSION_ID="ses_123" "$fork" \
  2>&1 >/dev/null)" || rc=$?
[[ $rc -eq 3 ]] || fail "(2) expected exit 3 from opencode run, got $rc"
grep -q 'tool: read src/main.py' <<< "$err" || fail "(2) expected the activity log on stderr, got: $err"

# (3) No session ID: exit 2 with a message that names OPENCODE_SESSION_ID,
#     and never call opencode.
rc=0
err="$(printf 'step\n' | env -u OPENCODE_SESSION_ID PATH="$fake_path" FAKE_LOG="$work/3" "$fork" 2>&1 >/dev/null)" || rc=$?
[[ $rc -eq 2 ]] || fail "(3) expected exit 2 without OPENCODE_SESSION_ID, got $rc"
[[ ! -e "$work/3.args" ]] || fail "(3) opencode must not run without OPENCODE_SESSION_ID"
grep -q 'OPENCODE_SESSION_ID' <<< "$err" || fail "(3) expected the error to name OPENCODE_SESSION_ID, got: $err"

# (4) An empty or blank brief: exit 2 and never call opencode.
for blank in '' $'  \n\t\n'; do
  rc=0
  printf '%s' "$blank" | PATH="$fake_path" FAKE_LOG="$work/4" OPENCODE_SESSION_ID="ses_123" "$fork" \
    >/dev/null 2>&1 || rc=$?
  [[ $rc -eq 2 ]] || fail "(4) expected exit 2 for a blank brief, got $rc"
  [[ ! -e "$work/4.args" ]] || fail "(4) opencode must not run with a blank brief"
done

# (5) No opencode on PATH: exit 2.
rc=0
printf 'step\n' | PATH="/usr/bin:/bin" OPENCODE_SESSION_ID="ses_123" "$fork" >/dev/null 2>&1 || rc=$?
[[ $rc -eq 2 ]] || fail "(5) expected exit 2 without opencode on PATH, got $rc"

# (6) --model MODEL switches the fork to that model (explicit advisor model).
printf 'advise\n' | PATH="$fake_path" FAKE_LOG="$work/6" OPENCODE_SESSION_ID="ses_123" \
  "$fork" --model 'anthropic/claude-opus#high' >/dev/null 2>&1 || fail "(6) expected exit 0 with --model"
expected_args=$'run\n--session\nses_123\n--fork\n--archived\n--model\nanthropic/claude-opus#high'
[[ "$(cat "$work/6.args")" == "$expected_args" ]] \
  || fail "(6) wrong arguments with --model: $(tr '\n' ' ' < "$work/6.args")"
[[ ! -e "$work/6.api.args" ]] || fail "(6) --model alone must not query /api/agent"

# (7) --agent AGENT resolves model (with variant) from /api/agent and passes both.
agents_json='{"data":[{"id":"build","model":null},{"id":"advisor","model":{"providerID":"genai-gateway-google","id":"gemini-4-carbon","variant":"high"}},{"id":"reviewer","model":{"providerID":"anthropic","id":"claude-sonnet-5-5"}}]}'
printf 'advise\n' | PATH="$fake_path" FAKE_LOG="$work/7a" FAKE_AGENTS_JSON="$agents_json" \
  OPENCODE_SESSION_ID="ses_123" "$fork" --agent advisor >/dev/null 2>&1 \
  || fail "(7a) expected exit 0 with --agent advisor"
expected_args=$'run\n--session\nses_123\n--fork\n--archived\n--agent\nadvisor\n--model\ngenai-gateway-google/gemini-4-carbon#high'
[[ "$(cat "$work/7a.args")" == "$expected_args" ]] \
  || fail "(7a) wrong arguments with --agent advisor: $(tr '\n' ' ' < "$work/7a.args")"
expected_api_args=$'api\nget\n/api/agent\n-H\nx-opencode-directory: '"$PWD"
[[ "$(cat "$work/7a.api.args")" == "$expected_api_args" ]] \
  || fail "(7a) wrong /api/agent arguments: $(tr '\n' ' ' < "$work/7a.api.args")"

# (7b) --agent AGENT without variant omits the #variant suffix.
printf 'review\n' | PATH="$fake_path" FAKE_LOG="$work/7b" FAKE_AGENTS_JSON="$agents_json" \
  OPENCODE_SESSION_ID="ses_123" "$fork" --agent reviewer >/dev/null 2>&1 \
  || fail "(7b) expected exit 0 with --agent reviewer"
expected_args=$'run\n--session\nses_123\n--fork\n--archived\n--agent\nreviewer\n--model\nanthropic/claude-sonnet-5-5'
[[ "$(cat "$work/7b.args")" == "$expected_args" ]] \
  || fail "(7b) wrong arguments with --agent reviewer: $(tr '\n' ' ' < "$work/7b.args")"

# (7c) --agent with explicit --model skips /api/agent lookup and passes both.
printf 'advise\n' | PATH="$fake_path" FAKE_LOG="$work/7c" FAKE_API_EXIT=1 \
  OPENCODE_SESSION_ID="ses_123" "$fork" --agent advisor --model 'openai/gpt-5' >/dev/null 2>&1 \
  || fail "(7c) expected exit 0 with --agent and --model"
expected_args=$'run\n--session\nses_123\n--fork\n--archived\n--agent\nadvisor\n--model\nopenai/gpt-5'
[[ "$(cat "$work/7c.args")" == "$expected_args" ]] \
  || fail "(7c) wrong arguments with --agent + --model: $(tr '\n' ' ' < "$work/7c.args")"
[[ ! -e "$work/7c.api.args" ]] || fail "(7c) explicit --model must skip /api/agent"

# (7d) Cold-boot empty /api/agent response retries and resolves on the next call.
printf 'advise\n' | PATH="$fake_path" FAKE_LOG="$work/7d" FAKE_API_EMPTY_FIRST=1 FAKE_AGENTS_JSON="$agents_json" \
  OPENCODE_SESSION_ID="ses_123" "$fork" --agent advisor >/dev/null 2>&1 \
  || fail "(7d) expected exit 0 after cold-boot retry"
expected_args=$'run\n--session\nses_123\n--fork\n--archived\n--agent\nadvisor\n--model\ngenai-gateway-google/gemini-4-carbon#high'
[[ "$(cat "$work/7d.args")" == "$expected_args" ]] \
  || fail "(7d) wrong arguments after cold-boot retry: $(tr '\n' ' ' < "$work/7d.args")"
[[ "$(cat "$work/7d.api.calls")" == "2" ]] \
  || fail "(7d) expected 2 /api/agent calls, got: $(cat "$work/7d.api.calls")"

# (8) --agent failures: missing agent, agent without model, or /api/agent failure -> exit 2, never run.
rc=0
printf 'advise\n' | PATH="$fake_path" FAKE_LOG="$work/8a" FAKE_AGENTS_JSON="$agents_json" \
  OPENCODE_SESSION_ID="ses_123" "$fork" --agent missing >/dev/null 2>&1 || rc=$?
[[ $rc -eq 2 ]] || fail "(8a) expected exit 2 for missing agent, got $rc"
[[ ! -e "$work/8a.args" ]] || fail "(8a) opencode run must not run for missing agent"

rc=0
printf 'advise\n' | PATH="$fake_path" FAKE_LOG="$work/8b" FAKE_AGENTS_JSON="$agents_json" \
  OPENCODE_SESSION_ID="ses_123" "$fork" --agent build >/dev/null 2>&1 || rc=$?
[[ $rc -eq 2 ]] || fail "(8b) expected exit 2 for agent without model, got $rc"
[[ ! -e "$work/8b.args" ]] || fail "(8b) opencode run must not run for agent without model"

rc=0
printf 'advise\n' | PATH="$fake_path" FAKE_LOG="$work/8c" FAKE_API_EXIT=1 \
  OPENCODE_SESSION_ID="ses_123" "$fork" --agent advisor >/dev/null 2>&1 || rc=$?
[[ $rc -eq 2 ]] || fail "(8c) expected exit 2 when /api/agent fails, got $rc"
[[ ! -e "$work/8c.args" ]] || fail "(8c) opencode run must not run when /api/agent fails"

rc=0
err="$(printf 'advise\n' | PATH="$fake_path" FAKE_LOG="$work/8d" OPENCODE_SESSION_ID="ses_123" \
  "$fork" --agent advisor 2>&1 >/dev/null)" || rc=$?
[[ $rc -eq 2 ]] || fail "(8d) expected exit 2 when /api/agent keeps returning empty data, got $rc"
[[ ! -e "$work/8d.args" ]] || fail "(8d) opencode run must not run when /api/agent returns no agents"
[[ "$(cat "$work/8d.api.calls")" == "3" ]] \
  || fail "(8d) expected 3 /api/agent retry attempts, got: $(cat "$work/8d.api.calls")"
grep -q 'returned no agents' <<< "$err" || fail "(8d) expected empty-agent diagnostic, got: $err"

# (9) Bad options: exit 2 and never call opencode.
for bad in '--model' '--agent' '--unknown x' 'extra'; do
  rc=0
  # shellcheck disable=SC2086 # split the bad option on purpose
  printf 'step\n' | PATH="$fake_path" FAKE_LOG="$work/9" OPENCODE_SESSION_ID="ses_123" "$fork" $bad \
    >/dev/null 2>&1 || rc=$?
  [[ $rc -eq 2 ]] || fail "(9) expected exit 2 for options '$bad', got $rc"
  [[ ! -e "$work/9.args" ]] || fail "(9) opencode must not run with options '$bad'"
done

# (10) SKILL.md tells OpenCode users to fork with this script.
grep -q 'scripts/opencode_fork.sh' "$skill_root/SKILL.md" \
  || fail "(10) SKILL.md does not name scripts/opencode_fork.sh"

echo "opencode_fork_test ok"
