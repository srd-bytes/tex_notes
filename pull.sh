
#!/usr/bin/env bash

set -Eeuo pipefail

# ==========================================
# CONFIGURATION
# ==========================================

BRANCH="main"

error_exit() {
    echo
    echo "ERROR: $1"
    echo "Pull operation stopped."
    exit 1
}

# ==========================================
# 1. CHECK GIT INSTALLATION
# ==========================================

command -v git >/dev/null 2>&1 ||
    error_exit "Git is not installed."

# ==========================================
# 2. INITIALIZE LOCAL REPOSITORY
# ==========================================

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then

    echo "No local Git repository found."
    echo "Initializing repository..."

    git init

fi

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"

echo "Local repository: $ROOT"

# ==========================================
# 3. CONFIGURE REMOTE IF MISSING
# ==========================================

if ! git remote get-url origin >/dev/null 2>&1; then

    echo
    echo "No remote repository configured."

    read -rp "Enter GitHub repository URL: " REMOTE_URL

    [[ -n "$REMOTE_URL" ]] ||
        error_exit "Repository URL cannot be empty."

    git remote add origin "$REMOTE_URL"

fi

REMOTE_URL="$(git remote get-url origin)"

echo
echo "Remote repository: $REMOTE_URL"

# ==========================================
# 4. VERIFY REMOTE ACCESS
# ==========================================

echo
echo "Checking GitHub repository access..."

if ! git ls-remote "$REMOTE_URL" >/dev/null 2>&1; then
    error_exit "Cannot access remote. Check URL, authentication and network."
fi

echo "Remote repository is accessible."

# ==========================================
# 5. CHECK LOCAL BRANCH
# ==========================================

if git rev-parse --verify HEAD >/dev/null 2>&1; then

    CURRENT_BRANCH="$(git branch --show-current)"

    [[ "$CURRENT_BRANCH" == "$BRANCH" ]] ||
        error_exit "Expected branch '$BRANCH'. Current branch: '$CURRENT_BRANCH'."

else

    # Repository has no commits yet
    git symbolic-ref HEAD "refs/heads/$BRANCH"

fi

# ==========================================
# 6. CHECK FOR UNCOMMITTED CHANGES
# ==========================================

if [[ -n "$(git status --porcelain)" ]]; then

    error_exit "Working directory is not clean. Commit or stash your changes before pulling."

fi

# ==========================================
# 7. CHECK WHETHER REMOTE MAIN EXISTS
# ==========================================

echo
echo "Checking remote branch..."

REMOTE_SHA="$(
    git ls-remote --heads "$REMOTE_URL" "refs/heads/$BRANCH" |
    awk 'NR == 1 {print $1}'
)"

if [[ -z "$REMOTE_SHA" ]]; then

    echo
    echo "Remote repository has no '$BRANCH' branch."
    echo "Nothing to pull."
    exit 0

fi

echo "Remote main branch found."

# ==========================================
# 8. FETCH REMOTE CHANGES
# ==========================================

echo
echo "Fetching changes..."

git fetch origin "$BRANCH" ||
    error_exit "Fetch failed."

# ==========================================
# 9. INTEGRATE REMOTE CHANGES
# ==========================================

if ! git rev-parse --verify HEAD >/dev/null 2>&1; then

    echo "Local repository has no commits."
    echo "Checking out remote main branch..."

    git checkout -B "$BRANCH" --track "origin/$BRANCH" ||
        error_exit "Could not check out remote branch."

else

    echo "Rebasing local commits onto remote main..."

    if ! git rebase "origin/$BRANCH"; then

        echo
        echo "Rebase conflict detected."
        echo "Resolve the conflicts manually."
        echo "Continue with: git rebase --continue"
        echo "Cancel with: git rebase --abort"

        exit 1

    fi

fi

# ==========================================
# 10. COMPLETE
# ==========================================

echo
echo "=========================================="
echo "Pull completed successfully!"
echo "=========================================="

git status --short
