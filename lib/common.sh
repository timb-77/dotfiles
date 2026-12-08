# Shared helpers for install.sh / update.sh. Sourced, not executed.
# shellcheck shell=bash

DOT="${DOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck disable=SC2034  # used by the other lib/*.sh files
OC_DIR="${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}"
DRY_RUN="${DRY_RUN:-0}"
FORCE="${FORCE:-0}"

# Tools installed per user land here; make them visible to this run even before the
# shell profile block is active (fresh machine, non-interactive shell).
export PATH="$HOME/.opencode/bin:$HOME/.npm-global/bin:$HOME/.local/bin:$PATH"

if [ -t 1 ]; then _B=$'\033[1m' _G=$'\033[32m' _Y=$'\033[33m' _R=$'\033[31m' _N=$'\033[0m'
else _B='' _G='' _Y='' _R='' _N=''; fi

section() { printf '\n%s==> %s%s\n' "$_B" "$*" "$_N"; }
ok()      { printf '  %sok%s       %s\n' "$_G" "$_N" "$*"; }
changed() { printf '  %schanged%s  %s\n' "$_Y" "$_N" "$*"; }
info()    { printf '  info     %s\n' "$*"; }
warn()    { printf '  %swarn%s     %s\n' "$_Y" "$_N" "$*" >&2; }
die()     { printf '%serror:%s %s\n' "$_R" "$_N" "$*" >&2; exit 1; }

# run <cmd...>: execute, or only print it in --dry-run mode.
run() {
  if [ "$DRY_RUN" = 1 ]; then printf '  dry-run  %s\n' "$*"; return 0; fi
  "$@"
}

# run_sh <shell snippet>: like run, for pipelines.
run_sh() {
  if [ "$DRY_RUN" = 1 ]; then printf '  dry-run  %s\n' "$1"; return 0; fi
  bash -c "$1"
}

# as_root <cmd...>: run as root (sudo unless we already are root).
as_root() {
  if [ "$(id -u)" -eq 0 ]; then run "$@"; else run sudo "$@"; fi
}
as_root_sh() {
  if [ "$(id -u)" -eq 0 ]; then run_sh "$1"; else run_sh "sudo bash -c $(printf '%q' "$1")"; fi
}

load_versions() {
  # shellcheck source=../versions.env
  . "$DOT/versions.env"
  local v
  for v in NODE_MAJOR OPENCODE_VERSION GSD_VERSION SUPERPOWERS_REF CODEGRAPH_VERSION TGC_SKILLS_REF; do
    [ -n "${!v:-}" ] || die "versions.env: $v is not set"
  done
}

# First x.y.z[-suffix] in a command's output (e.g. "opencode v2.4.2" -> 2.4.2).
version_of() {
  "$@" 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?' | head -n1 || true
}

# shellcheck disable=SC1091  # /etc/os-release is read at runtime
detect_os() {
  [ -r /etc/os-release ] || die "cannot read /etc/os-release"
  local id ver name
  id="$(. /etc/os-release && echo "${ID:-}")"
  ver="$(. /etc/os-release && echo "${VERSION_ID:-}")"
  name="$(. /etc/os-release && echo "${PRETTY_NAME:-$id $ver}")"
  case "$id:$ver" in
    ubuntu:24.04|ubuntu:26.04|pop:22.04) info "platform: $name" ;;
    ubuntu:22.04) info "platform: $name (treated like Pop!_OS 22.04)" ;;
    *)
      [ "$FORCE" = 1 ] || die "unsupported platform: $name (supported: Ubuntu 24.04/26.04, Pop!_OS 22.04; use --force to try anyway)"
      warn "unsupported platform: $name (continuing because of --force)"
      ;;
  esac
  command -v apt-get >/dev/null || die "apt-get not found"
  if grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null; then info "running under WSL"; fi
}

# gsd_mode: go | free | mixed | unknown  (from bin/gsd-models; needs jq)
gsd_mode() {
  command -v jq >/dev/null || { echo unknown; return; }
  local out mode
  out="$("$DOT/bin/gsd-models" status 2>/dev/null || true)"
  mode="$(awk '/^mode:/{print $2; exit}' <<<"$out")"
  echo "${mode:-unknown}"
}

# ensure_block <file>: write the managed profile block (sources shell/agent-env.sh) into <file>,
# replacing an existing block and removing the old hand-added 2-line snippet.
BLOCK_BEGIN='# >>> dotfiles >>>'
BLOCK_END='# <<< dotfiles <<<'
profile_block() {
  local env_path="${DOT/#$HOME/\$HOME}/shell/agent-env.sh"
  printf '%s\n%s\n%s\n%s\n' "$BLOCK_BEGIN" \
    "# Managed by $DOT/install.sh - changes inside this block are overwritten." \
    "[ -f \"$env_path\" ] && . \"$env_path\"" \
    "$BLOCK_END"
}
ensure_block() {
  local file="$1" tmp
  [ -e "$file" ] || { run touch "$file"; [ "$DRY_RUN" = 1 ] && { changed "$file: would add profile block"; return; }; }
  tmp="$(mktemp)"
  # Drop an existing managed block and the legacy snippet, then append the current block.
  awk -v b="$BLOCK_BEGIN" -v e="$BLOCK_END" '
    $0 == b { skip = 1; next }
    skip && $0 == e { skip = 0; next }
    skip { next }
    $0 == "# AI dev setup env (tracked in ~/dotfiles)" { next }
    $0 ~ /^\[ -f "\$HOME\/dotfiles\/shell\/agent-env\.sh" \] && \. "\$HOME\/dotfiles\/shell\/agent-env\.sh"$/ { next }
    { print }
  ' "$file" > "$tmp"
  # Trim trailing blank lines left behind, then add one blank line + the block.
  sed -i -e :a -e '/^\n*$/{$d;N;ba' -e '}' "$tmp"
  { printf '\n'; profile_block; } >> "$tmp"
  if cmp -s "$tmp" "$file"; then ok "$file: profile block"; rm -f "$tmp"; return; fi
  if [ "$DRY_RUN" = 1 ]; then
    changed "$file: would update profile block"; diff -u "$file" "$tmp" | sed 's/^/           /' | tail -n +3 || true
    rm -f "$tmp"; return
  fi
  cp "$file" "$file.pre-dotfiles.$(date +%Y%m%d%H%M%S)"
  cat "$tmp" > "$file"; rm -f "$tmp"
  changed "$file: profile block (backup: $file.pre-dotfiles.*)"
}
