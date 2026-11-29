# dotfiles — AI dev setup (OpenCode 2 + GSD + Superpowers + CodeGraph)

Only hand-written config lives here. Anything an installer generates
(`gsd-core/`, `skills/gsd-*`, `agents/gsd-*`, `node_modules/`, caches) is NOT tracked.

| Repo path | Linked to |
|---|---|
| `opencode/opencode.json` | `~/.config/opencode/opencode.json` (models, agents, MCP servers, permissions) |
| `opencode/AGENTS.md` | `~/.config/opencode/AGENTS.md` (global agent rules, GSD ↔ Superpowers integration) |
| `shell/agent-env.sh` | sourced from `~/.bashrc` / `~/.zshrc` (env switches, no secrets) |
| `gsd/defaults.json` | `~/.gsd/defaults.json` (global GSD defaults incl. `model_overrides`, read at runtime by every project) |
| `bin/gsd-models` | `~/.local/bin/gsd-models` (switch between Go and free models, see [Go limit fallback](#go-limit-fallback-free-models)) |

## New machine
1. Prerequisites: Node ≥ 24 (required by GSD 1.23+; on Ubuntu use NodeSource `setup_24.x`).
2. `git clone <repo> ~/dotfiles && ~/dotfiles/link.sh`
   and add to `~/.bashrc` / `~/.zshrc`: `[ -f "$HOME/dotfiles/shell/agent-env.sh" ] && . "$HOME/dotfiles/shell/agent-env.sh"`
3. Install tools (to be scripted in `bootstrap.sh`):
   - OpenCode 2: `curl -fsSL https://opencode.ai/v2/install | bash`
   - GSD: `npx -y --package=@opengsd/gsd-core@latest -- gsd-core --opencode --global`
   - Superpowers, CodeGraph.

## Updating GSD
GSD is installed globally for OpenCode (`~/.config/opencode`) and Claude Code (`~/.claude`).
Run `/gsd-update` in each runtime. Then bump the pinned version of the `gsd` MCP server in
`opencode/opencode.json` (`@opengsd/gsd-core@X.Y.Z`) to match — the installer does not touch an existing entry.

The installer also reformats `opencode.json` and re-adds a v1-style `permission` block (GSD's allow rules).
That is harmless: the native `permissions` array comes later and the last matching rule wins. Review the diff
and commit.

Update in go mode (`gsd-models status`), and commit the MCP pin bump before switching modes: `gsd-models`
refuses to switch while `opencode.json` or `gsd/defaults.json` has uncommitted edits.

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
