#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: ./auto.sh [--codex] [--claude-code] [--chsh] [--docker-group]

Set up Ubuntu 26.04.1 with command-line tools, Docker, and Bash/Zsh integration.

  --codex         Install the Codex CLI.
  --claude-code   Install Claude Code.
  --chsh          Change your login shell to Zsh.
  --docker-group  Add your account to the docker group (root-equivalent access).
  -h, --help      Show this help.
EOF
}

with_codex=0
with_claude=0
with_chsh=0
with_docker_group=0
for option in "$@"; do
    case "$option" in
        --codex) with_codex=1 ;;
        --claude-code) with_claude=1 ;;
        --chsh) with_chsh=1 ;;
        --docker-group) with_docker_group=1 ;;
        -h|--help) usage; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$option" >&2; usage >&2; exit 2 ;;
    esac
done

if (( EUID == 0 )) && [[ ${SUDO_USER:-root} != root ]]; then
    printf 'Run this script as your normal user. It invokes sudo for system changes.\n' >&2
    exit 1
fi

as_root=()
if (( EUID != 0 )); then
    as_root=(sudo)
fi

package_installed() {
    [[ $(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null) == installed ]]
}

checkout() {
    local url=$1 directory=$2 required_file=$3
    if [[ ! -e $directory && ! -L $directory ]]; then
        GIT_TERMINAL_PROMPT=0 git clone --depth 1 "$url" "$directory"
    fi
    if [[ ! -f $directory/$required_file ]]; then
        printf 'Required file missing: %s/%s\n' "$directory" "$required_file" >&2
        return 1
    fi
}

add_shell_hook() {
    local rc_file=$1 hook=$2
    if ! { [[ -f $rc_file ]] && grep -Fxq -- "$hook" "$rc_file"; }; then
        printf '\n%s\n' "$hook" >> "$rc_file"
    fi
}

install_cli() (
    local name=$1 url=$2 interpreter=$3 installer
    exec {install_lock}>&-
    if command -v "$name" >/dev/null && "$name" --version; then
        exit 0
    fi

    installer=$(mktemp) || exit 1
    trap 'rm -f -- "$installer"' EXIT
    curl -fsSL --retry 2 --connect-timeout 15 --max-time 120 -o "$installer" "$url" || exit 1
    "$interpreter" "$installer" </dev/null || exit 1
    "$name" --version
)

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
state_dir="$config_dir/linuxenv"
local_bin="$HOME/.local/bin"
zsh_rc="${ZDOTDIR:-$HOME}/.zshrc"
mkdir -p -- "$state_dir"
exec {install_lock}>"$state_dir/install.lock"
flock "$install_lock"

packages=(
    openssh-server openssh-client vim tmux git zsh bash-completion
    net-tools ca-certificates curl htop btop fd-find ripgrep ncdu fzf
)
if package_installed docker-ce || package_installed docker-ce-cli || package_installed containerd.io; then
    docker_packages=(docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin)
else
    docker_packages=(docker.io docker-buildx docker-compose-v2)
fi
for package in "${docker_packages[@]}"; do
    if ! package_installed "$package"; then
        packages+=("$package")
    fi
done

apt=("${as_root[@]}" env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l apt-get)
"${apt[@]}" update
"${apt[@]}" -o DPkg::Lock::Timeout=60 -o Dpkg::Options::=--force-confdef \
    -o Dpkg::Options::=--force-confold install -y --no-remove "${packages[@]}"

"${as_root[@]}" systemctl enable --now docker.service
"${as_root[@]}" docker --host unix:///var/run/docker.sock version --format 'Docker Engine {{.Server.Version}}'
docker compose version
docker buildx version
if (( with_docker_group )); then
    "${as_root[@]}" usermod -aG docker "$(id -un)"
    printf 'Sign out and back in for docker group membership to take effect.\n'
fi

mkdir -p -- "$local_bin" "$(dirname -- "$zsh_rc")"
case ":$PATH:" in
    *":$local_bin:"*) ;;
    *) export PATH="$local_bin:$PATH" ;;
esac
if ! command -v fd >/dev/null && [[ ! -e $local_bin/fd && ! -L $local_bin/fd ]]; then
    ln -s -- "$(command -v fdfind)" "$local_bin/fd"
fi

if [[ ! -e $zsh_rc && ! -L $zsh_rc ]]; then
    zsh_dir="$HOME/.oh-my-zsh"
    zsh_custom="${ZSH_CUSTOM:-$zsh_dir/custom}"
    checkout https://github.com/ohmyzsh/ohmyzsh.git "$zsh_dir" oh-my-zsh.sh
    mkdir -p -- "$zsh_custom/plugins"
    checkout https://github.com/zsh-users/zsh-autosuggestions.git \
        "$zsh_custom/plugins/zsh-autosuggestions" zsh-autosuggestions.plugin.zsh
    checkout https://github.com/zsh-users/zsh-syntax-highlighting.git \
        "$zsh_custom/plugins/zsh-syntax-highlighting" zsh-syntax-highlighting.plugin.zsh
    cat > "$zsh_rc" <<'EOF'
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="robbyrussell"
zstyle ':omz:update' mode reminder
plugins=(git zsh-autosuggestions zsh-syntax-highlighting)
source "$ZSH/oh-my-zsh.sh"
unsetopt share_history
EOF
fi

if [[ ! -e $HOME/.tmux.conf && ! -L $HOME/.tmux.conf && ! -e $config_dir/tmux/tmux.conf ]]; then
    checkout https://github.com/zanywhale/.tmux.git "$HOME/.tmux" .tmux.conf
    if [[ ! -e $HOME/.tmux.conf.local && ! -L $HOME/.tmux.conf.local ]]; then
        cp -- "$HOME/.tmux/.tmux.conf.local" "$HOME/.tmux.conf.local"
    fi
    ln -s -- .tmux/.tmux.conf "$HOME/.tmux.conf"
fi

install -m 0644 -C -- "$script_dir/shell-init.sh" "$state_dir/shell-init.sh"
# Expand the variables when the user's shell starts.
# shellcheck disable=SC2016
shell_hook='if [ -n "${BASH_VERSION:-}${ZSH_VERSION:-}" ] && [ -r "${XDG_CONFIG_HOME:-$HOME/.config}/linuxenv/shell-init.sh" ]; then . "${XDG_CONFIG_HOME:-$HOME/.config}/linuxenv/shell-init.sh"; fi'
add_shell_hook "$HOME/.bashrc" "$shell_hook"
for profile in "$HOME/.bash_profile" "$HOME/.bash_login" "$HOME/.profile"; do
    if [[ -r $profile || $profile == "$HOME/.profile" ]]; then
        add_shell_hook "$profile" "$shell_hook"
        break
    fi
done
add_shell_hook "$zsh_rc" "$shell_hook"

if (( with_chsh )); then
    "${as_root[@]}" chsh -s "$(command -v zsh)" "$(id -un)"
fi

optional_failed=0
if (( with_codex )) && ! CODEX_NON_INTERACTIVE=1 install_cli codex https://chatgpt.com/codex/install.sh sh; then
    printf 'Codex CLI installation failed.\n' >&2
    optional_failed=1
fi
if (( with_claude )) && ! install_cli claude https://claude.ai/install.sh bash; then
    printf 'Claude Code installation failed.\n' >&2
    optional_failed=1
fi

printf 'Base setup complete. Open a new terminal to load the shell settings.\n'
exit "$optional_failed"
