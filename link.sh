#!/usr/bin/env bash
# Symlink tracked config files into place. Safe to re-run.
# Existing real files are moved aside to <file>.pre-dotfiles before linking.
set -euo pipefail
DOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

link() { # link <repo-relative source> <absolute target>
  local src="$DOT/$1" dst="$2"
  mkdir -p "$(dirname "$dst")"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then echo "ok      $dst"; return; fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then mv "$dst" "$dst.pre-dotfiles"; echo "moved   $dst -> $dst.pre-dotfiles"; fi
  ln -s "$src" "$dst"; echo "linked  $dst"
}

link opencode/opencode.json "$HOME/.config/opencode/opencode.json"
link opencode/config.json   "$HOME/.config/opencode/config.json"
link opencode/AGENTS.md     "$HOME/.config/opencode/AGENTS.md"
link gsd/defaults.json      "$HOME/.gsd/defaults.json"

# Superpowers skills that GSD agents load via agent_skills ("global:<name>").
# GSD resolves global: skills in ~/.config/opencode/skills; the targets live in the
# Superpowers plugin checkout, which projects whitelist via
# agent_skills_security.trusted_global_roots.
SP="$HOME/.config/opencode/superpowers/skills"
for s in test-driven-development verification-before-completion systematic-debugging; do
  dst="$HOME/.config/opencode/skills/$s"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$SP/$s" ]; then echo "ok      $dst"; continue; fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then echo "SKIP    $dst exists and is not our symlink"; continue; fi
  ln -s "$SP/$s" "$dst"; echo "linked  $dst"
done
