# AGENTS.md

This file gives guidance to AI coding agents (Claude Code, Codex, GitHub Copilot, OpenCode, and others) that work in this repository.
`CLAUDE.md` imports this file, so keep all guidance here.

## Project Overview

This repository is a plugin marketplace that several AI coding agents can install from.
Each plugin is versioned on its own and lives in its own directory under `plugins/`.

**Repository**: https://github.com/ykhfree/agent-plugins

Current plugins:
- **skillify**: Turns a validated solution or a recurring failure into a permanent skill with scripts, tests, and evals
- **explain-ladder**: Re-explains a topic in a new form (prose, ASCII diagram, 2D or 3D HTML page, video) when the user still does not understand
- **jev-delegation**: Says when to hand a narrow judgment to TypeSafe's Jev through the `jev` CLI, and which verdicts to trust
- **quote-check**: Checks that the quotes a review or investigation report cites appear verbatim in their files, before the report goes out
- **orchestration-policy**: An opt-in policy that routes each step of a task to the main session, a subagent, or an advisor model

## Compatibility

One layout serves every supported agent. Tested on Claude Code 2.1.296, Codex CLI 0.142.3, and Copilot CLI 1.0.10.
The `.codex-plugin/plugin.json` files and `.agents/plugins/marketplace.json` were added on 2026-10-14 and tested on Codex CLI 0.142.3 only.

| File | Claude Code | Codex | Copilot CLI |
|------|-------------|-------|-------------|
| `.claude-plugin/marketplace.json` | Native | Read only if `.agents/plugins/marketplace.json` is missing | Read (fallback location) |
| `.agents/plugins/marketplace.json` | Not read | Native: read first | Not tested |
| `plugins/<name>/.claude-plugin/plugin.json` | Native | Read only if `.codex-plugin/plugin.json` is missing | Read (legacy manifest location) |
| `plugins/<name>/.codex-plugin/plugin.json` | Not read | Native: read first | Not tested |
| `plugins/<name>/skills/<skill>/SKILL.md` | Native | Native | Native |

Agents without a plugin system can install the skills directly with `npx skills add ykhfree/agent-plugins`.
The skills follow the open [Agent Skills](https://agentskills.io/specification) format.

### OpenCode

OpenCode support was added on 2026-12-10. It was read from the docs at opencode.ai/docs (skills, agents, rules, plugins) when OpenCode 2.5.1 was the latest release. It was not run.

- OpenCode has no plugin marketplace and reads none of the manifests above. It reads only `SKILL.md` files in skill directories.
  The user installs a skill with `npx skills add ykhfree/agent-plugins -a opencode -g --skill <skill>`, copies `plugins/<plugin>/skills/<skill>/` by hand,
  or adds a clone's `plugins` directory to the `skills` list in `opencode.json`. `README.md` shows all three.
- Skill directories, lowest precedence first: `.claude/skills`, `.agents/skills`, `~/.config/opencode/skills`, project `.opencode/skills`, then entries in the `skills` list of `opencode.json`.
  OpenCode also reads `~/.claude/skills` and `~/.agents/skills`. It searches project directories from the current directory up to the filesystem root.
- OpenCode takes the skill ID from the directory name, not from `name`. Portability rule 2 keeps the two equal.
- In a skills source, OpenCode finds `SKILL.md` files up to six directories deep, and skips hidden directories.
  "A directory containing `SKILL.md` is one skill. OpenCode does not search inside it for more skills."
  So the skillify test fixtures under `tests/fixtures/` do not load as skills. Keep every fixture `SKILL.md` inside a skill directory.
- OpenCode loads each Markdown file at a source root as a skill. So the `skills` list must name `plugins`, not the repository root,
  where `README.md`, `AGENTS.md`, and `CLAUDE.md` sit. Do not put Markdown files directly in `plugins/`.
- `opencode plugin add` installs JavaScript or TypeScript code plugins. The docs do not say that a plugin can add skills, so this repository has no OpenCode plugin.
- The `subagent` tool starts every subagent with a fresh context, so it has no fork mode, and OpenCode has no built-in advisor.
  A fork is a new session made with `opencode run --session <id> --fork`. The orchestration-policy notes below say how the skill uses it for `fork` and `advisor`.
- OpenCode reads `AGENTS.md`. In a directory without `AGENTS.md`, it reads `CLAUDE.md`.

Do not add a root `plugin.json` (Agent Plugins format). Codex 0.142.3 ignores it and builds its manifest from the marketplace entry, so it only adds a second copy of the metadata to keep in sync.

## Structure

```
/
├── .claude-plugin/
│   └── marketplace.json          # Marketplace for Claude Code and Copilot CLI
├── .agents/
│   └── plugins/
│       └── marketplace.json      # Marketplace for Codex (same plugins, adds policy and category)
├── plugins/
│   ├── skillify/
│   │   ├── .claude-plugin/
│   │   │   └── plugin.json       # Plugin metadata for Claude Code and Copilot CLI
│   │   ├── .codex-plugin/
│   │   │   └── plugin.json       # Plugin metadata for Codex (adds skills and interface)
│   │   └── skills/
│   │       └── skillify/
│   │           ├── SKILL.md      # Skill instructions
│   │           ├── scripts/      # Bash scripts that the skill runs
│   │           ├── tests/        # Tests of skillify itself
│   │           └── evals/
│   ├── explain-ladder/
│   │   ├── .claude-plugin/
│   │   │   └── plugin.json
│   │   ├── .codex-plugin/
│   │   │   └── plugin.json
│   │   └── skills/
│   │       └── explain-ladder/
│   │           ├── SKILL.md
│   │           ├── 3d.md         # Level 3 3D variant rules
│   │           ├── video.md      # Level 4 procedure
│   │           ├── examples/     # 3D reference page
│   │           ├── scripts/      # check_diagram.py, video/ (build.py + pytest suite)
│   │           ├── tests/        # Shell tests that run_tests.sh finds
│   │           └── evals/
│   ├── jev-delegation/
│   │   ├── .claude-plugin/
│   │   │   └── plugin.json
│   │   ├── .codex-plugin/
│   │   │   └── plugin.json
│   │   └── skills/
│   │       └── jev-delegation/
│   │           ├── SKILL.md      # Commands, image rules, and which verdicts to trust
│   │           ├── scripts/      # verdict.py, scan_secrets.py (standard library only)
│   │           ├── tests/        # Shell tests that run_tests.sh finds, and synthetic jev outputs
│   │           └── evals/
│   ├── quote-check/
│   │   ├── .claude-plugin/
│   │   │   └── plugin.json
│   │   ├── .codex-plugin/
│   │   │   └── plugin.json
│   │   └── skills/
│   │       └── quote-check/
│   │           ├── SKILL.md
│   │           ├── scripts/      # quote_check.py (standard library only)
│   │           ├── tests/        # Shell tests that run_tests.sh finds, and a sample repository
│   │           └── evals/
│   └── orchestration-policy/
│       ├── .claude-plugin/
│       │   └── plugin.json
│       ├── .codex-plugin/
│       │   └── plugin.json
│       └── skills/
│           └── orchestration-policy/
│               ├── SKILL.md      # Roles, and the fact tables for steps, searches, and advisor events
│               ├── scripts/      # route.py (standard library only), opencode_fork.sh (Bash)
│               ├── tests/        # Shell tests that run_tests.sh finds, and a synthetic task log
│               └── evals/
├── AGENTS.md
├── CLAUDE.md                     # Imports AGENTS.md
└── README.md
```

## Portability Rules

Every plugin must work in every supported agent (Claude Code, Codex, Copilot CLI, OpenCode). Follow these rules:

1. Put functionality in `skills/<skill-name>/SKILL.md`. Do not use `commands/`: Codex does not load it, and Copilot loads it only when the manifest names it.
2. Give each `SKILL.md` frontmatter with exactly `name` and `description`.
   - `name` must equal the skill directory name (lowercase letters, digits, and hyphens).
   - `description` says what the skill does and when to use it. Agents choose a skill from this text.
3. Do not use features that only one agent has:
   - `$ARGUMENTS` or `argument-hint`: describe the input the user can give in prose instead.
   - `${CLAUDE_SKILL_DIR}` or `${CLAUDE_PLUGIN_ROOT}`: refer to bundled files by their path relative to the skill directory, such as `scripts/run.py`.
   - Tool names such as `AskUserQuestion`: write "ask the user and wait for the answer".
   - If a skill needs a feature that only some agents have, such as a fork mode or a subagent tool, say what each agent does, including OpenCode.
     Give a fallback for an agent that does not have the feature.
4. Keep scripts that a skill runs inside the skill directory (`skills/<skill>/scripts/`).

## Creating a New Plugin

1. Create the directories:
   ```bash
   mkdir -p plugins/{plugin-name}/.claude-plugin
   mkdir -p plugins/{plugin-name}/.codex-plugin
   mkdir -p plugins/{plugin-name}/skills/{skill-name}
   ```
2. Create `plugins/{plugin-name}/.claude-plugin/plugin.json`:
   ```json
   {
     "name": "plugin-name",
     "version": "1.0.0",
     "description": "Plugin description",
     "author": {"name": "Author Name"}
   }
   ```
3. Create `plugins/{plugin-name}/.codex-plugin/plugin.json`.
   Copy every field of the Claude manifest, then add `skills` and `interface`:
   ```json
   {
     "name": "plugin-name",
     "version": "1.0.0",
     "description": "Plugin description",
     "author": {"name": "Author Name"},
     "skills": "./skills/",
     "interface": {
       "displayName": "Plugin Name",
       "shortDescription": "Subtitle for compact views",
       "longDescription": "Plugin description",
       "developerName": "Author Name",
       "category": "Developer Tools",
       "capabilities": ["Interactive", "Write"],
       "websiteURL": "https://github.com/ykhfree/agent-plugins",
       "defaultPrompt": ["A starter prompt of about 50 characters"]
     }
   }
   ```
   - `defaultPrompt`: at most 3 strings, each 128 characters or shorter. Codex ignores extra entries and cuts longer ones.
   - `category` and `capabilities`: use values that OpenAI plugins use. Categories include `Developer Tools`,
     `Productivity`, and `Education & Research`. Capabilities are `Interactive`, `Read`, and `Write`.
   - Add `privacyPolicyURL`, `termsOfServiceURL`, `logo`, `composerIcon`, or `screenshots` only when the file or page exists.
     Put images under `./assets/`.
   - Spec: [plugin-json-spec.md](https://github.com/openai/plugins/blob/main/.agents/skills/plugin-creator/references/plugin-json-spec.md)
     and [Build plugins](https://developers.openai.com/codex/plugins/build/).
4. Write `plugins/{plugin-name}/skills/{skill-name}/SKILL.md` by the portability rules above.
5. Register the plugin in `.claude-plugin/marketplace.json`:
   ```json
   {
     "name": "plugin-name",
     "source": "./plugins/{plugin-name}",
     "description": "Plugin description",
     "version": "1.0.0",
     "author": {"name": "Author Name"}
   }
   ```
6. Register the plugin in `.agents/plugins/marketplace.json` for Codex. Use the same order as step 5:
   ```json
   {
     "name": "plugin-name",
     "source": {"source": "local", "path": "./plugins/{plugin-name}"},
     "policy": {"installation": "AVAILABLE", "authentication": "ON_INSTALL"},
     "category": "Developer Tools"
   }
   ```
   `category` must equal `interface.category` in `.codex-plugin/plugin.json`.
   If this file exists, Codex ignores `.claude-plugin/marketplace.json`, so a plugin missing here cannot be installed in Codex.
7. Add the plugin to the "Available Plugins" section of `README.md`.

## Naming

Only Claude Code puts the plugin name in front of a skill name (`/plugin-name:skill-name`).
Copilot CLI and the skills CLI show the bare skill name, so a generic name such as `review` can clash with another skill.
Give each skill a name that is clear without the plugin name, and keep it short.
Example: a plugin `pr-tools` with a skill `pr-review` runs as `/pr-tools:pr-review` in Claude Code and appears as `pr-review` elsewhere.

## Metadata Synchronization

When you change a plugin, keep these in sync:
1. `plugins/{plugin-name}/.claude-plugin/plugin.json`: `version`, `description`
2. `plugins/{plugin-name}/.codex-plugin/plugin.json`: the same `version` and `description`, and `interface.longDescription`
3. `.claude-plugin/marketplace.json`: the matching entry. Its `version` must equal the `plugin.json` version.
   Claude Code reads the version from `.claude-plugin/plugin.json`, Codex from `.codex-plugin/plugin.json`,
   and Copilot CLI from the marketplace entry.
4. `.agents/plugins/marketplace.json`: the same plugins in the same order, with `category` equal to the Codex manifest.
   This file has no `version` field.
5. `README.md`: the "Available Plugins" section and the plugin documentation

Raise the version on every change that users should receive. Claude Code and Codex keep an installed plugin at its version until the version changes.

## Verification

Run these checks before you push:

```bash
# Claude Code: validate the marketplace and each plugin
claude plugin validate .
claude plugin validate ./plugins/<plugin-name>

# All agents: the two marketplaces and the plugin manifests must agree
python3 - <<'PY'
import json
market = {p["name"]: p for p in json.load(open(".claude-plugin/marketplace.json"))["plugins"]}
codex_market = {p["name"]: p for p in json.load(open(".agents/plugins/marketplace.json"))["plugins"]}
assert list(market) == list(codex_market), ("marketplace plugin lists differ", list(market), list(codex_market))
for name, entry in market.items():
    claude = json.load(open(f"plugins/{name}/.claude-plugin/plugin.json"))
    codex = json.load(open(f"plugins/{name}/.codex-plugin/plugin.json"))
    for key in ("name", "version", "description"):
        assert entry[key] == claude[key] == codex[key], (name, key)
    assert codex["interface"]["longDescription"] == claude["description"], (name, "longDescription")
    assert codex_market[name]["source"]["path"] == entry["source"], (name, "source path")
    assert codex_market[name]["category"] == codex["interface"]["category"], (name, "category")
print("manifests in sync")
PY

# Codex: install into a throwaway CODEX_HOME, so the real ~/.codex stays unchanged
export CODEX_HOME="$(mktemp -d)"
codex plugin marketplace add "$PWD"
codex plugin add <plugin-name>@ykhfree-plugins
codex plugin list
rm -rf "$CODEX_HOME"; unset CODEX_HOME

# Copilot CLI: add the marketplace, install, then remove
copilot plugin marketplace add "$PWD"
copilot plugin install <plugin-name>@ykhfree-plugins
copilot plugin list --json

# Any agent: list the skills that the skills CLI finds
npx skills add "$PWD" --list
```

OpenCode 2.5.1 has no documented command that lists skills. To check a changed skill by hand:
1. Copy `plugins/<plugin>/skills/<skill>` to `<temp dir>/.opencode/skills/<skill>`.
2. Run `opencode` in `<temp dir>`.
3. Type `@<skill>` and check that the skill body loads.

The skills CLI parses frontmatter as strict YAML. Claude Code does not, so it hides this error.
If the list shows a `Skipped ... YAML parse error` line, fix that `SKILL.md`.
A common cause is `: ` (colon and space) inside an unquoted `description`. Rewrite the sentence without it.

For Copilot CLI: if a marketplace named `ykhfree-plugins` is already added from GitHub, remove it first or test on a copy with a different marketplace `name`.

Copilot CLI 1.0.10 installs a plugin from a local-path marketplace with `"source": "live"` and `"enabled": false`, so its skills do not load.
This checks only that Copilot parses the files. To check that the skills load, push first and install from `ykhfree/agent-plugins`. Then `copilot plugin list --json` must show `"enabled": true`.

## Git

Use conventional commit messages, such as `feat: add new skill`, `fix: resolve parsing issue`, or `docs: update README`.

## Plugin Notes

### skillify
- The scripts are Bash. `scripts/validate.sh` also needs Python 3.
- Run the tests of skillify itself from the repository root:
  ```bash
  plugins/skillify/skills/skillify/scripts/run_tests.sh plugins/skillify/skills/skillify
  ```
  The runner runs every test twice: with the current `HOME`, then with `HOME` set to a temporary directory.
- `scripts/validate.sh` gate 9 accepts a skill only under `.claude/skills`, `.agents/skills`, `.codex/skills`, `.opencode/skills`, `~/.config/opencode/skills`, or a Claude Code or Codex plugin cache.
  Run on the source in this repository, the gate fails by design. The installed copy passes.

### explain-ladder
- `scripts/check_diagram.py` needs only Python 3. Level 4 (`scripts/video/`) needs macOS and the venv in `skills/explain-ladder/video.md`.
- Run the tests with the skillify runner from the repository root.
  The video tests find the venv Python through `HOME`, and the runner's second pass changes `HOME`.
  So set `EXPLAIN_VIDEO_PYTHON` first:
  ```bash
  EXPLAIN_VIDEO_PYTHON=~/.venvs/explain-video/bin/python \
    plugins/skillify/skills/skillify/scripts/run_tests.sh plugins/explain-ladder/skills/explain-ladder
  ```
  If the venv Python is missing, the video tests fail. They do not skip.
- To pass gate 9 of `validate.sh`, copy the skill to `<temp dir>/.claude/skills/explain-ladder` and validate the copy.

### jev-delegation
- It needs the `jev` CLI on `PATH` and `TYPESAFE_API_KEY`. The CLI is not published.
- `scripts/verdict.py` holds the trust rules ("Jev decides" and "Jev advises"). `scripts/scan_secrets.py` scans content before it goes to Jev. Both need only Python 3.10 or later.
- The tests never call `jev`. They use the synthetic outputs in `tests/fixtures/jev-output/`, named `<command>.<decide|advise>.json`.
  The integration test fails if the "Jev decides" list in `SKILL.md` and the decide fixtures name different commands.
- Secret-like test values are built at run time. Do not commit a fixture that holds one: GitHub push protection can block it.
- Keep the skill in sync with the CLI: when a `jev` command's flags or output fields change, update `SKILL.md`, `scripts/verdict.py`, and the fixtures, and raise the plugin version.
- Run the tests with the skillify runner from the repository root:
  ```bash
  plugins/skillify/skills/skillify/scripts/run_tests.sh plugins/jev-delegation/skills/jev-delegation
  ```
- To pass gate 9 of `validate.sh`, copy the skill to `<temp dir>/.claude/skills/jev-delegation` and validate the copy.

### quote-check
- `scripts/quote_check.py` needs only Python 3.10 or later.
- Run the tests with the skillify runner from the repository root:
  ```bash
  plugins/skillify/skills/skillify/scripts/run_tests.sh plugins/quote-check/skills/quote-check
  ```
- `tests/fixtures/sample-repo/` holds small synthetic files. The integration test checks fixed line numbers in them.
  If you edit a fixture, update the line numbers in `tests/integration/eval_fixture_test.sh` and `evals/llm.md`.
- To pass gate 9 of `validate.sh`, copy the skill to `<temp dir>/.claude/skills/quote-check` and validate the copy.

### orchestration-policy
- It is opt-in: its `description` tells the agent to load it only when the user asks. Keep that sentence when you edit the description.
- `scripts/route.py` holds the rule order, the outcomes, and the advisor budget. `SKILL.md` defines the facts.
  The integration test fails if a table row in `SKILL.md` and the script give different routes. Change both together.
- `product-behavior` needs exactly one of `same-context` and `splits-by-context`; `route.py` exits 2 otherwise.
  The main session tends to overrate how much of its context a step needs, so "does not split" must be a stated choice.
  The `splits-by-context` row lists the triggers (different packages or layers after a fixed contract, a brief-ready multi-file feature, a long compile-and-fix loop).
  Procedure step 1 asks for the dependency graph of all implementation steps before any of them is routed.
- Run the tests with the skillify runner from the repository root:
  ```bash
  plugins/skillify/skills/skillify/scripts/run_tests.sh plugins/orchestration-policy/skills/orchestration-policy
  ```
- To pass gate 9 of `validate.sh`, copy the skill to `<temp dir>/.claude/skills/orchestration-policy` and validate the copy.
- The subagents it names (`deep-reasoner`, `feature-developer`, `fast-worker`, `log-reader`, `flow-tracer`) are not in this repository. `Explore` is Claude Code's built-in search agent.
  `log-reader` and `Explore` exist to move bulk reading to a small model. Keep model names out of `SKILL.md` and `route.py`, because Codex uses other models; the user's agent files set the model.
  Keep the "Roles" table, so a user without them can map each role to an agent of their own.
- The `fork` role is not an agent. It is the agent tool's fork mode. The "Roles" table in `SKILL.md` names the call for each agent.
  The Codex calls were read from the source at tag `rust-v0.167.1`, not run:
  - Multi-agent v1 (`multi_agent`, on by default): `spawn_agent` with `fork_context: true`. Omitted means no fork.
    v1 rejects `fork_context: true` together with `agent_type`.
  - Multi-agent v2 (`multi_agent_v2`, stable but off by default): `fork_turns` takes `all` or `none` and defaults to `all`.
    So in v2 every spawn copies the conversation unless it sets `none`.
    The sentence under the "Roles" table sets `none` for every role except `fork` and `advisor`.
    This keeps the small-model roles cheap and matches Claude Code, where only a fork copies the conversation.
    v2 rejects `fork_context`. v2 applies `agent_type` to a fork.
  - 0.167.1 spawns a subagent only when the user or a skill explicitly asks for delegation.
    Step 3 of the procedure says that this skill asks for it.
  The agent cannot see which version runs. It sees only the arguments that `spawn_agent` lists.
  So the "Roles" table names the argument (`fork_turns` or `fork_context`), not the version. Keep it that way.
  If an agent tool renames these fields, update the "Roles" table.
- OpenCode (docs read for 2.5.1, not run): the `subagent` tool takes an agent ID, a description, and a prompt. Every subagent starts with a fresh context.
  So the subagent tool cannot be the advisor. The `advisor` row uses a fork instead (see the OpenCode `fork` notes below).
  OpenCode's built-in `explore` subagent fills the `Explore` role. The docs do not name the agent ID parameter of the `subagent` tool, so `SKILL.md` does not name it either.
- OpenCode `fork` (read from the source at tag `v2.5.1`, not run): `scripts/opencode_fork.sh` runs
  `opencode run --session "$OPENCODE_SESSION_ID" --fork --archived` with the brief on stdin.
  - `packages/core/src/tool/plugin/shell.ts` sets `OPENCODE_SESSION_ID` to the calling session in the environment of each shell tool command.
  - `packages/cli/src/session-target.ts` forks with `client.session.fork` when `--session` and `--fork` are both given.
    Without `--fork`, the brief would go into the calling session itself. The script always adds `--fork`, and its test fails without it.
  - `packages/core/src/session/projector.ts` copies only settled history: an unfinished assistant message or a running shell command stays on the parent.
    So a fork made during the agent's own shell call does not copy that call. The fork session keeps the parent's agent, model, and permissions.
  - `packages/cli/src/run/noninteractive.ts` waits until the fork is idle and sets the exit code from the fork's outcome.
    With stdout not a terminal, it writes the reply text to stdout. `UI.println` (tool activity, errors) writes to stderr.
    The script keeps stderr in a temporary file and prints it only when the fork fails, so the parent sees only the reply.
  - The shell tool moves a command to the background after its timeout (`DEFAULT_TIMEOUT_MS`, 2 minutes) and notifies the session when it ends.
    So the fork row tells the agent to wait for that notice, not to run the script again.
    It rejects every permission request in the fork. `--auto` would approve the requests that are not explicitly denied. The script does not pass it.
  - `--archived` keeps the fork out of the session list. The fork is a root session, not a child: it does not send its result to the parent.
  - `advisor` in OpenCode: `scripts/opencode_fork.sh --agent advisor` (or `--model <provider/model[#variant]>`). `packages/core/src/session/runner/model.ts` uses the session's
    `model` before the agent's model, and a fork copies the parent's `model`. So `--agent advisor` alone on `opencode run` would run on the parent's model.
    When `--agent` is passed without `--model`, `opencode_fork.sh` queries `opencode api get /api/agent`, reads that agent's `providerID`/`id`/`variant`, and passes both `--agent` and `--model` to `opencode run --fork` so the fork gets the advisor's prompt, permissions (`*: deny`), and stronger model without duplicating the model name in `AGENTS.md`.
    Verified live on OpenCode v2.4.6 (`--fork`, `--model`, and `--agent advisor` with auto-resolved model).
  - Do not use Code Mode `fetch("opencode:///api/session/current/fork")`. The `opencode_api` flag is local-only: `packages/schema/src/config/flag.ts` says
    "On by default in local and dev builds and unavailable in releases". The plugin session API (`packages/plugin/src/promise/session.ts`) has no `fork`.
- The `advisor` role in Claude Code is a user-defined `advisor` agent, or the built-in advisor tool if that agent is not installed.
  A subagent starts without the conversation, so the agent must read `~/.claude/projects/*/$CLAUDE_CODE_SESSION_ID.jsonl`.
  A subagent's shell has the main session's ID in that variable (checked on Claude Code 2.1.353).
  The `advisor` row checks the agent's description, because an agent that does not read the conversation is not an advisor.
- Codex 0.167.1 has no built-in `advisor` agent type:
  its built-in types are `default`, `explorer`, and `worker`. A Codex user defines `advisor` as an agent role.
  It can see the conversation only in v2 (`agent_type: "advisor"` with `fork_turns: "all"`).
  `spawn_agent` lists `agent_type` only if the config has agent roles (`expose_agent_type`).
  So the `advisor` row tells the agent to check that `spawn_agent` lists the type.
