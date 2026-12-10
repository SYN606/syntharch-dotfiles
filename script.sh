#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

# ========== SCRIPT METADATA ==========
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="$HOME/.local/state/syn606-setup.log"
TMP_DIR="$(mktemp -d)"

mkdir -p "$(dirname "$LOG_FILE")"
# Keep colored output on terminal while stripping ANSI escapes in the log file
exec > >(tee >(sed -E 's/\x1B\[[0-9;]*[mK]//g' >> "$LOG_FILE")) 2>&1

# ========== COLORS ==========
GREEN="\e[38;2;119;221;119m"
YELLOW="\e[38;2;253;253;150m"
BLUE="\e[38;2;174;198;207m"
RED="\e[38;2;255;105;97m"
CYAN="\e[38;2;176;224;230m"
RESET="\e[0m"

# ========== TRAPS ==========
cleanup() {
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT
trap 'echo -e "\n${RED}[ERROR] Script failed at line $LINENO (command: $BASH_COMMAND)${RESET}" >&2' ERR

# ========== APT ==========
export DEBIAN_FRONTEND=noninteractive
APT_FLAGS=(-y -qq)

# ========== CLI OPTIONS ==========
AUTO_YES=false
SKIP_UPDATE=false

# ========== SYSTEM INFO ==========
DISTRO_ID=""
DISTRO_VERSION=""
ARCH_UNAME="$(uname -m)"
ARCH_DEB="$(dpkg --print-architecture 2>/dev/null || echo "amd64")"

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Options:
  -y, --yes          Non-interactive mode (accept defaults, skip prompts)
      --skip-update  Skip apt-get update and upgrade
  -h, --help         Show this help message and exit
EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -y|--yes)
                AUTO_YES=true
                ;;
            --skip-update)
                SKIP_UPDATE=true
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                echo -e "${RED}[ERROR] Unknown option: $1${RESET}" >&2
                usage >&2
                exit 1
                ;;
        esac
        shift
    done
}

# ========== BANNER ==========
print_banner() {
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
    echo -e "${YELLOW}Ubuntu/Debian Dotfile Setup${RESET} | ${GREEN}by SYN606${RESET}"
    echo -e "${YELLOW}GitHub Repository${RESET}        | ${CYAN}https://github.com/syn606${RESET}"
    echo -e "${BLUE}======================================================================${RESET}"
}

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

ensure_local_bin_symlink() {
    local target="$1"
    local link_name="$2"
    if [[ -x "$target" ]]; then
        mkdir -p "$HOME/.local/bin"
        ln -sf "$target" "$HOME/.local/bin/$link_name"
    fi
}

version_ge() {
    # Returns 0 if $1 >= $2 (using sort -V)
    [[ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n1)" == "$2" ]]
}

run_remote_installer() {
    local name="$1"
    local url="$2"
    local runner="$3"
    shift 3

    if command -v "$name" &>/dev/null; then
        log_warn "$name already installed"
        return 0
    fi

    log_step "Installing $name..."
    local installer="$TMP_DIR/${name}-install.sh"
    if ! curl -fsSL "$url" -o "$installer"; then
        log_warn "Failed to download $name installer"
        return 1
    fi

    if ! "$runner" "$installer" "$@" >/dev/null 2>&1; then
        log_warn "Failed to install $name"
        return 1
    fi

    log_success "$name installed"
}

# ========== STEPS ==========
detect_distro() {
    if [[ -r /etc/os-release ]]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        DISTRO_ID="${ID:-unknown}"
        DISTRO_VERSION="${VERSION_ID:-0}"
        log_step "Detected OS: ${PRETTY_NAME:-$DISTRO_ID $DISTRO_VERSION} ($ARCH_DEB)"
    fi
}

check_root_notice() {
    if [[ "$EUID" -ne 0 ]]; then
        log_warn "Sudo will be requested when required."
    fi
}

check_internet() {
    log_step "Checking internet connectivity..."
    if command -v curl &>/dev/null; then
        if curl -fsSIL --connect-timeout 5 https://archive.ubuntu.com >/dev/null 2>&1 || \
           curl -fsSIL --connect-timeout 5 https://deb.debian.org >/dev/null 2>&1; then
            log_success "Internet connection OK"
            return 0
        fi
    elif command -v ping &>/dev/null; then
        if ping -q -c 1 -W 3 1.1.1.1 &>/dev/null; then
            log_success "Internet connection OK"
            return 0
        fi
    fi

    echo -e "${RED}[ERROR] No internet connection detected.${RESET}" >&2
    exit 1
}

enable_ubuntu_repos() {
    if [[ ! -r /etc/os-release ]] || ! grep -qiE '^(ID|ID_LIKE)=.*ubuntu' /etc/os-release; then
        return 0
    fi

    log_step "Configuring Ubuntu repositories..."
    if ! command -v add-apt-repository &>/dev/null; then
        if apt-cache show software-properties-common &>/dev/null || \
           sudo apt-get update -qq >/dev/null 2>&1; then
            sudo apt-get install "${APT_FLAGS[@]}" software-properties-common >/dev/null 2>&1 || true
        fi
    fi

    if command -v add-apt-repository &>/dev/null; then
        sudo add-apt-repository -y universe >/dev/null 2>&1 || true
        # Add Fish 4 PPA for consistent Fish 4.x across Ubuntu 22.04/24.04+
        sudo add-apt-repository -y ppa:fish-shell/release-4 >/dev/null 2>&1 || true
        log_success "Ubuntu universe and Fish PPA configured"
    else
        log_warn "add-apt-repository unavailable — using existing apt repositories"
    fi
}

system_update() {
    if [[ "$SKIP_UPDATE" == true ]]; then
        log_warn "Skipping system update (--skip-update)"
        sudo apt-get update -qq >/dev/null
        return 0
    fi

    log_step "Updating system packages..."
    sudo apt-get update -qq >/dev/null
    sudo apt-get upgrade "${APT_FLAGS[@]}" >/dev/null
    log_success "System updated"
}

install_packages() {
    log_step "Checking required packages..."
    local to_install=()
    local pkg

    for pkg in "${APT_PACKAGES[@]}"; do
        # Handle 7zip rename in newer Ubuntu if p7zip-full is absent
        if [[ "$pkg" == "p7zip-full" ]] && ! apt-cache show p7zip-full &>/dev/null && apt-cache show 7zip &>/dev/null; then
            pkg="7zip"
        fi

        if dpkg -s "$pkg" &>/dev/null; then
            continue
        fi
        if apt-cache show "$pkg" &>/dev/null; then
            to_install+=("$pkg")
        else
            log_warn "$pkg is not available in apt for Ubuntu $DISTRO_VERSION — will check fallback"
        fi
    done

    if [[ "${#to_install[@]}" -gt 0 ]]; then
        log_step "Installing ${#to_install[@]} package(s): ${to_install[*]}"
        sudo apt-get install "${APT_FLAGS[@]}" "${to_install[@]}" >/dev/null || {
            log_warn "Batch install failed; retrying individually..."
            for pkg in "${to_install[@]}"; do
                sudo apt-get install "${APT_FLAGS[@]}" "$pkg" >/dev/null || log_warn "Failed to install $pkg via apt"
            done
        }
    else
        log_success "All available apt packages are already installed"
    fi

    # Ensure 'bat' symlink exists for tools expecting bat instead of batcat
    if command -v batcat &>/dev/null && ! command -v bat &>/dev/null; then
        ensure_local_bin_symlink "$(command -v batcat)" "bat"
    fi

    log_success "Package installation step complete"
}

install_eza_fallback() {
    if command -v eza &>/dev/null; then
        return 0
    fi

    local eza_arch=""
    case "$ARCH_UNAME" in
        x86_64)  eza_arch="x86_64-unknown-linux-gnu" ;;
        aarch64) eza_arch="aarch64-unknown-linux-gnu" ;;
        *)
            log_warn "Unsupported architecture ($ARCH_UNAME) for eza fallback — skipping"
            return 0
            ;;
    esac

    log_step "Installing eza from GitHub releases (fallback for older Ubuntu)..."
    local url="https://github.com/eza-community/eza/releases/latest/download/eza_${eza_arch}.tar.gz"
    local archive="$TMP_DIR/eza.tar.gz"
    if curl -fsSL "$url" -o "$archive" && tar -xzf "$archive" -C "$TMP_DIR"; then
        mkdir -p "$HOME/.local/bin"
        install -m 755 "$TMP_DIR/eza" "$HOME/.local/bin/eza"
        log_success "eza installed to ~/.local/bin/eza"
    else
        log_warn "Failed to install eza fallback"
    fi
}

install_fastfetch_fallback() {
    if command -v fastfetch &>/dev/null; then
        return 0
    fi

    local ff_arch=""
    case "$ARCH_DEB" in
        amd64) ff_arch="amd64" ;;
        arm64) ff_arch="aarch64" ;;
        *)
            log_warn "Unsupported architecture ($ARCH_DEB) for fastfetch fallback — skipping"
            return 0
            ;;
    esac

    log_step "Installing fastfetch from GitHub releases (fallback for Ubuntu $DISTRO_VERSION)..."
    local url="https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-${ff_arch}.deb"
    local deb_file="$TMP_DIR/fastfetch.deb"
    if curl -fsSL "$url" -o "$deb_file"; then
        if sudo apt-get install "${APT_FLAGS[@]}" "$deb_file" >/dev/null 2>&1 || sudo dpkg -i "$deb_file" >/dev/null 2>&1; then
            log_success "fastfetch installed"
        else
            log_warn "Failed to install fastfetch .deb"
        fi
    else
        log_warn "Failed to download fastfetch .deb"
    fi
}

install_neovim_fallback() {
    local current_ver="0.0.0"
    if command -v nvim &>/dev/null; then
        current_ver="$(nvim --version | head -n1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n1 || echo "0.0.0")"
        if version_ge "$current_ver" "0.10.0"; then
            return 0
        fi
        log_warn "Neovim $current_ver is older than 0.10.0 (required by NvChad) — installing newer Neovim..."
    else
        log_step "Installing Neovim from GitHub releases..."
    fi

    local nvim_arch=""
    case "$ARCH_UNAME" in
        x86_64)  nvim_arch="x86_64" ;;
        aarch64) nvim_arch="arm64" ;;
        *)
            log_warn "Unsupported architecture ($ARCH_UNAME) for Neovim fallback — keeping existing"
            return 0
            ;;
    esac

    local url="https://github.com/neovim/neovim/releases/latest/download/nvim-linux-${nvim_arch}.tar.gz"
    local archive="$TMP_DIR/nvim.tar.gz"
    if curl -fsSL "$url" -o "$archive"; then
        mkdir -p "$HOME/.local/opt"
        rm -rf "$HOME/.local/opt/nvim"
        tar -xzf "$archive" -C "$HOME/.local/opt"
        mv "$HOME/.local/opt/nvim-linux-${nvim_arch}" "$HOME/.local/opt/nvim"
        ensure_local_bin_symlink "$HOME/.local/opt/nvim/bin/nvim" "nvim"
        log_success "Neovim updated in ~/.local/bin/nvim"
    else
        log_warn "Failed to download Neovim release"
    fi
}

install_starship() {
    run_remote_installer "starship" "https://starship.rs/install.sh" "sh" -y || true
}

install_uv() {
    run_remote_installer "uv" "https://astral.sh/uv/install.sh" "bash" || return 0
    if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]] && ! grep -qF '.local/bin' "$HOME/.profile" 2>/dev/null; then
        echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.profile"
        log_warn "~/.local/bin added to ~/.profile (restart shell required)"
    fi
}

install_bun() {
    run_remote_installer "bun" "https://bun.sh/install" "bash" || return 0
    ensure_local_bin_symlink "$HOME/.bun/bin/bun" "bun"
}

install_nvim_config() {
    if [[ -d "$NVIM_CONFIG_DIR" ]]; then
        log_warn "Neovim config already exists — skipping"
        return 0
    fi

    if ! command -v git &>/dev/null; then
        log_warn "git not installed — skipping NvChad clone"
        return 0
    fi

    log_step "Cloning NvChad configuration..."
    git clone --depth 1 "$NVIM_CONFIG_REPO" "$NVIM_CONFIG_DIR" >/dev/null 2>&1
    log_success "NvChad installed"
}

sync_configs() {
    [[ ! -d "$SCRIPT_DIR/.config" ]] && return 0
    log_step "Syncing .config directory..."
    mkdir -p "$HOME/.config"
    rsync -a "$SCRIPT_DIR/.config/" "$HOME/.config/" >/dev/null 2>&1
    log_success ".config synced"
}

handle_local_directory() {
    [[ ! -d "$SCRIPT_DIR/.local" ]] && return 0
    if [[ "$AUTO_YES" != true ]]; then
        echo
        read -rp "Sync .local directory? (y/N): " choice
        [[ "$choice" =~ ^[yY]$ ]] || return 0
    fi
    log_step "Syncing .local directory..."
    mkdir -p "$HOME/.local"
    rsync -a "$SCRIPT_DIR/.local/" "$HOME/.local/" >/dev/null 2>&1
    log_success ".local synced"
}

setup_fish_shell() {
    log_step "Configuring fish shell prompt..."
    # Starship prompt is autoloaded cleanly via ~/.config/fish/conf.d/starship.fish
    log_success "Fish prompt configured"

    local fish_bin
    fish_bin="$(command -v fish || true)"
    [[ -z "$fish_bin" ]] && return 0

    if [[ "${SHELL:-}" == "$fish_bin" ]]; then
        log_success "Fish is already your default shell"
        return 0
    fi

    if [[ "$AUTO_YES" == true ]]; then
        return 0
    fi

    echo
    read -rp "Set fish ($fish_bin) as your default shell? (y/N): " choice
    if [[ "$choice" =~ ^[yY]$ ]]; then
        if chsh -s "$fish_bin"; then
            log_success "Default shell changed to fish (log out and back in to apply)"
        else
            log_warn "Could not change default shell automatically; run: chsh -s $fish_bin"
        fi
    fi
}

# ========== MAIN ==========
main() {
    parse_args "$@"
    print_banner
    detect_distro
    check_root_notice
    check_internet
    enable_ubuntu_repos
    system_update
    install_packages
    install_eza_fallback
    install_fastfetch_fallback
    install_neovim_fallback
    install_starship
    install_uv
    install_bun
    install_nvim_config
    sync_configs
    handle_local_directory
    setup_fish_shell

    echo
    echo -e "${GREEN}======================================================${RESET}"
    echo -e "${GREEN}[✓] Ubuntu/Debian setup complete.${RESET}"
    echo -e "${CYAN}Log saved to:${RESET} $LOG_FILE"
    echo -e "${GREEN}======================================================${RESET}"
}

main "$@"
