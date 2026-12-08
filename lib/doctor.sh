# Doctor: read-only checks that the machine matches versions.env and the repo's config.
# shellcheck shell=bash

_DOC_FAIL=0
pass() { printf '  %sPASS%s  %s\n' "$_G" "$_N" "$*"; }
fail() { printf '  %sFAIL%s  %s\n' "$_R" "$_N" "$*"; _DOC_FAIL=1; }
check() { # check <label> <cmd...>: PASS if the command succeeds
  local label="$1"; shift
  if "$@" >/dev/null 2>&1; then pass "$label"; else fail "$label"; fi
}
check_eq() { # check_eq <label> <have> <want>
  if [ "$2" = "$3" ]; then pass "$1 $2"; else fail "$1: have '${2:-none}', want '$3'"; fi
}
check_link() { # check_link <target> <expected source>
  if [ -L "$1" ] && [ "$(readlink "$1")" = "$2" ] && [ -e "$1" ]; then pass "link $1"
  else fail "link $1 -> $2 (have: $(readlink "$1" 2>/dev/null || echo missing))"; fi
}

run_doctor() {
  section "Doctor"
  _DOC_FAIL=0
  local major; major="$(node -v 2>/dev/null | sed -E 's/^v([0-9]+).*/\1/')"
  if [ -n "$major" ] && [ "$major" -ge "$NODE_MAJOR" ]; then pass "node $(node -v)"; else fail "node: have '${major:-none}', want >= $NODE_MAJOR"; fi
  local c
  for c in git curl jq; do check "$c" command -v "$c"; done

  check_eq "opencode" "$(version_of opencode --version)" "$OPENCODE_VERSION"
  check_eq "codegraph" "$(version_of codegraph --version)" "$CODEGRAPH_VERSION"
  check_eq "gsd" "$(cat "$OC_DIR/gsd-core/VERSION" 2>/dev/null)" "$GSD_VERSION"
  local sp="$OC_DIR/superpowers"
  check_eq "superpowers" "$(git -C "$sp" describe --tags --exact-match 2>/dev/null || git -C "$sp" rev-parse HEAD 2>/dev/null)" "$SUPERPOWERS_REF"
  check_eq "polish skill" "$(cat "$OC_DIR/skills/polish/.source" 2>/dev/null)" "$TGC_SKILLS_REF"
  check_eq "mcp.gsd pin" "$(jq -r '.mcp.gsd.command // [] | map(select(startswith("@opengsd/gsd-core"))) | .[0] // empty' "$DOT/opencode/opencode.json" 2>/dev/null)" "@opengsd/gsd-core@$GSD_VERSION"

  check_link "$OC_DIR/opencode.json" "$DOT/opencode/opencode.json"
  check_link "$OC_DIR/AGENTS.md" "$DOT/opencode/AGENTS.md"
  check_link "$HOME/.gsd/defaults.json" "$DOT/gsd/defaults.json"
  check_link "$HOME/.local/bin/gsd-models" "$DOT/bin/gsd-models"
  check_link "$OC_DIR/plugins/superpowers.js" "$sp/.opencode/plugins/superpowers.js"
  local s
  for s in "${GSD_SUPERPOWERS_SKILLS[@]}"; do check_link "$OC_DIR/skills/$s" "$sp/skills/$s"; done

  check "$HOME/.bashrc profile block" grep -qxF "$BLOCK_BEGIN" "$HOME/.bashrc"

  # Skills OpenCode will load: global skills dir + the Superpowers plugin's skills.
  # Names must be unique (except our symlinks, which point at the same files).
  local names dupes
  names="$( { find "$OC_DIR/skills" -mindepth 2 -maxdepth 2 -name SKILL.md -printf '%h\n' 2>/dev/null | xargs -r -n1 basename
             find "$sp/skills" -mindepth 2 -maxdepth 2 -name SKILL.md -printf '%h\n' 2>/dev/null | xargs -r -n1 basename; } | sort)"
  dupes="$(uniq -d <<<"$names" | grep -vxF -f <(printf '%s\n' "${GSD_SUPERPOWERS_SKILLS[@]}") || true)"
  local n_gsd n_sp
  n_gsd="$(grep -c '^gsd-' <<<"$names" || true)"
  n_sp="$(find "$sp/skills" -mindepth 2 -maxdepth 2 -name SKILL.md 2>/dev/null | wc -l)"
  check "skills: $n_gsd GSD in $OC_DIR/skills" [ "$n_gsd" -gt 0 ]
  check "skills: $n_sp Superpowers in $sp/skills" [ "$n_sp" -gt 0 ]
  check "skills: no duplicate names${dupes:+ (duplicates: $(tr '\n' ' ' <<<"$dupes"))}" [ -z "$dupes" ]

  if command -v jq >/dev/null; then
    local st; st="$("$DOT/bin/gsd-models" status 2>/dev/null)"
    check "gsd agent models in sync with model_overrides ($(gsd_mode) mode)" grep -q 'agent files: in sync' <<<"$st"
  fi

  if [ "$_DOC_FAIL" = 0 ]; then printf '\n  %sAll checks passed.%s\n' "$_G" "$_N"; else printf '\n  %sSome checks failed.%s\n' "$_R" "$_N"; fi
  return "$_DOC_FAIL"
}
