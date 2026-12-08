# dotfiles — AI dev setup (OpenCode 2 + GSD + Superpowers + CodeGraph)

Provisions the whole setup on **Ubuntu 24.04, Ubuntu 26.04 and Pop!_OS 22.04**: prerequisites,
the tools at pinned versions, and the OpenCode/GSD config and rules.

Only hand-written config and the version pins live here. Anything an installer generates
(`gsd-core/`, `skills/gsd-*`, `skills/polish`, `agents/gsd-*`, `node_modules/`, caches) is NOT tracked.

| Repo path | Purpose |
|---|---|
| `bootstrap.sh` | fresh-machine entry point (curl \| bash): installs git, clones this repo, runs `install.sh` |
| `install.sh` | idempotent installer: `prereqs`, `tools`, `config`, `doctor` steps (default: all) |
| `update.sh` | looks up the latest versions, updates `versions.env`, installs, runs the doctor |
| `versions.env` | pinned versions of Node (major), OpenCode, GSD, Superpowers, CodeGraph, polish |
| `opencode/opencode.json` | → `~/.config/opencode/opencode.json` (models, agents, MCP servers, permissions) |
| `opencode/AGENTS.md` | → `~/.config/opencode/AGENTS.md` (global agent rules, GSD ↔ Superpowers integration) |
| `gsd/defaults.json` | → `~/.gsd/defaults.json` (global GSD defaults incl. `model_overrides`, read at runtime by every project) |
| `bin/gsd-models` | → `~/.local/bin/gsd-models` (switch between Go and free models, see [Go limit fallback](#go-limit-fallback-free-models)) |
| `shell/agent-env.sh` | sourced by a managed block in `~/.bashrc` / `~/.zshrc` (PATH, env switches, no secrets) |
| `skills/polish.opencode.sed` | adapts tgc-skills' `polish` skill (written for Claude Code) to OpenCode |
| `tests/matrix.sh` | Docker test of a fresh install on ubuntu:22.04 / 24.04 / 26.04 |

## New machine
```bash
curl -fsSL https://raw.githubusercontent.com/timb-77/dotfiles/main/bootstrap.sh | bash
```
Run as your normal user (sudo is used for apt only). It clones over HTTPS to `~/dotfiles`; once an SSH key is
set up: `git -C ~/dotfiles remote set-url origin git@github.com:timb-77/dotfiles.git`.
Then log in to OpenCode Go (`opencode auth login`) and open a new shell.

## What `install.sh` does
`./install.sh [all|prereqs|tools|config|doctor] [--dry-run] [--force]`. Every step checks first and only
changes what differs, so re-running it is safe; `--dry-run` shows what would change.

| Step | Does |
|---|---|
| `prereqs` | apt: `ca-certificates curl git jq tar gnupg`; Node.js `NODE_MAJOR` from NodeSource if node is missing/older (Pop!_OS 22.04 ships a far older one); npm global prefix `~/.npm-global` so global installs need no sudo |
| `config` | symlinks the tracked files (table above) and the 3 Superpowers skills GSD agents load (`agent_skills`); writes the `# >>> dotfiles >>>` block into `~/.bashrc` (and `~/.zshrc` if present; old hand-added snippet is replaced, a backup is kept); pins the `gsd` MCP server to `GSD_VERSION`; restarts the OpenCode service if it runs |
| `tools` | OpenCode (`opencode.ai/v2/install --version`), Superpowers (git clone at `SUPERPOWERS_REF`, plugin symlink), CodeGraph (`npm -g`), polish skill (one file from tgc-skills at `TGC_SKILLS_REF`, patched for OpenCode), GSD (`npx @opengsd/gsd-core@GSD_VERSION --opencode --global`) |
| `doctor` | read-only: versions vs. `versions.env`, links, profile block, skill dirs and name clashes, GSD agent models in sync; exit 1 on drift |

`all` runs prereqs → config → tools → doctor. Nothing is ever committed; changes the installers make to tracked
files (e.g. GSD reformatting `opencode.json`) are listed at the end for you to review.

Platform notes: other distributions are refused (`--force` to try anyway). WSL works. The test matrix uses
`ubuntu:22.04` as stand-in for Pop!_OS 22.04 (same base; Pop's own repos are not tested).

## Updating
```bash
./update.sh --check   # pinned vs. latest, release-note links
./update.sh           # apply: rewrites versions.env, installs, runs the doctor
git diff && git commit -am "Update tools: ..."
```
- Run it in go mode (`gsd-models status`); it refuses otherwise, and the GSD installer must bake go-mode models.
  Commit before switching modes: `gsd-models` refuses to switch while `opencode.json` or
  `gsd/defaults.json` has uncommitted edits.
- polish follows tgc-skills' `main`, but the pin only moves when `skills/polish/SKILL.md` changed. If the
  patched lines changed upstream, `install.sh` aborts — review `skills/polish.opencode.sed`.
- `NODE_MAJOR` is changed by hand. OpenCode's self-update is disabled (`OPENCODE_DISABLE_AUTOUPDATE` in
  `shell/agent-env.sh`) so the pin holds; don't use `opencode upgrade` or OpenCode's `/gsd-update`.
- The GSD installer also reformats `opencode.json` and re-adds a v1-style `permission` block (GSD's allow rules).
  That is harmless: the native `permissions` array comes later and the last matching rule wins.
- Claude Code's GSD (`~/.claude`) is not managed here; update it with `/gsd-update` inside Claude Code.

## Models (OpenCode Go)
| Tier | Where | Model |
|---|---|---|
| Daily coding | `opencode.json` → `model`, `agents.build` (main chat, GSD orchestrator, Superpowers skills) | `opencode-go/kimi-k2.7-code` |
| Heavy (planning/debugging) | `agents.plan`; GSD planner/roadmapper/debugger/verifiers/code reviewer | `opencode-go/deepseek-v4-pro` |
| Heavy, on demand | `agents.deep` (pick with Tab; pricier) | `opencode-go/kimi-k3` |
| Fast / high volume | `agents.explore/title/summary/compaction`; GSD mappers/researchers/doc agents | `opencode-go/deepseek-v4.1-flash` |
| Fallback (Go limit) | `agents.free` (pick with Tab); `gsd-models free` switches GSD + helper agents too | `opencode/deepseek-v4.1-flash-free` (+ see below) |

- GSD roles: `gsd/defaults.json` → `model_overrides`. On OpenCode, GSD writes these into each
  agent file (`model:` line) at install time, so after editing re-run:
  `npx -y --package=@opengsd/gsd-core@<version> -- gsd-core --opencode --global` (`/gsd-update` does it too).
- Projects keep `model_profile: "inherit"`; `model_overrides` takes precedence over it.
- Go limits are per model (5h = 20%, week = 50% of the monthly budget), so roles are spread across models.

## Go limit fallback (free models)
When OpenCode Go reports "usage limit reached (5-hour …)", every Go model stops — the main chat, all GSD
subagents and the hidden title/summary/compaction agents. Fallbacks:

- **Main chat:** press Tab to the `free` agent (`opencode/deepseek-v4.1-flash-free`). Always available.
- **Everything:** `gsd-models free` (linked into `~/.local/bin` by `link.sh`). It translates
  `gsd/defaults.json` → `model_overrides` and OpenCode's explore/title/summary/compaction agents to free models,
  sets `default_agent: "free"`, re-runs the GSD installer (pinned to the installed version) and restarts the
  OpenCode service. `gsd-models go` reverses it byte for byte; `gsd-models status` shows the mode and whether
  the baked agent files match.

| Tier | Go | Free | Free model data policy |
|---|---|---|---|
| Heavy | `opencode-go/deepseek-v4-pro` | `opencode/beam-free` | no training, retained 30 days |
| Code | `opencode-go/kimi-k2.7-code` | `opencode/deepseek-v4.1-flash-free` | zero retention |
| Fast | `opencode-go/deepseek-v4.1-flash` | `opencode/hy4-flash-free` | zero retention |

- Free models are on the separate `opencode/` provider (no login needed) and are **time-limited**: when OpenCode
  retires one, update the table in `bin/gsd-models` and here. Models that train on your data (e.g. `big-pickle`)
  are deliberately not used.
- Free mode shows `gsd/defaults.json` and `opencode/opencode.json` as modified — don't commit in free mode;
  switch back with `gsd-models go` first. The script refuses to switch if those files have other edits.
- `build`, `plan` and `deep` stay on Go models in free mode.

## OpenCode 2 notes
- After editing config, run `opencode service restart`: the background service (`opencode serve --service`)
  keeps the config it started with, and `opencode debug ...` talks to it. `--standalone` uses a fresh server.
- Only `opencode.json` is loaded from `~/.config/opencode`; `config.json` is ignored (removed from this repo).
- `~/.config/opencode/cli.json` (terminal-client settings) is deliberately not tracked: the client rewrites it
  whenever a setting changes and replaces a symlink with a regular file.
- No LSP support (language servers, LSP diagnostics). Use lint/typecheck commands instead.
- Local Ollama models are detected automatically; no provider entry needed.
- `opencode mcp list` (2.4.2) reports "No MCP servers configured" even for valid config. Check
  `opencode debug config --standalone` instead.
- `OPENCODE_DISABLE_CLAUDE_CODE_SKILLS` (in `shell/agent-env.sh`) is still honored.

## Secrets
Never commit keys. Use `{env:VAR}` in `opencode.json` and set the variable in your shell profile.
