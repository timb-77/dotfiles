# Config: symlink tracked files into place, shell profile block, gsd MCP pin, service restart.
# shellcheck shell=bash

# Superpowers skills that GSD agents load via agent_skills ("global:<name>"). GSD resolves
# global: skills in ~/.config/opencode/skills; the targets live in the Superpowers checkout,
# which projects whitelist via agent_skills_security.trusted_global_roots.
GSD_SUPERPOWERS_SKILLS=(test-driven-development verification-before-completion systematic-debugging)

# link_abs <absolute source> <absolute target>: idempotent symlink; an existing different file
# or link is moved aside to <target>.pre-dotfiles.
link_abs() {
  local src="$1" dst="$2"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then ok "$dst"; return; fi
  run mkdir -p "$(dirname "$dst")"
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    run mv "$dst" "$dst.pre-dotfiles"
    info "moved $dst -> $dst.pre-dotfiles"
  fi
  run ln -s "$src" "$dst"
  changed "linked $dst"
}

# link <repo-relative source> <absolute target>
link() { link_abs "$DOT/$1" "$2"; }

config_links() {
  section "Config links"
  link opencode/opencode.json "$OC_DIR/opencode.json"
  link opencode/AGENTS.md     "$OC_DIR/AGENTS.md"
  link gsd/defaults.json      "$HOME/.gsd/defaults.json"
  link bin/gsd-models         "$HOME/.local/bin/gsd-models"
  local s
  for s in "${GSD_SUPERPOWERS_SKILLS[@]}"; do
    link_abs "$OC_DIR/superpowers/skills/$s" "$OC_DIR/skills/$s"
  done
}

config_profile() {
  section "Shell profile"
  ensure_block "$HOME/.bashrc"
  [ -f "$HOME/.zshrc" ] && ensure_block "$HOME/.zshrc"
  return 0
}

# The gsd MCP server entry must run the same GSD version as the installed workflows.
config_mcp_pin() {
  section "GSD MCP server pin"
  local f="$DOT/opencode/opencode.json" want="@opengsd/gsd-core@$GSD_VERSION" have
  have="$(jq -r '.mcp.gsd.command // [] | map(select(startswith("@opengsd/gsd-core"))) | .[0] // empty' "$f")"
  if [ -z "$have" ]; then warn "no gsd MCP entry in opencode.json (the GSD installer adds it)"; return; fi
  if [ "$have" = "$want" ]; then ok "mcp.gsd -> $have"; return; fi
  local mode; mode="$(gsd_mode)"
  if [ "$mode" != go ]; then warn "mcp.gsd is $have, want $want - not changed in '$mode' mode (run 'gsd-models go')"; return; fi
  if [ "$DRY_RUN" = 1 ]; then printf '  dry-run  set mcp.gsd to %s\n' "$want"; return; fi
  local tmp; tmp="$(mktemp "$f.XXXXXX")"
  jq --indent 2 --arg v "$want" \
    '.mcp.gsd.command |= map(if startswith("@opengsd/gsd-core") then $v else . end)' "$f" > "$tmp"
  chmod --reference="$f" "$tmp"; mv "$tmp" "$f"
  changed "mcp.gsd: $have -> $want"
}

config_service() {
  command -v opencode >/dev/null || return 0
  if opencode service status 2>/dev/null | grep -qi running; then
    run opencode service restart >/dev/null 2>&1 || warn "opencode service restart failed"
    info "restarted the OpenCode background service (it caches config)"
  fi
}

config_all() {
  config_links
  config_profile
  if [ -f "$OC_DIR/gsd-core/VERSION" ]; then config_mcp_pin; fi
  config_service
}

repo_status() {
  local st; st="$(git -C "$DOT" status --short 2>/dev/null || true)"
  if [ -n "$st" ]; then
    section "Uncommitted changes in $DOT (review and commit; nothing is committed automatically)"
    printf '%s\n' "$st" | sed 's/^/  /'
  fi
}
