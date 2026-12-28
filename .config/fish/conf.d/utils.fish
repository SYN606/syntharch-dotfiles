# System diagnostics helpers (Fedora/RHEL)

# Show recent journalctl errors
function jctl --description "Show recent journalctl errors"
    set -l lines 50
    if test (count $argv) -ge 1
        set lines $argv[1]
    end

    journalctl -p err -xb -n $lines --no-pager
end


# Update GRUB configuration
function grubup --description "Update GRUB config"
    if type -q grub2-mkconfig; and test -d /boot/grub2
        sudo grub2-mkconfig -o /boot/grub2/grub.cfg
    else if type -q grub-mkconfig; and test -d /boot/grub
        sudo grub-mkconfig -o /boot/grub/grub.cfg
    else
        echo "GRUB directory (/boot/grub2 or /boot/grub) not found or GRUB is not used."
        return 1
    end
end


# Fix DNF/RPM lock or database issues safely
function fixdnf --description "Fix DNF/RPM cache and database safely"
    if type -q pgrep; and pgrep -fa "dnf|rpm" >/dev/null 2>&1
        echo "DNF or RPM is currently running. Wait before fixing."
        return 1
    end

    sudo dnf clean all
    sudo rpm --rebuilddb

    echo "DNF cache cleared and RPM database rebuilt."
end


# List recently installed packages
function rip --description "Recently installed packages"
    set -l count 200
    if test (count $argv) -ge 1
        set count $argv[1]
    end

    rpm -qa --last 2>/dev/null \
        | head -n $count \
        | nl
end


# Clean DNF cache interactively
function cls-cache --description "Clear DNF cache"
    read -l -P "Clear all cached packages? (y/N) " confirm

    if test (string lower "$confirm") != y
        echo "Cancelled."
        return
    end

    sudo dnf clean all
    echo "DNF cache cleared."
end


# Remove orphaned packages
function orphans --description "Remove orphaned packages"
    sudo dnf autoremove
end


# Refresh DNF metadata cache
function dnfup --description "Refresh DNF package metadata"
    sudo dnf makecache --refresh
end


# Create compressed tar archive
function tarnow --description "Create tar.gz archive"
    if test (count $argv) -lt 2
        echo "Usage: tarnow <archive.tar.gz> <files...>"
        return 1
    end

    set -l archive $argv[1]
    set -l files $argv[2..-1]

    tar -czvf $archive $files
end


# Extract tar archive (auto-detect compression)
function untar --description "Extract tar archive"
    if test (count $argv) -eq 0
        echo "Usage: untar <archive>"
        return 1
    end

    tar -xvf $argv
end
