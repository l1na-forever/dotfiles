# Load homeshick (dotfile manager)
set -l homeshick_dir $HOME/.homesick/repos/homeshick
if test -d $homeshick_dir
    source $homeshick_dir/homeshick.fish
    source $homeshick_dir/completions/homeshick.fish
end
