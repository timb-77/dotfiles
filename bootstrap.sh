#!/usr/bin/env bash
# Fresh-machine entry point:
#   curl -fsSL https://raw.githubusercontent.com/timb-77/dotfiles/main/bootstrap.sh | bash
#   curl -fsSL .../bootstrap.sh | bash -s -- --dry-run      (arguments go to install.sh)
#
# Installs git + curl if needed, clones the repo over HTTPS to ~/dotfiles (or fast-forwards an
# existing clone), then runs ./install.sh. Override with DOTFILES_REPO / DOTFILES_DIR.
set -euo pipefail

# Everything runs inside main() so a partially downloaded script never executes.
main() {
  local repo="${DOTFILES_REPO:-https://github.com/timb-77/dotfiles.git}"
  local dir="${DOTFILES_DIR:-$HOME/dotfiles}"

  [ "$(id -u)" -ne 0 ] || { echo "bootstrap: run as your normal user, not root" >&2; exit 1; }

  local need=()
  command -v git >/dev/null || need+=(git)
  command -v curl >/dev/null || need+=(curl)
  if [ "${#need[@]}" -gt 0 ]; then
    echo "==> Installing ${need[*]} (sudo)"
    sudo apt-get update -qq
    sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq ca-certificates "${need[@]}"
  fi

  if [ -d "$dir/.git" ]; then
    echo "==> Updating $dir"
    git -C "$dir" pull --ff-only
  else
    [ -e "$dir" ] && { echo "bootstrap: $dir exists but is not a git clone" >&2; exit 1; }
    echo "==> Cloning $repo -> $dir"
    git clone "$repo" "$dir"
  fi

  exec "$dir/install.sh" "$@"
}

main "$@"
