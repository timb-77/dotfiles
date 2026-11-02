# Environment for the AI dev setup (OpenCode + GSD + Superpowers + CodeGraph).
# Sourced from ~/.bashrc (and ~/.zshrc). Never put secrets here.

# OpenCode also reads ~/.claude/skills (Claude Code's skills). GSD installs its
# Claude-flavored skills there, which point at ~/.claude/gsd-core and clash by
# name with the OpenCode copies (OpenCode then picks one non-deterministically).
export OPENCODE_DISABLE_CLAUDE_CODE_SKILLS=1
