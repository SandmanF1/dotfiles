function dotfiles --description 'Git bare repo de dotfiles en ~/.dotfiles'
    if test (count $argv) -eq 0
        set argv status
    end
    command git --git-dir="$HOME/.dotfiles" --work-tree="$HOME" $argv
end
