#!/usr/bin/env bash
# Unit test: audit_duplicates.sh exits non-zero when a name collision exists.
set -euo pipefail

skill_root="$(cd "$(dirname "$0")/../.." && pwd)"
audit="$skill_root/scripts/audit_duplicates.sh"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
test_home="$work/home"
mkdir -p "$test_home/.agents/skills/skillify"
cp "$skill_root/SKILL.md" "$test_home/.agents/skills/skillify/SKILL.md"

# 1) The test fixture exists under an isolated HOME, so proposing "skillify"
#    must trigger a collision and exit 1.
if HOME="$test_home" "$audit" "skillify" "permanent" >/dev/null 2>&1; then
  echo "expected collision on name=skillify, but audit returned 0" >&2
  exit 1
fi

# 2) A clearly novel name with no keyword overlap must exit 0.
if ! HOME="$test_home" "$audit" "totally-unique-skill-name-xyz123" >/dev/null 2>&1; then
  echo "expected unique name to pass audit" >&2
  exit 1
fi

# 3) A skill under the OpenCode user tree must also collide.
opencode_home="$work/opencode-home"
mkdir -p "$opencode_home/.config/opencode/skills/skillify"
cp "$skill_root/SKILL.md" "$opencode_home/.config/opencode/skills/skillify/SKILL.md"
if HOME="$opencode_home" "$audit" "skillify" >/dev/null 2>&1; then
  echo "expected collision on name=skillify under .config/opencode/skills, but audit returned 0" >&2
  exit 1
fi

# 4) A skill under the OpenCode project tree (relative to CWD) must collide.
#    HOME points at an empty directory, so only the project tree can match.
project_dir="$work/project"
mkdir -p "$project_dir/.opencode/skills/skillify" "$work/empty-home"
cp "$skill_root/SKILL.md" "$project_dir/.opencode/skills/skillify/SKILL.md"
if (cd "$project_dir" && HOME="$work/empty-home" "$audit" "skillify" >/dev/null 2>&1); then
  echo "expected collision on name=skillify under project .opencode/skills, but audit returned 0" >&2
  exit 1
fi

echo "audit_collision_test ok"
