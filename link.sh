#!/usr/bin/env bash
# Kept for compatibility: linking is now the "config" step of install.sh.
exec "$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)/install.sh" config "$@"
