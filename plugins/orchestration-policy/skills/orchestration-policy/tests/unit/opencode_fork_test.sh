#!/usr/bin/env bash
# Unit test: opencode_fork.sh forks the calling OpenCode session with
# `opencode run --session <id> --fork --archived`, sends the brief on stdin,
# passes --model MODEL on, shows the fork's activity log (stderr) only when
# the fork fails, and refuses to run without a session ID, a brief, or the
# opencode CLI, or with an unknown option.
# A fake `opencode` on PATH records its arguments and stdin.
set -euo pipefail

skill_root="$(cd "$(dirname "$0")/../.." && pwd)"
fork="$skill_root/scripts/opencode_fork.sh"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/bin"
cat > "$work/bin/opencode" <<'FAKE'
#!/usr/bin/env bash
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

# (6) --model MODEL switches the fork to that model (the advisor role).
printf 'advise\n' | PATH="$fake_path" FAKE_LOG="$work/6" OPENCODE_SESSION_ID="ses_123" \
  "$fork" --model 'anthropic/claude-opus#high' >/dev/null 2>&1 || fail "(6) expected exit 0 with --model"
expected_args=$'run\n--session\nses_123\n--fork\n--archived\n--model\nanthropic/claude-opus#high'
[[ "$(cat "$work/6.args")" == "$expected_args" ]] \
  || fail "(6) wrong arguments with --model: $(tr '\n' ' ' < "$work/6.args")"

# (7) Bad options: exit 2 and never call opencode.
for bad in '--model' '--agent advisor' 'extra'; do
  rc=0
  # shellcheck disable=SC2086 # split the bad option on purpose
  printf 'step\n' | PATH="$fake_path" FAKE_LOG="$work/7" OPENCODE_SESSION_ID="ses_123" "$fork" $bad \
    >/dev/null 2>&1 || rc=$?
  [[ $rc -eq 2 ]] || fail "(7) expected exit 2 for options '$bad', got $rc"
  [[ ! -e "$work/7.args" ]] || fail "(7) opencode must not run with options '$bad'"
done

# (8) SKILL.md tells OpenCode users to fork with this script.
grep -q 'scripts/opencode_fork.sh' "$skill_root/SKILL.md" \
  || fail "(8) SKILL.md does not name scripts/opencode_fork.sh"

echo "opencode_fork_test ok"
