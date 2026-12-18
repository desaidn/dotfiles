export XDG_CONFIG_HOME="$HOME/.config"
if (( ! ${path[(Ie)$HOME/.local/bin]} )); then
    path=("$HOME/.local/bin" "${path[@]}")
fi
export EDITOR=nvim
export VISUAL=nvim
export GIT_EDITOR=nvim
# Plannotator opens its pages beside the agent with show-page, listens only on
# this machine, and sends nothing to its share service or daily ping.
# See plannotator/README.md.
export PLANNOTATOR_BROWSER="$HOME/.local/bin/show-page"
export PLANNOTATOR_REMOTE=0
export PLANNOTATOR_SHARE=disabled
export NO_ANON_PING=1

setopt PROMPT_SUBST

git_prompt() {
    local branch
    branch="$(git symbolic-ref HEAD 2>/dev/null | cut -d'/' -f3-)"
    local truncated="${branch:0:30}"
    if (( ${#branch} > ${#truncated} )); then
        branch="${truncated}..."
    fi
    # Prompt expansion runs after command substitution, so keep branch text literal.
    [ -n "${branch}" ] && print -r -- "[branch: ${branch//\%/%%}]"
}

PROMPT='%F{white}[%D %*] [%~]%f $(git_prompt)
%F{cyan}%n@%m λ%f '

alias nvim-reset='rm -rf ~/.local/share/nvim ~/.local/state/nvim ~/.cache/nvim'

if [ -f "$HOME/.local/share/dotfiles/local.zsh" ]; then
    source "$HOME/.local/share/dotfiles/local.zsh"
fi

# install.sh adds Homebrew's agent-browser only where terminal-browser's
# bundled helper cannot run (glibc older than 2.35). See
# terminal-browser/README.md. After local.zsh, which puts Homebrew on PATH.
if [[ -z "${TERMINAL_BROWSER_AGENT:-}" ]] && command -v agent-browser >/dev/null; then
    export TERMINAL_BROWSER_AGENT="$(command -v agent-browser)"
fi

if [[ -o interactive && ! -v ZSH_EXECUTION_STRING ]] && command -v fish >/dev/null; then
    # Rex resumes a program by running it at zsh's first prompt, which exec
    # fish never reaches. Rex's startup file leaves the program's arguments in
    # rex_argv, a name Rex does not document, so fish runs them instead with
    # fish/functions/__dotfiles_resume_program.fish. See rex/README.md.
    # Rex unsets rex_argv when it resumes nothing, and "${rex_argv[@]}" then
    # gives one empty word, so check its length first.
    if (( ${#rex_argv} )); then
        # Inside fish's single quotes only \\ and \' are escapes:
        # https://fishshell.com/docs/current/language.html#quotes
        () {
            local backslash='\' quote="'" word
            local -a words
            for word in "${rex_argv[@]}"; do
                word=${word//$backslash/$backslash$backslash}
                words+=("$quote${word//$quote/$backslash$quote}$quote")
            done
            exec fish --init-command="__dotfiles_resume_program ${(j: :)words}"
        }
    fi
    exec fish
fi
