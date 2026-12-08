#!/usr/bin/env bash
# Provision the AI dev setup (OpenCode 2 + GSD + Superpowers + CodeGraph + polish skill).
# Idempotent: every step checks first and only changes what differs from versions.env / the repo.
#
#   ./install.sh [STEP...] [--dry-run] [--force]
#
# Steps (default: all):
#   prereqs   apt packages (git curl jq ...), Node.js from NodeSource, user npm prefix   (sudo)
#   tools     OpenCode, Superpowers, CodeGraph, polish skill, GSD at the pinned versions
#   config    symlink config into place, shell profile block, gsd MCP pin, service restart
#   doctor    read-only checks; exit code 1 if anything is off
#   all       prereqs, config, tools, config, doctor
#
# Options:
#   --dry-run   show what would change, change nothing
#   --force     run on an unsupported platform
set -euo pipefail

DOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
export DOT
# shellcheck source=lib/common.sh
. "$DOT/lib/common.sh"
# shellcheck source=lib/prereqs.sh
. "$DOT/lib/prereqs.sh"
# shellcheck source=lib/config.sh
. "$DOT/lib/config.sh"
# shellcheck source=lib/tools.sh
. "$DOT/lib/tools.sh"
# shellcheck source=lib/doctor.sh
. "$DOT/lib/doctor.sh"

usage() { sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

steps=()
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --force) FORCE=1 ;;
    -h|--help) usage ;;
    all|prereqs|tools|config|doctor) steps+=("$arg") ;;
    *) echo "unknown argument: $arg" >&2; usage 1 ;;
  esac
done
[ "${#steps[@]}" -gt 0 ] || steps=(all)
[ "$(id -u)" -ne 0 ] || die "run as your normal user, not root (sudo is used where needed)"

load_versions
[ "$DRY_RUN" = 1 ] && info "dry run: nothing will be changed"

rc=0
for step in "${steps[@]}"; do
  case "$step" in
    prereqs) install_prereqs ;;
    # GSD's installer needs ~/.gsd/defaults.json linked first.
    tools)   config_links; install_tools ;;
    config)  config_all ;;
    doctor)  run_doctor || rc=1 ;;
    all)
      install_prereqs
      config_links
      install_tools
      config_profile
      config_mcp_pin
      config_service
      if [ "$DRY_RUN" = 1 ]; then info "doctor skipped in dry run"; else run_doctor || rc=1; fi
      ;;
  esac
done

repo_status
if [ "$rc" = 0 ] && [ "$DRY_RUN" != 1 ] && [[ " ${steps[*]} " == *" all "* ]]; then
  printf '\nDone. Open a new shell (or: source ~/.bashrc) so PATH and the OpenCode env take effect.\n'
fi
exit "$rc"
