# Disable virtualenv prompt pollution
set -gx VIRTUAL_ENV_DISABLE_PROMPT 1

# Ensure SHELL reflects actual fish path (without hardcoding)
if type -q fish
    set -gx SHELL (command -s fish)
end

# Default editor
if not set -q EDITOR; and type -q nvim
    set -gx EDITOR nvim
    set -gx VISUAL nvim
end

# Use bat/batcat for manpages when available
if type -q bat
    set -gx MANPAGER "sh -c 'col -bx | bat -l man -p'"
else if type -q batcat
    set -gx MANPAGER "sh -c 'col -bx | batcat -l man -p'"
else
    set -gx MANPAGER less
end

# User-local binaries (uv, pip, eza, nvim, local tools)
set -gx BUN_INSTALL "$HOME/.bun"

for dir in "$HOME/.local/bin" "$BUN_INSTALL/bin"
    if test -d "$dir"
        if functions -q fish_add_path
            fish_add_path -g "$dir"
        else if not contains "$dir" $PATH
            set -gx PATH "$dir" $PATH
        end
    end
end
