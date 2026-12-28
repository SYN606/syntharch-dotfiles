#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

# ========== SCRIPT METADATA ==========
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="$HOME/.local/state/syn606-setup.log"
TMP_DIR="$(mktemp -d)"

# Ensure user-local toolchains installed on a prior run are discoverable in this session
export PATH="$HOME/.local/bin:$HOME/.bun/bin:$PATH"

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

# ========== DNF ==========
DNF_FLAGS=(-y -q)

# ========== CLI OPTIONS ==========
AUTO_YES=false
SKIP_UPDATE=false

# ========== SYSTEM INFO ==========
DISTRO_ID=""
DISTRO_ID_LIKE=""
DISTRO_VERSION=""
ARCH_UNAME="$(uname -m)"

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Options:
  -y, --yes          Non-interactive mode (accept defaults, skip prompts)
      --skip-update  Skip dnf upgrade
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
    echo -e "${YELLOW}Fedora/RHEL Dotfile Setup${RESET} | ${GREEN}by SYN606${RESET}"
    echo -e "${YELLOW}GitHub Repository${RESET}         | ${CYAN}https://github.com/syn606${RESET}"
    echo -e "${BLUE}======================================================================${RESET}"
}

# ========== VARIABLES ==========
DNF_PACKAGES=(
    fish
    eza
    bat
    fastfetch
    ugrep
    btop
    hwinfo
    tar
    wget
    p7zip
    p7zip-plugins
    unzip
    neovim
    git
    curl
    rsync
    fira-code-fonts
    gcc
    gcc-c++
    make
    python3
    python3-pip
    fzf
    psmisc
    procps-ng
    util-linux-user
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

get_github_latest_tag() {
    local repo="$1"
    local effective_url
    effective_url="$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/${repo}/releases/latest" 2>/dev/null || true)"
    [[ -n "$effective_url" ]] && basename "$effective_url"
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
        DISTRO_ID_LIKE="${ID_LIKE:-}"
        DISTRO_VERSION="${VERSION_ID:-0}"
        log_step "Detected OS: ${PRETTY_NAME:-$DISTRO_ID $DISTRO_VERSION} ($ARCH_UNAME)"
    fi

    if ! command -v dnf &>/dev/null; then
        echo -e "${RED}[ERROR] dnf not found. This script targets Fedora and RHEL-based systems.${RESET}" >&2
        exit 1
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
        if curl -fsSIL --connect-timeout 5 https://fedoraproject.org >/dev/null 2>&1 || \
           curl -fsSIL --connect-timeout 5 https://dl.fedoraproject.org >/dev/null 2>&1; then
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

enable_redhat_repos() {
    # Fedora ships packages directly in main repositories
    if [[ "$DISTRO_ID" == "fedora" ]]; then
        return 0
    fi

    # For RHEL, Rocky, AlmaLinux, CentOS Stream: enable CRB and EPEL
    if [[ "$DISTRO_ID" =~ ^(rhel|centos|rocky|almalinux)$ ]] || [[ "$DISTRO_ID_LIKE" =~ (rhel|centos) ]]; then
        log_step "Configuring EPEL and CRB repositories for $DISTRO_ID $DISTRO_VERSION..."

        if sudo dnf config-manager --set-enabled crb >/dev/null 2>&1 || \
           sudo dnf config-manager --set-enabled powertools >/dev/null 2>&1; then
            log_success "CRB/PowerTools repository enabled"
        fi

        if ! rpm -q epel-release &>/dev/null; then
            if dnf -q info epel-release &>/dev/null; then
                sudo dnf install "${DNF_FLAGS[@]}" epel-release >/dev/null 2>&1 || true
            else
                local major_ver="${DISTRO_VERSION%%.*}"
                sudo dnf install "${DNF_FLAGS[@]}" "https://dl.fedoraproject.org/pub/epel/epel-release-latest-${major_ver}.noarch.rpm" >/dev/null 2>&1 || true
            fi
        fi

        if rpm -q epel-release &>/dev/null; then
            log_success "EPEL repository configured"
        else
            log_warn "Could not install epel-release automatically — some packages may use fallbacks"
        fi
    fi
}

system_update() {
    if [[ "$SKIP_UPDATE" == true ]]; then
        log_warn "Skipping system upgrade (--skip-update)"
        sudo dnf makecache -q >/dev/null 2>&1 || true
        return 0
    fi

    log_step "Updating system packages..."
    sudo dnf upgrade --refresh "${DNF_FLAGS[@]}" >/dev/null 2>&1
    log_success "System updated"
}

install_packages() {
    log_step "Checking required packages..."
    local to_install=()
    local pkg

    for pkg in "${DNF_PACKAGES[@]}"; do
        # Handle 7zip rename in newer Fedora if p7zip is absent
        if [[ "$pkg" == "p7zip" ]] && ! dnf -q info p7zip &>/dev/null && dnf -q info 7zip &>/dev/null; then
            pkg="7zip"
        elif [[ "$pkg" == "p7zip-plugins" ]] && ! dnf -q info p7zip-plugins &>/dev/null && dnf -q info 7zip &>/dev/null; then
            continue
        elif [[ "$pkg" == "wget" ]] && ! dnf -q info wget &>/dev/null; then
            if dnf -q info wget2-wget &>/dev/null; then
                pkg="wget2-wget"
            elif dnf -q info wget2 &>/dev/null; then
                pkg="wget2"
            fi
        elif [[ "$pkg" == "util-linux-user" ]]; then
            command -v chsh &>/dev/null && continue
            if ! dnf -q info util-linux-user &>/dev/null; then
                if dnf -q info chsh &>/dev/null; then
                    pkg="chsh"
                else
                    continue
                fi
            fi
        fi

        if rpm -q "$pkg" &>/dev/null; then
            continue
        fi

        if dnf -q info "$pkg" &>/dev/null; then
            to_install+=("$pkg")
        else
            log_warn "$pkg is not available in dnf for $DISTRO_ID $DISTRO_VERSION — will check fallback"
        fi
    done

    if [[ "${#to_install[@]}" -gt 0 ]]; then
        local pkg_list
        pkg_list="$(IFS=' '; echo "${to_install[*]}")"
        log_step "Installing ${#to_install[@]} package(s): $pkg_list"
        sudo dnf install "${DNF_FLAGS[@]}" "${to_install[@]}" >/dev/null 2>&1 || {
            log_warn "Batch install failed; retrying individually..."
            for pkg in "${to_install[@]}"; do
                sudo dnf install "${DNF_FLAGS[@]}" "$pkg" >/dev/null 2>&1 || log_warn "Failed to install $pkg via dnf"
            done
        }
    else
        log_success "All available dnf packages are already installed"
    fi

    log_success "Package installation step complete"
}

install_eza_fallback() {
    if command -v eza &>/dev/null; then
        log_warn "eza already installed — skipping"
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

    log_step "Installing eza from GitHub releases..."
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
        log_warn "fastfetch already installed — skipping"
        return 0
    fi

    local ff_arch=""
    case "$ARCH_UNAME" in
        x86_64)  ff_arch="amd64" ;;
        aarch64) ff_arch="aarch64" ;;
        *)
            log_warn "Unsupported architecture ($ARCH_UNAME) for fastfetch fallback — skipping"
            return 0
            ;;
    esac

    log_step "Installing fastfetch from GitHub releases..."
    local url="https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-${ff_arch}.rpm"
    local rpm_file="$TMP_DIR/fastfetch.rpm"
    if curl -fsSL "$url" -o "$rpm_file"; then
        if sudo dnf install "${DNF_FLAGS[@]}" "$rpm_file" >/dev/null 2>&1 || sudo rpm -Uvh "$rpm_file" >/dev/null 2>&1; then
            log_success "fastfetch installed"
        else
            log_warn "Failed to install fastfetch .rpm"
        fi
    else
        log_warn "Failed to download fastfetch .rpm"
    fi
}

install_neovim_fallback() {
    local current_ver="0.0.0"
    if command -v nvim &>/dev/null; then
        current_ver="$(nvim --version | head -n1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n1 || echo "0.0.0")"
        if version_ge "$current_ver" "0.10.0"; then
            log_warn "Neovim $current_ver already installed — skipping"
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

install_bat_fallback() {
    if command -v bat &>/dev/null; then
        log_warn "bat already installed — skipping"
        return 0
    fi

    local bat_arch=""
    case "$ARCH_UNAME" in
        x86_64)  bat_arch="x86_64-unknown-linux-musl" ;;
        aarch64) bat_arch="aarch64-unknown-linux-gnu" ;;
        *)
            log_warn "Unsupported architecture ($ARCH_UNAME) for bat fallback — skipping"
            return 0
            ;;
    esac

    log_step "Installing bat from GitHub releases..."
    local tag
    tag="$(get_github_latest_tag "sharkdp/bat")"
    if [[ -z "$tag" ]]; then
        log_warn "Failed to resolve latest bat release tag"
        return 0
    fi

    local url="https://github.com/sharkdp/bat/releases/download/${tag}/bat-${tag}-${bat_arch}.tar.gz"
    local archive="$TMP_DIR/bat.tar.gz"
    if curl -fsSL "$url" -o "$archive" && tar -xzf "$archive" -C "$TMP_DIR"; then
        mkdir -p "$HOME/.local/bin"
        install -m 755 "$TMP_DIR/bat-${tag}-${bat_arch}/bat" "$HOME/.local/bin/bat"
        log_success "bat installed to ~/.local/bin/bat"
    else
        log_warn "Failed to install bat fallback"
    fi
}

install_btop_fallback() {
    if command -v btop &>/dev/null; then
        log_warn "btop already installed — skipping"
        return 0
    fi

    local btop_arch=""
    case "$ARCH_UNAME" in
        x86_64)  btop_arch="x86_64-unknown-linux-musl" ;;
        aarch64) btop_arch="aarch64-unknown-linux-musl" ;;
        *)
            log_warn "Unsupported architecture ($ARCH_UNAME) for btop fallback — skipping"
            return 0
            ;;
    esac

    log_step "Installing btop from GitHub releases..."
    local url="https://github.com/aristocratos/btop/releases/latest/download/btop-${btop_arch}.tbz"
    local archive="$TMP_DIR/btop.tbz"
    if curl -fsSL "$url" -o "$archive" && tar -xjf "$archive" -C "$TMP_DIR"; then
        mkdir -p "$HOME/.local/bin"
        install -m 755 "$TMP_DIR/btop/bin/btop" "$HOME/.local/bin/btop"
        log_success "btop installed to ~/.local/bin/btop"
    else
        log_warn "Failed to install btop fallback"
    fi
}

install_fzf_fallback() {
    if command -v fzf &>/dev/null; then
        log_warn "fzf already installed — skipping"
        return 0
    fi

    local fzf_arch=""
    case "$ARCH_UNAME" in
        x86_64)  fzf_arch="amd64" ;;
        aarch64) fzf_arch="arm64" ;;
        *)
            log_warn "Unsupported architecture ($ARCH_UNAME) for fzf fallback — skipping"
            return 0
            ;;
    esac

    log_step "Installing fzf from GitHub releases..."
    local tag ver
    tag="$(get_github_latest_tag "junegunn/fzf")"
    ver="${tag#v}"
    if [[ -z "$ver" ]]; then
        log_warn "Failed to resolve latest fzf release tag"
        return 0
    fi

    local url="https://github.com/junegunn/fzf/releases/download/${tag}/fzf-${ver}-linux_${fzf_arch}.tar.gz"
    local archive="$TMP_DIR/fzf.tar.gz"
    if curl -fsSL "$url" -o "$archive" && tar -xzf "$archive" -C "$TMP_DIR"; then
        mkdir -p "$HOME/.local/bin"
        install -m 755 "$TMP_DIR/fzf" "$HOME/.local/bin/fzf"
        log_success "fzf installed to ~/.local/bin/fzf"
    else
        log_warn "Failed to install fzf fallback"
    fi
}

install_firacode_fallback() {
    if rpm -q fira-code-fonts &>/dev/null || ls "$HOME/.local/share/fonts/FiraCode"/*.ttf &>/dev/null; then
        log_warn "Fira Code fonts already installed — skipping"
        return 0
    fi

    if ! command -v unzip &>/dev/null; then
        log_warn "unzip not installed — skipping Fira Code font fallback"
        return 0
    fi

    log_step "Installing Fira Code fonts from GitHub releases..."
    local tag
    tag="$(get_github_latest_tag "tonsky/FiraCode")"
    if [[ -z "$tag" ]]; then
        log_warn "Failed to resolve latest FiraCode release tag"
        return 0
    fi

    local url="https://github.com/tonsky/FiraCode/releases/download/${tag}/Fira_Code_${tag}.zip"
    local archive="$TMP_DIR/firacode.zip"
    if curl -fsSL "$url" -o "$archive" && unzip -q "$archive" "ttf/*" -d "$TMP_DIR/firacode"; then
        mkdir -p "$HOME/.local/share/fonts/FiraCode"
        cp -f "$TMP_DIR/firacode/ttf/"*.ttf "$HOME/.local/share/fonts/FiraCode/"
        command -v fc-cache &>/dev/null && fc-cache -f "$HOME/.local/share/fonts" >/dev/null 2>&1 || true
        log_success "Fira Code fonts installed to ~/.local/share/fonts/FiraCode"
    else
        log_warn "Failed to install Fira Code font fallback"
    fi
}

install_starship() {
    run_remote_installer "starship" "https://starship.rs/install.sh" "sh" -y || true
}

install_uv() {
    run_remote_installer "uv" "https://astral.sh/uv/install.sh" "bash" || return 0
    if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]] && ! grep -qF '.local/bin' "$HOME/.bash_profile" 2>/dev/null; then
        if [[ -f "$HOME/.bash_profile" ]]; then
            echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.bash_profile"
            log_warn "~/.local/bin added to ~/.bash_profile (restart shell required)"
        fi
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
    mkdir -p "$HOME/.config"
    if [[ -z "$(rsync -acn --itemize-changes "$SCRIPT_DIR/.config/" "$HOME/.config/" 2>/dev/null)" ]]; then
        log_warn ".config already up to date — skipping"
        return 0
    fi
    log_step "Syncing .config directory..."
    rsync -a "$SCRIPT_DIR/.config/" "$HOME/.config/" >/dev/null 2>&1
    log_success ".config synced"
}

handle_local_directory() {
    [[ ! -d "$SCRIPT_DIR/.local" ]] && return 0
    mkdir -p "$HOME/.local"
    if [[ -z "$(rsync -acn --itemize-changes "$SCRIPT_DIR/.local/" "$HOME/.local/" 2>/dev/null)" ]]; then
        log_warn ".local already up to date — skipping"
        return 0
    fi
    if [[ "$AUTO_YES" != true ]]; then
        echo
        read -rp "Sync .local directory? (y/N): " choice
        [[ "$choice" =~ ^[yY]$ ]] || return 0
    fi
    log_step "Syncing .local directory..."
    rsync -a "$SCRIPT_DIR/.local/" "$HOME/.local/" >/dev/null 2>&1
    log_success ".local synced"
}

setup_fish_shell() {
    log_step "Configuring fish shell prompt..."
    # Starship prompt is autoloaded cleanly via ~/.config/fish/conf.d/starship.fish
    log_success "Fish prompt configured"

    local fish_bin current_login_shell
    fish_bin="$(command -v fish || true)"
    [[ -z "$fish_bin" ]] && return 0

    current_login_shell="$(getent passwd "$USER" 2>/dev/null | cut -d: -f7 || echo "${SHELL:-}")"
    if [[ "$current_login_shell" == "$fish_bin" || "${SHELL:-}" == "$fish_bin" ]]; then
        log_warn "Fish is already your default shell — skipping"
        return 0
    fi

    if [[ "$AUTO_YES" == true ]]; then
        return 0
    fi

    echo
    read -rp "Set fish ($fish_bin) as your default shell? (y/N): " choice
    if [[ "$choice" =~ ^[yY]$ ]]; then
        if command -v chsh &>/dev/null && chsh -s "$fish_bin"; then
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
    enable_redhat_repos
    system_update
    install_packages
    install_eza_fallback
    install_fastfetch_fallback
    install_neovim_fallback
    install_bat_fallback
    install_btop_fallback
    install_fzf_fallback
    install_firacode_fallback
    install_starship
    install_uv
    install_bun
    install_nvim_config
    sync_configs
    handle_local_directory
    setup_fish_shell

    echo
    echo -e "${GREEN}======================================================${RESET}"
    echo -e "${GREEN}[✓] Fedora/RHEL setup complete.${RESET}"
    echo -e "${CYAN}Log saved to:${RESET} $LOG_FILE"
    echo -e "${GREEN}======================================================${RESET}"
}

main "$@"
