#!/bin/bash
set -euo pipefail
IFS=$'\n\t'

# ========== SCRIPT METADATA ==========
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="$HOME/.local/state/syn606-setup.log"
mkdir -p "$(dirname "$LOG_FILE")"
exec > >(tee -a "$LOG_FILE") 2>&1

# ========== COLORS ==========
GREEN="\e[38;2;119;221;119m"
YELLOW="\e[38;2;253;253;150m"
BLUE="\e[38;2;174;198;207m"
RED="\e[38;2;255;105;97m"
CYAN="\e[38;2;176;224;230m"
RESET="\e[0m"

# ========== ERROR HANDLER ==========
trap 'echo -e "\n${RED}[ERROR] Script failed at line $LINENO${RESET}" >&2' ERR

# ========== APT ==========
export DEBIAN_FRONTEND=noninteractive
APT_FLAGS="-yqq"

# ========== BANNER ==========

echo -e "${BLUE}"
cat <<'EOF'
  █████████                         █████    █████                                   █████
 ███░░░░░███                       ░░███    ░░███                                   ░░███
░███    ░░░  █████ ████ ████████   ███████   ░███████    ██████   ████████   ██████  ░███████
░░█████████ ░░███ ░███ ░░███░░███ ░░░███░    ░███░░███  ░░░░░███ ░░███░░███ ███░░███ ░███░░███
 ░░░░░░░░███ ░███ ░███  ░███ ░███   ░███     ░███ ░███   ███████  ░███ ░░░ ░███ ░░░  ░███ ░███
 ███    ░███ ░███ ░███  ░███ ░███   ░███ ███ ░███ ░███  ███░░███  ░███     ░███  ███ ░███ ░███
░░█████████  ░░███████  ████ █████  ░░█████  ████ █████░░████████ █████    ░░██████  ████ █████
 ░░░░░░░░░    ░░░░░███ ░░░░ ░░░░░    ░░░░░  ░░░░ ░░░░░  ░░░░░░░░ ░░░░░      ░░░░░░  ░░░░ ░░░░░
              ███ ░███
             ░░██████
              ░░░░░░
EOF

echo -e "${BLUE}======================================================================"
echo -e "${YELLOW}Ubuntu/Debian Dotfile Setup${RESET} | ${GREEN}by SYN606"
echo -e "${YELLOW}GitHub Repository${RESET}        | ${CYAN}https://github.com/syn606${RESET}"
echo -e "${BLUE}======================================================================${RESET}"

# ========== VARIABLES ==========
APT_PACKAGES=(
    fish
    eza
    bat
    fastfetch
    ugrep
    btop
    hwinfo
    tar
    wget
    p7zip-full
    unzip
    neovim
    git
    curl
    rsync
    fonts-firacode
    build-essential
    python3
    python3-venv
    python3-pip
    fzf
    psmisc
    procps
)

NVIM_CONFIG_REPO="https://github.com/NvChad/starter"
NVIM_CONFIG_DIR="$HOME/.config/nvim"
FISH_CONFIG="$HOME/.config/fish/config.fish"

# ========== HELPERS ==========
log_step() {
    echo -e "${BLUE}[•]${RESET} $1"
}

log_success() {
    echo -e "${GREEN}[✓]${RESET} $1"
}

log_warn() {
    echo -e "${YELLOW}[!]${RESET} $1"
}

# ========== FUNCTIONS ==========

check_root_notice() {
    [[ "$EUID" -ne 0 ]] && \
    log_warn "Sudo will be requested when required."
}

check_internet() {
    log_step "Checking internet connectivity..."
    ping -q -c 1 google.com &>/dev/null || {
        echo -e "${RED}[ERROR] No internet connection detected.${RESET}"
        exit 1
    }
    log_success "Internet connection OK"
}

enable_universe_repo() {
    log_step "Ensuring universe repository is enabled..."
    sudo add-apt-repository -y universe >/dev/null 2>&1 || true
    log_success "Universe repository ready"
}

system_update() {
    log_step "Updating system packages..."
    sudo apt-get update -qq >/dev/null
    sudo apt-get upgrade $APT_FLAGS >/dev/null
    log_success "System updated"
}

install_packages() {
    log_step "Installing required packages..."
    for pkg in "${APT_PACKAGES[@]}"; do
        if dpkg -s "$pkg" &>/dev/null; then
            continue
        fi
        if apt-cache show "$pkg" &>/dev/null; then
            sudo apt-get install $APT_FLAGS "$pkg" >/dev/null || log_warn "Failed to install $pkg via apt"
        else
            log_warn "$pkg is not available in current apt repositories — skipping"
        fi
    done

    # Ensure 'bat' symlink exists for tools expecting bat instead of batcat
    if command -v batcat &>/dev/null && ! command -v bat &>/dev/null; then
        mkdir -p "$HOME/.local/bin"
        ln -sf "$(command -v batcat)" "$HOME/.local/bin/bat"
    fi

    log_success "Package installation step complete"
}

install_starship() {
    if command -v starship &>/dev/null; then
        log_warn "starship already installed"
        return
    fi
    log_step "Installing starship..."
    curl -sS https://starship.rs/install.sh -o /tmp/starship-install.sh
    sh /tmp/starship-install.sh -y >/dev/null 2>&1
    rm -f /tmp/starship-install.sh
    log_success "starship installed"
}

install_uv() {
    if command -v uv &>/dev/null; then
        log_warn "uv already installed"
        return
    fi
    log_step "Installing uv..."
    curl -LsSf https://astral.sh/uv/install.sh -o /tmp/uv-install.sh
    bash /tmp/uv-install.sh >/dev/null 2>&1 || {
        log_warn "Failed to install uv"
        rm -f /tmp/uv-install.sh
        return
    }
    rm -f /tmp/uv-install.sh
    if ! echo "$PATH" | grep -q "$HOME/.local/bin"; then
        echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.profile"
        log_warn "~/.local/bin added to PATH (restart shell required)"
    fi
    log_success "uv installed"
}

install_bun() {
    if command -v bun &>/dev/null; then
        log_warn "bun already installed"
        return
    fi
    log_step "Installing bun..."
    curl -fsSL https://bun.sh/install -o /tmp/bun-install.sh
    bash /tmp/bun-install.sh >/dev/null 2>&1 || {
        log_warn "Failed to install bun"
        rm -f /tmp/bun-install.sh
        return
    }
    rm -f /tmp/bun-install.sh

    # Symlink bun into ~/.local/bin for convenient PATH discovery
    if [[ -f "$HOME/.bun/bin/bun" && ! -e "$HOME/.local/bin/bun" ]]; then
        mkdir -p "$HOME/.local/bin"
        ln -sf "$HOME/.bun/bin/bun" "$HOME/.local/bin/bun"
    fi

    log_success "bun installed"
}

install_nvim_config() {
    if [[ -d "$NVIM_CONFIG_DIR" ]]; then
        log_warn "Neovim config already exists — skipping"
        return
    fi

    log_step "Cloning NvChad configuration..."
    git clone "$NVIM_CONFIG_REPO" "$NVIM_CONFIG_DIR" >/dev/null 2>&1
    log_success "NvChad installed"
}

sync_configs() {
    [[ ! -d "$SCRIPT_DIR/.config" ]] && return
    log_step "Syncing .config directory..."
    rsync -a "$SCRIPT_DIR/.config/" "$HOME/.config/" >/dev/null 2>&1
    log_success ".config synced"
}

handle_local_directory() {
    [[ ! -d "$SCRIPT_DIR/.local" ]] && return
    echo
    read -rp "Sync .local directory? (y/n): " choice
    [[ "$choice" =~ ^[yY] ]] || return
    log_step "Syncing .local directory..."
    rsync -a "$SCRIPT_DIR/.local/" "$HOME/.local/" >/dev/null 2>&1
    log_success ".local synced"
}

setup_starship_prompt() {
    log_step "Configuring fish shell prompt..."
    # Starship prompt is autoloaded cleanly via ~/.config/fish/conf.d/starship.fish
    log_success "Fish prompt configured"
}


# ========== MAIN ==========
main() {
    check_root_notice
    check_internet
    enable_universe_repo
    system_update
    install_packages
    install_starship
    install_uv
    install_bun
    install_nvim_config
    sync_configs
    handle_local_directory
    setup_starship_prompt

    echo
    echo -e "${GREEN}======================================================${RESET}"
    echo -e "${GREEN}[✓] Ubuntu setup complete.${RESET}"
    echo -e "${CYAN}Log saved to:${RESET} $LOG_FILE"
    echo -e "${GREEN}======================================================${RESET}"
}

main