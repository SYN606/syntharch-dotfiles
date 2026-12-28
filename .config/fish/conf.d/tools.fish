# Dotfiles management helpers for syntharch-dotfiles (Fedora/RHEL)

set -g DOTFILES_BRANCH "RHEL"

# Internal helper to locate dotfiles repo
function __dotfiles_repo
    if set -q DOTFILES_DIR; and test -d "$DOTFILES_DIR"
        echo "$DOTFILES_DIR"
        return 0
    end

    for candidate in "$HOME/syntharch-dotfiles" "$HOME/dotfiles" "$HOME/.dotfiles" "$HOME/code/syntharch-dotfiles"
        if test -d "$candidate/.git"; and test -f "$candidate/script.sh"
            builtin realpath "$candidate"
            return 0
        end
    end

    echo "Dotfiles repo not found. Set \$DOTFILES_DIR or ensure repo is located at ~/syntharch-dotfiles or ~/dotfiles." >&2
    return 1
end

# Internal helper to ensure git repo
function __dotfiles_require_git -a repo
    git -C "$repo" rev-parse --is-inside-work-tree >/dev/null 2>&1; or begin
        echo "Not a git repository: $repo"
        return 1
    end
end


# Update dotfiles from remote
function update_dotfiles --description "Update local dotfiles"
    set -l repo (__dotfiles_repo); or return 1
    __dotfiles_require_git "$repo"; or return 1

    set -l remote (git -C "$repo" remote get-url origin 2>/dev/null)
    if not string match -qi "*syntharch-dotfiles*" "$remote"; and not string match -qi "*dotfiles*" "$remote"
        read -l -P "Remote ($remote) does not match expected repo. Continue? (y/N): " confirm
        test (string lower "$confirm") = y; or return 1
    end

    # Handle local changes
    if not git -C "$repo" diff --quiet; or not git -C "$repo" diff --cached --quiet
        read -l -P "Uncommitted changes found. Stash them? (Y/n): " stash
        if test (string lower "$stash") != n
            git -C "$repo" stash push -m "Auto-stash before dotfiles update"
        end
    end

    git -C "$repo" fetch origin; or return 1

    git -C "$repo" switch $DOTFILES_BRANCH >/dev/null 2>&1; or begin
        echo "Failed to switch to branch '$DOTFILES_BRANCH'"
        return 1
    end

    git -C "$repo" pull --ff-only origin $DOTFILES_BRANCH; or return 1

    if test -d "$repo/.config"
        read -l -P "Sync updated .config to ~/.config? (Y/n): " sync_conf
        if test (string lower "$sync_conf") != n
            rsync -av "$repo/.config/" "$HOME/.config/"
        end
    end

    if test -f "$repo/script.sh"
        read -l -P "Run script.sh now? (y/N): " run
        if test (string lower "$run") = y
            bash "$repo/script.sh"
        end
    end
end


# Show dotfiles repository status
function dotfiles_status --description "Show dotfiles repo status"
    set -l repo (__dotfiles_repo); or return 1
    __dotfiles_require_git "$repo"; or return 1

    echo "Repo: $repo"
    echo "Branch: "(git -C "$repo" branch --show-current)
    echo "Remote: "(git -C "$repo" remote get-url origin 2>/dev/null)

    git -C "$repo" fetch --quiet

    set -l local_sha (git -C "$repo" rev-parse HEAD 2>/dev/null)
    set -l remote_sha (git -C "$repo" rev-parse origin/$DOTFILES_BRANCH 2>/dev/null)

    if test -n "$remote_sha"
        test "$local_sha" = "$remote_sha"; and echo "Status: up to date"; or echo "Status: updates available"
    else
        echo "Status: tracking upstream remote not configured"
    end

    if git -C "$repo" diff --quiet; and git -C "$repo" diff --cached --quiet
        echo "Working tree: clean"
    else
        echo "Working tree: dirty"
        git -C "$repo" status --porcelain
    end

    set -l stash_count (count (git -C "$repo" stash list))
    echo "Stashes: $stash_count"
end


# Reset dotfiles repository to clean state
function dotfiles_reset --description "Reset dotfiles repository"
    set -l repo (__dotfiles_repo); or return 1
    __dotfiles_require_git "$repo"; or return 1

    read -l -P "This will discard ALL local changes in $repo. Continue? (yes/no): " confirm
    test "$confirm" = yes; or return 1

    git -C "$repo" reset --hard HEAD
    git -C "$repo" clean -fd

    read -l -P "Pull latest changes? (Y/n): " pull
    test (string lower "$pull") = n; or git -C "$repo" pull origin $DOTFILES_BRANCH
end
