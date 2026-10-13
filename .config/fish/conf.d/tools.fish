# Dotfiles management helpers for syntharch-dotfiles (Ubuntu)

set -g DOTFILES_BRANCH "ubuntu"

# Internal helper to locate dotfiles repo
function __dotfiles_repo
    if set -q DOTFILES_DIR; and test -d "$DOTFILES_DIR"
        echo "$DOTFILES_DIR"
        return 0
    end

    for candidate in "$HOME/syntharch-dotfiles" "$HOME/dotfiles" "$HOME/.dotfiles" "$HOME/code/syntharch-dotfiles"
        if test -d "$candidate/.git"; and test -f "$candidate/script.sh"
            echo (builtin realpath "$candidate")
            return 0
        end
    end

    echo "Dotfiles repo not found. Set \$DOTFILES_DIR or ensure repo is located at ~/syntharch-dotfiles or ~/dotfiles."
    return 1
end

# Internal helper to ensure git repo
function __dotfiles_require_git
    git rev-parse --is-inside-work-tree >/dev/null 2>&1; or begin
        echo "Not a git repository."
        return 1
    end
end


# Update dotfiles from remote
function update_dotfiles --description "Update local dotfiles"
    set -l repo (__dotfiles_repo); or return 1
    set -l cwd (pwd)

    cd $repo; or return 1
    __dotfiles_require_git; or begin
        cd $cwd
        return 1
    end

    set -l remote (git remote get-url origin 2>/dev/null)
    if not string match -qi "*syntharch-dotfiles*" "$remote"; and not string match -qi "*dotfiles*" "$remote"
        read -l -P "Remote ($remote) does not match expected repo. Continue? (y/N): " confirm
        test (string lower "$confirm") = y; or begin
            cd $cwd
            return 1
        end
    end

    # Handle local changes
    if not git diff --quiet; or not git diff --cached --quiet
        read -l -P "Uncommitted changes found. Stash them? (Y/n): " stash
        if not test (string lower "$stash") = n
            git stash push -m "Auto-stash before dotfiles update"
        end
    end

    git fetch origin; or begin
        cd $cwd
        return 1
    end

    git switch $DOTFILES_BRANCH >/dev/null 2>&1; or begin
        echo "Failed to switch to branch '$DOTFILES_BRANCH'"
        cd $cwd
        return 1
    end

    git pull origin $DOTFILES_BRANCH; or begin
        cd $cwd
        return 1
    end

    if test -d .config
        read -l -P "Sync updated .config to ~/.config? (Y/n): " sync_conf
        if test (string lower "$sync_conf") != n
            rsync -av .config/ "$HOME/.config/"
        end
    end

    if test -f script.sh
        read -l -P "Run script.sh now? (y/N): " run
        if test (string lower "$run") = y
            bash ./script.sh
        end
    end

    cd $cwd
end


# Show dotfiles repository status
function dotfiles_status --description "Show dotfiles repo status"
    set -l repo (__dotfiles_repo); or return 1
    set -l cwd (pwd)

    cd $repo; or return 1
    __dotfiles_require_git; or begin
        cd $cwd
        return 1
    end

    echo "Repo: $repo"
    echo "Branch: "(git branch --show-current)
    echo "Remote: "(git remote get-url origin 2>/dev/null)

    git fetch --quiet

    set -l local (git rev-parse HEAD 2>/dev/null)
    set -l remote (git rev-parse origin/$DOTFILES_BRANCH 2>/dev/null)

    if test -n "$remote"
        test "$local" = "$remote"; and echo "Status: up to date"; or echo "Status: updates available"
    else
        echo "Status: tracking upstream remote not configured"
    end

    if git diff --quiet; and git diff --cached --quiet
        echo "Working tree: clean"
    else
        echo "Working tree: dirty"
        git status --porcelain
    end

    set -l stash_count (git stash list | wc -l)
    echo "Stashes: $stash_count"

    cd $cwd
end


# Reset dotfiles repository to clean state
function dotfiles_reset --description "Reset dotfiles repository"
    set -l repo (__dotfiles_repo); or return 1
    set -l cwd (pwd)

    read -l -P "This will discard ALL local changes in $repo. Continue? (yes/no): " confirm
    test "$confirm" = yes; or return 1

    cd $repo; or return 1
    __dotfiles_require_git; or begin
        cd $cwd
        return 1
    end

    git reset --hard HEAD
    git clean -fd

    read -l -P "Pull latest changes? (Y/n): " pull
    test (string lower "$pull") = n; or git pull origin $DOTFILES_BRANCH

    cd $cwd
end