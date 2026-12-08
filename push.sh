
#!/usr/bin/env bash

set -Eeuo pipefail

BRANCH="main"

error_exit() {
    echo
    echo "ERROR: $1"
    exit 1
}

# ------------------------------------------
# 1. Check dependencies
# ------------------------------------------

command -v git >/dev/null || error_exit "Git is not installed."

# ------------------------------------------
# 2. Initialize local repository if necessary
# ------------------------------------------

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Initializing local Git repository..."
    git init -b "$BRANCH"
fi

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"

# ------------------------------------------
# 3. Configure remote if missing
# ------------------------------------------

if ! git remote get-url origin >/dev/null 2>&1; then

    echo "No remote repository configured."

    read -rp "Enter GitHub repository URL: " REMOTE_URL

    [[ -n "$REMOTE_URL" ]] || error_exit "URL cannot be empty."

    git remote add origin "$REMOTE_URL"

fi

REMOTE_URL="$(git remote get-url origin)"

echo "Remote: $REMOTE_URL"

# ------------------------------------------
# 4. Verify GitHub repository
# ------------------------------------------

if ! git ls-remote "$REMOTE_URL" >/dev/null 2>&1; then
    error_exit "Cannot access remote repository. Check URL, existence and authentication."
fi

# ------------------------------------------
# 5. Check branch
# ------------------------------------------

CURRENT_BRANCH="$(git branch --show-current)"

if [[ "$CURRENT_BRANCH" != "$BRANCH" ]]; then
    error_exit "Expected branch '$BRANCH'. Current branch: '$CURRENT_BRANCH'."
fi

# ------------------------------------------
# 6. Check Git identity
# ------------------------------------------

git var GIT_AUTHOR_IDENT >/dev/null 2>&1 ||
    error_exit "Configure Git username and email."

# ------------------------------------------
# 7. Commit local changes
# ------------------------------------------

git add -A

if ! git diff --cached --quiet; then

    read -rp "Enter commit message: " MESSAGE
    MESSAGE="${MESSAGE:-Updated engineering notes}"

    git commit -m "$MESSAGE"

else    echo "No new changes to commit."
fi

git rev-parse --verify HEAD >/dev/null 2>&1 ||
    error_exit "No local commit exists."

# ------------------------------------------
# 8. Fetch remote changes
# ------------------------------------------

echo "Checking remote branches..."

REMOTE_SHA="$(git ls-remote --heads origin "$BRANCH" | awk 'NR==1 {print $1}')"

if [[ -n "$REMOTE_SHA" ]]; then

    echo "Remote main branch exists."
    git fetch origin "$BRANCH" ||
        error_exit "Fetch failed."

else

    echo "Remote main branch does not exist."
    echo "Repository is empty or has no main branch."

fi
# ------------------------------------------
# 9. Integrate remote changes
# ------------------------------------------

if [[ -n "$REMOTE_SHA" ]]; then

    echo "Remote branch exists. Rebasing..."

    git rebase "origin/$BRANCH" || {
        echo "Conflict detected."
        echo "Resolve conflicts and run: git rebase --continue"
        echo "To cancel: git rebase --abort"
        exit 1
    }

else
    echo "Remote branch is empty. Initial upload."
fi

# ------------------------------------------
# 10. Push
# ------------------------------------------

git push -u origin "$BRANCH"

echo
echo "================================"
echo "Upload completed successfully!"
echo "================================"

