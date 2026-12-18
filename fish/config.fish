if status is-interactive
    alias nvim-reset 'rm -rf ~/.local/share/nvim ~/.local/state/nvim ~/.cache/nvim'
    if set -q GHOSTTY_RESOURCES_DIR; and not functions -q __ghostty_setup; and not functions -q __ghostty_mark_prompt_start
        set -l ghostty_integration "$GHOSTTY_RESOURCES_DIR/shell-integration/fish/vendor_conf.d/ghostty-shell-integration.fish"
        test -r "$ghostty_integration"; and source "$ghostty_integration"
    end
end

set -gx XDG_CONFIG_HOME $HOME/.config
fish_add_path --path $HOME/.local/bin
set -gx EDITOR nvim
set -gx VISUAL nvim
set -gx GIT_EDITOR nvim
# Plannotator opens its pages beside the agent with show-page, listens only on
# this machine, and sends nothing to its share service or daily ping.
# See plannotator/README.md.
set -gx PLANNOTATOR_BROWSER $HOME/.local/bin/show-page
set -gx PLANNOTATOR_REMOTE 0
set -gx PLANNOTATOR_SHARE disabled
set -gx NO_ANON_PING 1

if test -f $HOME/.local/share/dotfiles/local.fish
    source $HOME/.local/share/dotfiles/local.fish
end

# install.sh adds Homebrew's agent-browser only where terminal-browser's
# bundled helper cannot run (glibc older than 2.35). See
# terminal-browser/README.md. After local.fish, which puts Homebrew on PATH.
if not set -q TERMINAL_BROWSER_AGENT; and command -q agent-browser
    set -gx TERMINAL_BROWSER_AGENT (command -s agent-browser)
end
