#!/usr/bin/env bash
# Look up the latest versions, update versions.env, install them, and run the doctor.
#
#   ./update.sh --check    only show pinned vs. latest (changes nothing)
#   ./update.sh [--yes]    apply all available updates (asks first unless --yes)
#
# Never commits: review `git diff` afterwards and commit versions.env (+ any installer edits).
# NODE_MAJOR is not updated here; change it by hand.
set -euo pipefail

DOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
export DOT
# shellcheck source=lib/common.sh
. "$DOT/lib/common.sh"

CHECK=0 YES=0
for arg in "$@"; do
  case "$arg" in
    --check) CHECK=1 ;;
    --yes|-y) YES=1 ;;
    -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown argument: $arg" >&2; exit 1 ;;
  esac
done
for c in curl jq git npm; do command -v "$c" >/dev/null || die "$c is required (run ./install.sh prereqs)"; done
load_versions

latest_opencode()    { curl -fsSL https://opencode.ai/update/api/latest/cli/npm | jq -r '.version'; }
latest_npm()         { npm view "$1" version 2>/dev/null; }
latest_superpowers() {
  git ls-remote --tags --refs --sort=-v:refname https://github.com/obra/superpowers.git 'v*' \
    | head -n1 | sed 's#.*refs/tags/##'
}
# tgc-skills: follow main, but only move the pin when polish/SKILL.md itself changed.
latest_tgc() {
  local head; head="$(git ls-remote https://github.com/EternallLight/tgc-skills.git refs/heads/main | cut -f1)"
  [ -n "$head" ] || return 1
  if [ "$head" = "$TGC_SKILLS_REF" ]; then echo "$head"; return; fi
  local touched
  touched="$(curl -fsSL "https://api.github.com/repos/EternallLight/tgc-skills/compare/$TGC_SKILLS_REF...$head" \
    | jq -r '[.files[]?.filename] | index("skills/polish/SKILL.md") != null')"
  if [ "$touched" = true ]; then echo "$head"; else echo "$TGC_SKILLS_REF"; fi
}

section "Looking up latest versions"
declare -A NEW
NEW[OPENCODE_VERSION]="$(latest_opencode)"
NEW[GSD_VERSION]="$(latest_npm @opengsd/gsd-core)"
NEW[CODEGRAPH_VERSION]="$(latest_npm @colbymchenry/codegraph)"
NEW[SUPERPOWERS_REF]="$(latest_superpowers)"
NEW[TGC_SKILLS_REF]="$(latest_tgc)"

KEYS=(OPENCODE_VERSION GSD_VERSION SUPERPOWERS_REF CODEGRAPH_VERSION TGC_SKILLS_REF)
updates=()
for k in "${KEYS[@]}"; do
  cur="${!k}" new="${NEW[$k]}"
  [ -n "$new" ] && [ "$new" != null ] || die "could not determine the latest $k"
  if [ "$cur" = "$new" ]; then
    printf '  %-18s %s\n' "$k" "${cur:0:12}"
  else
    printf '  %-18s %s -> %s%s%s\n' "$k" "${cur:0:12}" "$_Y" "${new:0:12}" "$_N"
    updates+=("$k")
  fi
done

if [ "${#updates[@]}" -eq 0 ]; then echo; echo "Everything is up to date."; exit 0; fi

section "Release notes"
for k in "${updates[@]}"; do
  case "$k" in
    OPENCODE_VERSION)  echo "  OpenCode:    https://github.com/anomalyco/opencode/releases" ;;
    GSD_VERSION)       echo "  GSD:         https://github.com/open-gsd/gsd-core/blob/main/CHANGELOG.md" ;;
    SUPERPOWERS_REF)   echo "  Superpowers: https://github.com/obra/superpowers/blob/main/RELEASE-NOTES.md" ;;
    CODEGRAPH_VERSION) echo "  CodeGraph:   https://www.npmjs.com/package/@colbymchenry/codegraph" ;;
    TGC_SKILLS_REF)    echo "  polish:      https://github.com/EternallLight/tgc-skills/compare/${TGC_SKILLS_REF:0:7}...${NEW[$k]:0:7}" ;;
  esac
done
[ "$CHECK" = 1 ] && exit 0

# Guards: installs must happen in go mode, and versions.env must not carry other edits.
mode="$(gsd_mode)"
[ "$mode" = go ] || die "gsd-models mode is '$mode' - run 'gsd-models go' first"
git -C "$DOT" diff --quiet -- versions.env || die "versions.env has uncommitted changes - commit or revert them first"

if [ "$YES" != 1 ]; then
  [ -t 0 ] || die "not a terminal - pass --yes to apply updates"
  read -r -p "Apply ${#updates[@]} update(s)? [y/N] " answer
  [[ "$answer" =~ ^[Yy]$ ]] || { echo "Aborted."; exit 1; }
fi

for k in "${updates[@]}"; do
  sed -i -E "s|^$k=.*|$k=${NEW[$k]}|" "$DOT/versions.env"
done
changed "versions.env: ${updates[*]}"

rc=0
"$DOT/install.sh" tools config doctor || rc=$?

section "Next steps"
echo "  git -C $DOT diff        # versions.env, plus any edits the GSD installer made to opencode.json"
echo "  git -C $DOT commit -am 'Update tools: ${updates[*]}'"
exit "$rc"
