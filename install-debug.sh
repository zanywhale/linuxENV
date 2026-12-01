#!/usr/bin/env bash
set -euo pipefail

if [[ ${1:-} == -h || ${1:-} == --help ]]; then
    printf 'Usage: ./install-debug.sh\nInstall general compiler and debugger tools on Ubuntu.\n'
    exit 0
fi
if (( $# )); then
    printf 'Usage: ./install-debug.sh\n' >&2
    exit 2
fi

as_root=()
if (( EUID != 0 )); then
    as_root=(sudo)
fi
apt=("${as_root[@]}" env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l apt-get)
"${apt[@]}" update
"${apt[@]}" -o DPkg::Lock::Timeout=60 -o Dpkg::Options::=--force-confdef \
    -o Dpkg::Options::=--force-confold install -y --no-remove \
    build-essential binutils gdb patchelf python3-venv
