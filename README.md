# Agent Plugins Marketplace

A collection of plugins for AI coding agents. One repository works with Claude Code, Codex, GitHub Copilot CLI, OpenCode, and any agent that supports [Agent Skills](https://agentskills.io).

🔗 **Repository**: [https://github.com/ykhfree/agent-plugins](https://github.com/ykhfree/agent-plugins)

## Available Plugins

### Skillify (`skillify`)
Turns a validated solution or a recurring failure into a permanent skill with scripts, tests, evals, and a deterministic validation gate.

### Explain Ladder (`explain-ladder`)
Re-explains a topic in a new form when the user still does not understand: STE prose, then an ASCII diagram, then a step-by-step HTML page (2D, or a 3D scene for topics with depth), then a narrated video.

### Jev Delegation (`jev-delegation`)
Hands narrow judgments to TypeSafe's Jev model through the jev CLI, and says which Jev verdicts to act on and which only advise.

### Quote Check (`quote-check`)
Checks that each quote a review or investigation report rests on appears verbatim in its file, returns the surrounding lines, and leaves the judgment of the claim to the agent.

### Orchestration Policy (`orchestration-policy`)
An opt-in policy that routes each step of a coding task to the main session, a subagent, or an advisor model, by ordered rules. Loads only when the user asks for it.

## Installation

The marketplace name is `ykhfree-plugins`. Each agent installs a plugin as `<plugin>@ykhfree-plugins`.

### Claude Code
```bash
/plugin marketplace add ykhfree/agent-plugins
/plugin install skillify@ykhfree-plugins
```

### Codex
```bash
codex plugin marketplace add ykhfree/agent-plugins
codex plugin add skillify@ykhfree-plugins
```

### GitHub Copilot CLI
```bash
copilot plugin marketplace add ykhfree/agent-plugins
copilot plugin install skillify@ykhfree-plugins
```

### OpenCode
OpenCode has no plugin marketplace. It loads skills from skill directories.
Install a skill with the [skills CLI](https://github.com/vercel-labs/skills):
```bash
npx skills add ykhfree/agent-plugins -a opencode -g --skill skillify
```
- `-g` installs to `~/.config/opencode/skills/`. Without `-g`, the skill goes to `.agents/skills/` in the current project.
- To get a new version, run `npx skills update`.

Or copy the skill directory by hand:
```bash
git clone https://github.com/ykhfree/agent-plugins
mkdir -p ~/.config/opencode/skills
cp -R agent-plugins/plugins/skillify/skills/skillify ~/.config/opencode/skills/
```

Or load every skill from a clone. Add its `plugins` directory to the `skills` list in `opencode.json`, and run `git pull` to update:
```json
{
  "$schema": "https://opencode.ai/config.json",
  "skills": ["~/agent-plugins/plugins"]
}
```
Use the `plugins` directory, not the repository root. OpenCode loads each Markdown file at a source root as a skill, so the root `README.md` and `AGENTS.md` would load too.

Notes:
- OpenCode also reads `~/.agents/skills` and `~/.claude/skills`. A skill that you copied there for Codex or Claude Code loads in OpenCode too.
- OpenCode does not read the Claude Code or Codex plugin cache. A plugin installed with `/plugin install` or `codex plugin add` does not appear in OpenCode.
- To load a skill directly, type `@<skill-name>` in the prompt, for example `@skillify`.

### Other agents (Cursor, Gemini CLI, and more)
Install the skills directly with the [skills CLI](https://github.com/vercel-labs/skills):
```bash
npx skills add ykhfree/agent-plugins
```

## Plugin Documentation

### Skillify

#### Usage

Ask in natural language, for example "skillify this", "이걸 스킬로 만들어", or "재발 방지".
The agent picks the `skillify` skill from its description.

In Claude Code, you can also call it directly:
```bash
/skillify:skillify
```

#### What it does

The skill runs a 13-step procedure. The result is a skill directory, not a chat summary:
- `SKILL.md` with trigger phrases in `description`
- `scripts/` for every step that code can do
- `tests/unit/` and `tests/integration/`
- `evals/llm.md` and `evals/resolver.md`

Bundled scripts:

| Script | Purpose |
|---|---|
| `scripts/audit_duplicates.sh` | Finds existing skills with the same name or keywords |
| `scripts/scaffold.sh` | Creates the directory layout of a new skill |
| `scripts/validate.sh` | Runs the structure gate (frontmatter, hedging words, scripts, tests, evals, location, `HOME` pollution) |
| `scripts/run_tests.sh` | Runs every test with the current `HOME`, then with a temporary `HOME` |
| `scripts/check_recommended_skills.sh` | Lists which recommended helper skills are installed |

#### Requirements

- Bash
- Python 3 (`scripts/validate.sh` uses it to parse `SKILL.md` and the evals)
- `jq`, if you add a hook to a JSON settings file. The skill shows you the hook and waits for your approval before it writes one.

### Explain Ladder

#### Usage

Ask a question first. If the answer is still unclear, say so, for example "아직 모르겠어", "더 쉽게 설명해", or "still not clear".
The agent picks the `explain-ladder` skill from its description and climbs one level.
To jump to a level, name it: "그림으로 보여줘", "HTML로 설명해", "3D로 보여줘", or "영상으로 설명해".

In Claude Code, you can also call it directly:
```bash
/explain-ladder:explain-ladder
```

#### Levels

| Level | Form | Rules |
|---|---|---|
| 1 | STE prose | Answer first, one point per sentence, one term per concept |
| 2 | ASCII diagram | ASCII symbols only, 72 columns or narrower, 3 to 9 boxes, checked by `scripts/check_diagram.py` |
| 3 | Single-file HTML page | One step per screen, previous/next buttons, arrow keys, step counter. A 3D variant (three.js) for topics with depth, in `skills/explain-ladder/3d.md` |
| 4 | Narrated video | Offered only; built on request with `scripts/video/build.py` (Manim, macOS `say`, ffmpeg) |

#### Requirements

- Python 3 for `scripts/check_diagram.py` (standard library only)
- Level 3, 3D variant: nothing to install. The page loads three.js 0.160.0 from cdn.jsdelivr.net, checked with `integrity` hashes
- Level 4 only: macOS, Homebrew `ffmpeg`, `cairo`, `pango`, `pkg-config`, and a Python 3.13 venv with Manim 0.22.0 and Pillow 13 or later.
  `skills/explain-ladder/video.md` has the setup commands.

### Jev Delegation

#### Usage

The agent loads the `jev-delegation` skill before its first `jev` call, or when a judgment spans many items:
a large log to search, many search hits to rank, fetched pages to screen, screenshots to rank or click, or a photo to check for named objects.
A short pointer in your agent instructions (for example `~/.claude/CLAUDE.md`) makes the agent load it first.

In Claude Code, you can also call it directly:
```bash
/jev-delegation:jev-delegation
```

#### What it covers

| Part | Content |
|---|---|
| Commands | `find`, `rank`, `screen`, `search`, `which`, `locate`, `detect` |
| Images | Only fixture or dev screens, and public-domain or fixture photos with no people |
| Never delegate | Generative work, arithmetic, a few items already in context, real secrets |
| Jev decides | Verdicts the agent acts on without re-reading the item |
| Jev advises | Verdicts the agent checks against the source |
| `scripts/scan_secrets.py` | Scans files before they go to Jev, and prints `path:line: pattern` without the value |
| `scripts/verdict.py` | Reads one `jev` result and says whether it decides (exit 0) or only advises (exit 1) |

#### Requirements

- The `jev` CLI on `PATH`. It is not published, so this plugin is useful only where `jev` is installed.
- `TYPESAFE_API_KEY` in the environment. Every `jev` call is a billed TypeSafe request.
- Python 3.10 or later for the scripts.

### Quote Check

#### Usage

The agent loads the `quote-check` skill before it sends a code review, investigation, or root-cause report that cites code or docs it did not change.
You can also ask for it: "인용 확인해줘", "근거 확인", or "quote check".

In Claude Code, you can also call it directly:
```bash
/quote-check:quote-check
```

#### How it works

1. The agent writes each key claim as `{"claim", "file", "quote"}` in a JSON list.
2. `scripts/quote_check.py` looks for each quote in its file. It ignores whitespace differences and curly quotes.
3. The script gives each claim one verdict: `found` (with the line range and 15 lines on each side), `fabricated`, or `file_missing`.
4. The agent reads each `found` section and decides if it supports, contradicts, or does not settle the claim.
5. The agent reports only supported claims, and labels the claims it could not settle as unverified.

The script does not judge claims. In an eval on the same sections, Claude judged 39 of 39 correctly and a small model judge 34 of 39.

#### Requirements

- Python 3.10 or later. The script uses only the standard library.

### Orchestration Policy

#### Usage

The skill loads only when you ask for it. Its description tells the agent not to load it on its own.
Ask in natural language, for example "오케스트레이션 정책 적용해" or "apply the orchestration policy".
After it loads, the agent applies it to every task in the session until you say to stop.

In Claude Code, you can also call it directly:
```bash
/orchestration-policy:orchestration-policy
```

#### What it covers

| Part | Content |
|---|---|
| Roles | Main session, `deep-reasoner`, a fork of the session, `log-reader`, `feature-developer`, `fast-worker`, `Explore`, `flow-tracer`, critic, advisor |
| Dependency graph | Before it routes implementation steps, the agent finds the contract steps that come first and the steps that can then run in parallel |
| Step facts | Seven rules, evaluated top to bottom; the first match wins. If none matches, the main session does the step. Product-behavior work must be judged `same-context` or `splits-by-context`, with concrete triggers for the split |
| Search facts | Who searches, by how hard the search is |
| Advisor events | When to consult, when not to, and at most 3 consults per task |
| `scripts/route.py` | Applies the rules to the facts the agent judged, and stops a 4th advisor consult |
| `scripts/opencode_fork.sh` | In OpenCode, forks the session with `opencode run --fork`, runs one step in the fork, and prints the fork's reply |

#### Requirements

- Subagents with the role names above. The plugin does not include them.
  If an agent is not installed, the main session does that step itself.
- For the fork role, an agent tool that can copy the conversation into a subagent:
  the Agent tool's `fork` type in Claude Code, or `spawn_agent` with `fork_turns` or `fork_context` in Codex.
  Without one, the main session does that step itself.
  OpenCode's subagent tool has no fork mode. In OpenCode, the skill's `scripts/opencode_fork.sh` forks the session with `opencode run --fork` instead.
  It needs Bash and the `opencode` CLI on `PATH`. The fork cannot ask you for permission, so OpenCode rejects every action in it that needs approval.
- An advisor model that sees the conversation. In Claude Code, it is an `advisor` agent that you define in `~/.claude/agents/advisor.md`,
  or the built-in advisor tool if you have no such agent. A Claude Code subagent starts without the conversation.
  So the agent must read the session transcript itself, and its `description` must say that it does.
  In Codex, it is an `advisor` agent role that you define. It needs a `spawn_agent` tool that has `fork_turns`.
  Without one, the agent asks the user at each consult point.
  In OpenCode, either define an `advisor` agent with a stronger model in `~/.config/opencode/agents/advisor.md`
  (or `.opencode/agents/advisor.md`), or name a stronger model (`provider/model` or `provider/model#variant`) in
  your instructions, for example in `AGENTS.md`.
  With an `advisor` agent, `scripts/opencode_fork.sh --agent advisor` resolves the agent's model automatically
  and runs the fork with that agent's prompt, permissions, and model. Without one, `scripts/opencode_fork.sh --model`
  forks onto the named model directly.
- In OpenCode, define each role as an agent with `mode: subagent` in `.opencode/agents/<role>.md` or `~/.config/opencode/agents/<role>.md`.
  The built-in `explore` subagent fills the `Explore` role.
- Python 3.10 or later for the script.

## Contributing

To add a plugin, follow the portability rules in [AGENTS.md](AGENTS.md).

## License

MIT
