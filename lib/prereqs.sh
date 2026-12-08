# Prerequisites: apt packages, Node.js from NodeSource, user-writable npm prefix.
# shellcheck shell=bash

APT_PACKAGES=(ca-certificates curl git jq tar gnupg)

install_prereqs() {
  section "Prerequisites"
  detect_os

  local p missing=()
  for p in "${APT_PACKAGES[@]}"; do
    dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'install ok installed' || missing+=("$p")
  done
  if [ "${#missing[@]}" -eq 0 ]; then
    ok "apt packages: ${APT_PACKAGES[*]}"
  else
    as_root apt-get update -qq
    as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${missing[@]}"
    changed "apt packages installed: ${missing[*]}"
  fi

  install_node
  ensure_npm_prefix
}

node_major() { node -v 2>/dev/null | sed -E 's/^v([0-9]+).*/\1/' || true; }

install_node() {
  local have; have="$(node_major)"
  if [ -n "$have" ] && [ "$have" -ge "$NODE_MAJOR" ]; then
    ok "node $(node -v) (>= $NODE_MAJOR)"
    return
  fi
  info "node ${have:-missing}: installing Node.js $NODE_MAJOR.x from NodeSource"
  # Same layout as NodeSource's setup_XX.x script: keyring, deb822 source, apt pin.
  as_root_sh "curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | gpg --dearmor --yes -o /usr/share/keyrings/nodesource.gpg"
  as_root_sh "printf '%s\n' 'Types: deb' 'URIs: https://deb.nodesource.com/node_${NODE_MAJOR}.x' 'Suites: nodistro' 'Components: main' \"Architectures: \$(dpkg --print-architecture)\" 'Signed-By: /usr/share/keyrings/nodesource.gpg' > /etc/apt/sources.list.d/nodesource.sources"
  as_root_sh "printf '%s\n' 'Package: nodejs' 'Pin: origin deb.nodesource.com' 'Pin-Priority: 600' > /etc/apt/preferences.d/nodejs"
  as_root apt-get update -qq
  as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nodejs
  [ "$DRY_RUN" = 1 ] || changed "node $(node -v)"
}

# Global npm installs must not need sudo: use ~/.npm-global unless the prefix is already writable.
ensure_npm_prefix() {
  if ! command -v npm >/dev/null; then
    [ "$DRY_RUN" = 1 ] && { info "npm prefix: checked after Node is installed"; return; }
    die "npm not found after installing Node.js"
  fi
  local prefix; prefix="$(npm config get prefix 2>/dev/null)"
  if [ -w "$prefix" ] && { [ ! -e "$prefix/lib" ] || [ -w "$prefix/lib" ]; }; then
    ok "npm prefix $prefix (user-writable)"
  else
    run mkdir -p "$HOME/.npm-global"
    run npm config set prefix "$HOME/.npm-global"
    changed "npm prefix: $prefix -> $HOME/.npm-global"
  fi
}
