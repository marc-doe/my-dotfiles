source /usr/share/cachyos-fish-config/cachyos-config.fish

# overwrite greeting
# potentially disabling fastfetch
function fish_greeting
fastfetch
end
source "$HOME/.cargo/env.fish"
# Skwd app theme
source (status dirname)/skwd-colors.fish
# End Skwd app theme
starship init fish | source
export PATH="/home/tehan/.local/bin:$PATH"

