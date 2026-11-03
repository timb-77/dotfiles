# dotfiles — AI dev setup (OpenCode + GSD + Superpowers + CodeGraph)

Only hand-written config lives here. Anything an installer generates
(`gsd-core/`, `skills/gsd-*`, `agents/gsd-*`, `node_modules/`, caches) is NOT tracked.

| Repo path | Linked to |
|---|---|
| `opencode/opencode.json` | `~/.config/opencode/opencode.json` |
| `opencode/config.json` | `~/.config/opencode/config.json` |
| `opencode/AGENTS.md` | `~/.config/opencode/AGENTS.md` (global agent rules, GSD ↔ Superpowers integration) |
| `shell/agent-env.sh` | sourced from `~/.bashrc` / `~/.zshrc` (env switches, no secrets) |
| `gsd/defaults.json` | `~/.gsd/defaults.json` (seed config for *new* GSD projects only) |

## New machine
1. `git clone <repo> ~/dotfiles && ~/dotfiles/link.sh`
   and add to `~/.bashrc` / `~/.zshrc`: `[ -f "$HOME/dotfiles/shell/agent-env.sh" ] && . "$HOME/dotfiles/shell/agent-env.sh"`
2. Install tools (to be scripted in `bootstrap.sh`): OpenCode, GSD (`--opencode --global`), Superpowers, CodeGraph.

## Updating GSD
GSD is installed globally for OpenCode (`~/.config/opencode`) and Claude Code (`~/.claude`).
Run `/gsd-update` in each runtime. Then bump the pinned version of the `gsd` MCP server in
`opencode/opencode.json` (`@opengsd/gsd-core@X.Y.Z`) to match — the installer does not touch an existing entry.

## Models (OpenCode Go)
- Session: `opencode/opencode.json` → `model` (main chat / GSD orchestrator), `small_model` (titles, summaries).
- GSD roles: `gsd/defaults.json` → `model_overrides`. On OpenCode, GSD writes these into each
  agent file (`model:` line) at install time, so after editing re-run:
  `npx -y --package=@opengsd/gsd-core@<version> -- gsd-core --opencode --global` (`/gsd-update` does it too).
- Projects keep `model_profile: "inherit"` so these apply.
- Go limits are per model (5h = 20%, week = 50% of the monthly budget), so roles are spread across models.

## Secrets
Never commit keys. Use `{env:VAR}` in `opencode.json` and set the variable in your shell profile.
