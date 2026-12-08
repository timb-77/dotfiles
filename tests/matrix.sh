#!/usr/bin/env bash
# Provisioning test in clean containers (needs Docker and network access).
#
#   tests/matrix.sh [image...]            default: ubuntu:22.04 (Pop!_OS 22.04 stand-in), ubuntu:24.04, ubuntu:26.04
#   BOOTSTRAP=1 tests/matrix.sh [image]   test bootstrap.sh (clones the committed HEAD) instead of install.sh
#
# Per image, as a non-root user with passwordless sudo:
#   1. ./install.sh all   on a fresh system (must succeed, doctor included)
#   2. ./install.sh all   again (must report no changes: idempotent)
# The working tree (including uncommitted changes) is copied in; gsd/defaults.json and
# opencode/opencode.json are reset to HEAD so the run is in gsd-models go mode.
# Not covered: the OpenCode background service, model access, Pop!_OS-specific repos.
set -euo pipefail

DOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
IMAGES=("$@")
[ "${#IMAGES[@]}" -gt 0 ] || IMAGES=(ubuntu:22.04 ubuntu:24.04 ubuntu:26.04)
LOGDIR="${LOGDIR:-$(mktemp -d)}"; mkdir -p "$LOGDIR"
BOOTSTRAP="${BOOTSTRAP:-0}"

# shellcheck disable=SC2016  # expanded inside the container
INNER_INSTALL='
set -euo pipefail
cp -a /src ~/dotfiles && cd ~/dotfiles
./install.sh prereqs                       # installs git, needed for the reset below
git checkout -q -- gsd/defaults.json opencode/opencode.json
echo "### run 1"; ./install.sh all
echo "### run 2"; ./install.sh all | tee /tmp/run2.log
if grep -E "^  (changed|dry-run) " /tmp/run2.log; then echo "### FAIL: second run was not idempotent"; exit 1; fi
echo "### profile"; bash -ic "command -v opencode codegraph gsd-models; echo OPENCODE_DISABLE_AUTOUPDATE=\$OPENCODE_DISABLE_AUTOUPDATE"
echo "### PASS"
'
# shellcheck disable=SC2016
INNER_BOOTSTRAP='
set -euo pipefail
cp -a /src /tmp/origin                     # owned by this user, so git accepts it as clone source
cat /src/bootstrap.sh | DOTFILES_REPO=file:///tmp/origin bash
echo "### PASS"
'

run_image() {
  local image="$1" log="$LOGDIR/${1//[:\/]/_}.log" inner="$INNER_INSTALL"
  [ "$BOOTSTRAP" = 1 ] && inner="$INNER_BOOTSTRAP"
  docker run --rm -v "$DOT:/src:ro" -e INNER="$inner" "$image" bash -c '
    set -e
    apt-get update -qq >/dev/null
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq sudo ca-certificates curl >/dev/null
    useradd -m -s /bin/bash dev
    echo "dev ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/dev
    su - dev -c "$INNER"
  ' >"$log" 2>&1
}

echo "Logs: $LOGDIR"
pids=()
for image in "${IMAGES[@]}"; do run_image "$image" & pids+=("$!"); done
rc=0
for i in "${!IMAGES[@]}"; do
  if wait "${pids[$i]}"; then echo "PASS  ${IMAGES[$i]}"; else echo "FAIL  ${IMAGES[$i]}  (see $LOGDIR/${IMAGES[$i]//[:\/]/_}.log)"; rc=1; fi
done
exit "$rc"
