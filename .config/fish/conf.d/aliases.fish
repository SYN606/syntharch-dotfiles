# =========================
# Navigation
# =========================
alias ..="cd .."
alias ...="cd ../.."
alias ....="cd ../../.."

# =========================
# File Listing (eza fallback)
# =========================
if command -v eza >/dev/null 2>&1
    alias ls="eza -al --group-directories-first --icons"
    alias ld="eza -D --group-directories-first --icons"
    alias ll="eza -l --group-directories-first --icons"
    alias l.="eza -ald --group-directories-first --icons .*"
end

# =========================
# File Viewing (bat/batcat)
# =========================
if command -v batcat >/dev/null 2>&1
    alias cat="batcat --style=header,snip,changes"
    alias bat="batcat"
else if command -v bat >/dev/null 2>&1
    alias cat="bat --style=header,snip,changes"
end

# =========================
# Utilities
# =========================
if command -v ugrep >/dev/null 2>&1
    alias grep="ugrep --color=always"
end

if command -v hwinfo >/dev/null 2>&1
    alias hw="hwinfo --short"
end

# =========================
# Package Management (APT)
# =========================
alias update="sudo apt update; and sudo apt upgrade -y"
alias getpkg="sudo apt install"
alias rmpkg="sudo apt remove --purge"
alias autoremove="sudo apt autoremove -y"
alias search="apt search"

# =========================
# Monitoring
# =========================
alias psmem="ps auxf | sort -nr -k 4"
alias psmem10="ps auxf | sort -nr -k 4 | head -10"

if command -v btop >/dev/null 2>&1
    alias btop="btop --force-utf"
end

# =========================
# Large Installed Packages (Fish-safe function)
# =========================
function big --description "List largest installed APT packages"
    dpkg-query -Wf='${Installed-Size}\t${Package}\n' 2>/dev/null \
    | sort -n \
    | awk '{ printf "%.1fM\t%s\n", $1/1024, $2 }' \
    | nl
end

# =========================
# JavaScript / TypeScript (Bun)
# =========================
if command -v bun >/dev/null 2>&1
    alias b="bun"
    alias bx="bunx"
    alias bdev="bun run dev"
    alias btest="bun test"
end

# =========================
# Misc
# =========================
alias wget="wget -c"
alias cls="clear"

function cls-hist --description "Clear fish command history"
    history clear
end