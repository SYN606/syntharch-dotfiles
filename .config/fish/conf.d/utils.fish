# System diagnostics helpers
function jctl --description "Show recent journalctl errors"
    set -l lines 50
    test (count $argv) -gt 0; and set lines $argv[1]
    journalctl -p 3 -xb -n $lines
end

# Update GRUB configuration
function grubup --description "Update GRUB config"
    if command -v update-grub >/dev/null 2>&1
        sudo update-grub
    else if test -d /boot/grub
        sudo grub-mkconfig -o /boot/grub/grub.cfg
    else
        echo "GRUB directory (/boot/grub) not found or GRUB is not used."
        return 1
    end
end

# Remove pacman database lock safely
function fixpacman --description "Remove pacman db lock"
    if test -f /var/lib/pacman/db.lck
        sudo rm /var/lib/pacman/db.lck
        echo "Pacman lock removed."
    else
        echo "No pacman lock found."
    end
end

# List recently installed packages
function rip --description "Recently installed packages"
    set -l count 200
    test (count $argv) -gt 0; and set count $argv[1]
    if not command -v expac >/dev/null 2>&1
        echo "expac is not installed. Install it with: sudo pacman -S expac"
        return 1
    end
    expac --timefmt="%Y-%m-%d %T" "%l\t%n %v" \
        | sort -k1,1 | tail -n $count | nl
end

# Clear pacman cache safely
function cls-cache --description "Clear pacman cache safely"
    if command -v paccache >/dev/null 2>&1
        echo "Cleaning uninstalled package cache (keeping last 2 versions)..."
        sudo paccache -r
        sudo paccache -ruk0
    else
        read -l -P "Clear unused cached packages with 'pacman -Sc'? (y/N): " confirm
        test (string lower "$confirm") = y; or return
        sudo pacman -Sc
    end
end

# Remove orphaned packages
function orphans --description "Remove orphaned packages"
    set -l ops (pacman -Qdtq 2>/dev/null)
    if test (count $ops) -gt 0
        echo "Removing orphaned packages: $ops"
        sudo pacman -Rns $ops
    else
        echo "No orphaned packages found."
    end
end

# Update pacman mirrorlist using reflector
function mirrors --description "Update pacman mirrorlist"
    set -l country_opt
    if test (count $argv) -gt 0
        set country_opt --country $argv[1]
    end
    echo "Updating pacman mirrorlist using reflector..."
    sudo reflector --verbose $country_opt \
        --protocol https \
        --sort rate -l 20 \
        --save /etc/pacman.d/mirrorlist
end

# Create compressed tar archive
function tarnow --description "Create tar.gz archive"
    if test (count $argv) -lt 2
        echo "Usage: tarnow <archive.tar.gz> <files...>"
        return 1
    end
    tar -acf $argv
end

# Extract compressed tar archive
function untar --description "Extract tar.gz archive"
    if test (count $argv) -eq 0
        echo "Usage: untar <file.tar.gz>"
        return 1
    end
    tar -xvzf $argv
end
