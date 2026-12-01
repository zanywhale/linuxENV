# shellcheck shell=bash
case ":${PATH:-}:" in
    *":$HOME/.local/bin:"*) ;;
    *) export PATH="$HOME/.local/bin${PATH:+:$PATH}" ;;
esac

if [[ $- != *i* ]] || ! command -v fzf >/dev/null; then
    return 0
fi

if [[ -n ${BASH_VERSION:-} ]]; then
    if ! declare -F __fzf_select__ __fzf_generic_path_completion >/dev/null; then
        _linuxenv_fzf_init=$(command fzf --bash) && eval "$_linuxenv_fzf_init"
        unset _linuxenv_fzf_init
    fi
elif [[ -n ${ZSH_VERSION:-} ]]; then
    if ! whence -w fzf-file-widget >/dev/null || ! whence -w fzf-completion >/dev/null; then
        _linuxenv_fzf_init=$(command fzf --zsh) && eval "$_linuxenv_fzf_init"
        unset _linuxenv_fzf_init
    fi
fi
