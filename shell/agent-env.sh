# shellcheck shell=sh
# Environment for the AI dev setup (OpenCode + GSD + Superpowers + CodeGraph).
# Sourced from the managed block in ~/.bashrc (and ~/.zshrc) written by install.sh.
# Never put secrets here.

# User-level tool locations: OpenCode's installer, npm's global prefix (CodeGraph), ~/.local/bin (gsd-models).
for _dotfiles_dir in "$HOME/.local/bin" "$HOME/.npm-global/bin" "$HOME/.opencode/bin"; do
  case ":$PATH:" in
    *":$_dotfiles_dir:"*) ;;
    *) [ -d "$_dotfiles_dir" ] && PATH="$_dotfiles_dir:$PATH" ;;
  esac
done
unset _dotfiles_dir
export PATH

# OpenCode also reads ~/.claude/skills (Claude Code's skills). GSD installs its
# Claude-flavored skills there, which point at ~/.claude/gsd-core and clash by
# name with the OpenCode copies (OpenCode then picks one non-deterministically).
export OPENCODE_DISABLE_CLAUDE_CODE_SKILLS=1

# Versions are pinned in ~/dotfiles/versions.env; update with ~/dotfiles/update.sh,
# not by OpenCode's self-update.
export OPENCODE_DISABLE_AUTOUPDATE=1
