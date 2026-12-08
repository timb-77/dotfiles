# Tools: OpenCode 2, Superpowers, CodeGraph, polish skill, GSD - each at the version in versions.env.
# shellcheck shell=bash
# Version variables (SUPERPOWERS_REF, ...) come from versions.env via load_versions.
# shellcheck disable=SC2153

SUPERPOWERS_REPO="https://github.com/obra/superpowers.git"
TGC_RAW="https://raw.githubusercontent.com/EternallLight/tgc-skills"

install_tools() {
  section "Tools"
  command -v node >/dev/null || [ "$DRY_RUN" = 1 ] || die "node not found - run: ./install.sh prereqs"
  install_opencode
  install_superpowers
  install_codegraph
  install_polish
  install_gsd
}

install_opencode() {
  local have; have="$(version_of opencode --version)"
  if [ "$have" = "$OPENCODE_VERSION" ]; then ok "opencode $have"; return; fi
  run_sh "curl -fsSL https://opencode.ai/v2/install | bash -s -- --version $OPENCODE_VERSION --no-modify-path"
  [ "$DRY_RUN" = 1 ] || changed "opencode ${have:-none} -> $(version_of opencode --version)"
}

install_superpowers() {
  local dir="$OC_DIR/superpowers"
  if [ ! -d "$dir/.git" ]; then
    [ -e "$dir" ] && die "$dir exists but is not a git clone - move it away first"
    run git clone --quiet "$SUPERPOWERS_REPO" "$dir"
    run git -C "$dir" -c advice.detachedHead=false checkout --quiet "$SUPERPOWERS_REF"
    changed "superpowers cloned at $SUPERPOWERS_REF"
  elif [ -n "$(git -C "$dir" status --porcelain)" ]; then
    warn "superpowers: $dir has local changes - left as is (expected $SUPERPOWERS_REF)"
  else
    local have; have="$(git -C "$dir" describe --tags --exact-match 2>/dev/null || git -C "$dir" rev-parse HEAD)"
    if [ "$have" = "$SUPERPOWERS_REF" ]; then
      ok "superpowers $have"
    else
      run git -C "$dir" fetch --quiet --tags origin
      run git -C "$dir" -c advice.detachedHead=false checkout --quiet "$SUPERPOWERS_REF"
      changed "superpowers $have -> $SUPERPOWERS_REF"
    fi
  fi
  link_abs "$dir/.opencode/plugins/superpowers.js" "$OC_DIR/plugins/superpowers.js"
}

install_codegraph() {
  local have; have="$(version_of codegraph --version)"
  if [ "$have" = "$CODEGRAPH_VERSION" ]; then ok "codegraph $have"; return; fi
  run npm install -g --no-fund --no-audit --loglevel=error "@colbymchenry/codegraph@$CODEGRAPH_VERSION"
  changed "codegraph ${have:-none} -> $CODEGRAPH_VERSION"
}

# polish: one skill from tgc-skills, adapted to OpenCode by skills/polish.opencode.sed.
install_polish() {
  local dst="$OC_DIR/skills/polish" sed_file="$DOT/skills/polish.opencode.sed"
  if [ -f "$dst/SKILL.md" ] && [ "$(cat "$dst/.source" 2>/dev/null)" = "$TGC_SKILLS_REF" ]; then
    ok "polish skill @ ${TGC_SKILLS_REF:0:7}"; return
  fi
  if [ "$DRY_RUN" = 1 ]; then
    printf '  dry-run  fetch polish/SKILL.md @ %s, apply %s, write %s\n' "${TGC_SKILLS_REF:0:7}" "${sed_file#"$DOT"/}" "$dst"
    return
  fi
  local tmp; tmp="$(mktemp -d)"
  curl -fsSL "$TGC_RAW/$TGC_SKILLS_REF/skills/polish/SKILL.md" -o "$tmp/upstream.md" \
    || { rm -rf "$tmp"; die "could not download polish/SKILL.md @ $TGC_SKILLS_REF"; }
  sed -f "$sed_file" "$tmp/upstream.md" > "$tmp/SKILL.md"
  local want got
  want="$(grep -cE '^s' "$sed_file")"
  got="$( (diff "$tmp/upstream.md" "$tmp/SKILL.md" || true) | grep -c '^>' || true)"
  if [ "$got" != "$want" ]; then
    rm -rf "$tmp"
    die "polish: ${sed_file#"$DOT"/} changed $got lines, expected $want - upstream text changed; review the patch"
  fi
  mkdir -p "$dst"
  mv "$tmp/SKILL.md" "$dst/SKILL.md"
  printf '%s\n' "$TGC_SKILLS_REF" > "$dst/.source"
  rm -rf "$tmp"
  changed "polish skill @ ${TGC_SKILLS_REF:0:7} -> $dst"
}

install_gsd() {
  local have; have="$(cat "$OC_DIR/gsd-core/VERSION" 2>/dev/null || true)"
  if [ "$have" = "$GSD_VERSION" ]; then ok "gsd $have"; return; fi
  # The installer bakes model_overrides from ~/.gsd/defaults.json into the agent files and edits
  # opencode.json, so the config links must exist and the repo must be in go mode.
  [ -L "$HOME/.gsd/defaults.json" ] || [ "$DRY_RUN" = 1 ] || die "$HOME/.gsd/defaults.json is not linked - run: ./install.sh config"
  local mode; mode="$(gsd_mode)"
  if [ "$mode" != go ] && [ "$DRY_RUN" != 1 ]; then
    die "gsd-models mode is '$mode' - run 'gsd-models go' before installing GSD $GSD_VERSION"
  fi
  run npx -y --loglevel=error --package="@opengsd/gsd-core@$GSD_VERSION" -- gsd-core --opencode --global
  changed "gsd ${have:-none} -> $GSD_VERSION"
}
