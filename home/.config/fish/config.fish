set PATH $HOME/.local/bin $HOME/.zvm/bin $HOME/.zvm/self $HOME/.cargo/bin $HOME/.rbenv/bin $HOME/code/go/bin ~/.claude/local/bin $PATH

if status is-interactive
    set -gx BROWSER ~/.local/bin/firefox/firefox-bin
end

set -gx EDITOR hx
