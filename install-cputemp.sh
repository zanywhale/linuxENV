#!/usr/bin/env bash
set -euo pipefail

usage() {
    printf 'Usage: ./install-cputemp.sh [--nuvoton]\nInstall lm-sensors and register cputemp on Ubuntu.\n  --nuvoton  Load nct6775 now and at boot for supported Nuvoton sensors.\n'
}

with_nuvoton=0
for option in "$@"; do
    case "$option" in
        --nuvoton) with_nuvoton=1 ;;
        -h|--help) usage; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$option" >&2; usage >&2; exit 2 ;;
    esac
done

as_root=()
if (( EUID != 0 )); then
    as_root=(sudo)
fi

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
packages=(lm-sensors)
if (( with_nuvoton )); then
    packages+=(kmod)
fi

missing_packages=()
for package in "${packages[@]}"; do
    if [[ $(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null) != installed ]]; then
        missing_packages+=("$package")
    fi
done
if (( ${#missing_packages[@]} )); then
    apt=("${as_root[@]}" env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l apt-get)
    "${apt[@]}" update
    "${apt[@]}" -o DPkg::Lock::Timeout=60 install -y --no-remove "${missing_packages[@]}"
fi

if (( with_nuvoton )); then
    "${as_root[@]}" modprobe nct6775
    if ! grep -qsx 'nct6775' /etc/modules-load.d/nct6775.conf /etc/modules-load.d/linuxenv-cputemp.conf; then
        printf 'nct6775\n' | "${as_root[@]}" tee /etc/modules-load.d/linuxenv-cputemp.conf >/dev/null
    fi
fi

"${as_root[@]}" install -D -T -m 0755 -C -- "$script_dir/cputemp" /usr/local/bin/cputemp
printf 'Installed /usr/local/bin/cputemp. Run cputemp to read the sensors.\n'
