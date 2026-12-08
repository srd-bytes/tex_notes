
#!/usr/bin/env bash
set -Eeuo pipefail

BRANCH="main"

error_exit() {
    echo
    echo "ERROR: $1"
    exit 1
}

# ------------------------------------------
# Check dependencies
# ------------------------------------------

command -v git >/dev/null || error_exit "Git is not installed."
command -v gh >/dev/null || error_exit "GitHub CLI is not installed."

gh auth status >/dev/null 2>&1 ||
    error_exit "Run gh auth login first."

# ------------------------------------------
# Initialize local repository
# ------------------------------------------

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Initializing local Git repository..."
    git init -b "$BRANCH"
fi

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"

# ------------------------------------------
# Check branch
# ------------------------------------------

CURRENT_BRANCH="$(git branch --show-current)"

if [[ "$CURRENT_BRANCH" != "$BRANCH" ]]; then
    error_exit "Expected branch '$BRANCH'. Current branch: '$CURRENT_BRANCH'."
fi

# ------------------------------------------
# Ask for remote URL
# ------------------------------------------

if ! git remote get-url origin >/dev/null 2>&1; then

    echo "No remote configured."

    read -rp "Enter your GitHub repository URL: " REMOTE_URL

    [[ -n "$REMOTE_URL" ]] || error_exit "URL cannot be empty."

    git remote add origin "$REMOTE_URL"

fi

REMOTE_URL="$(git remote get-url origin)"

echo "Using remote: $REMOTE_URL"

# ------------------------------------------
# Verify GitHub URL and identify repository
# ------------------------------------------

REPO="${REMOTE_URL%.git}"

if [[ "$REPO" =~ ^git@github\.com:([^/]+/[^/]+)$ ]]; then
    REPO="${BASH_REMATCH[1]}"
elif [[ "$REPO" =~ ^https?://github\.com/([^/]+/[^/]+)$ ]]; then
    REPO="${BASH_REMATCH[1]}"
else
    error_exit "Unsupported GitHub URL format."
fi

# ------------------------------------------
# Check whether remote exists
# ------------------------------------------

if ! gh repo view "$REPO" >/dev/null 2>&1; then

    echo "GitHub repository does not exist."
    read -rp "Create this repository on GitHub? (y/n): " ANSWER

    if [[ "$ANSWER" =~ ^[Yy]$ ]]; then
        gh repo create "$REPO" --private ||
            error_exit "Repository creation failed."
    else
        error_exit "Repository creation cancelled."
    fi

fi

# ------------------------------------------
# Check Git identity
# ------------------------------------------

git var GIT_AUTHOR_IDENT >/dev/null 2>&1 ||
    error_exit "Configure Git username and email."

# ------------------------------------------
# Commit local changes
# ------------------------------------------

git add -A

if ! git diff --cached --quiet; then

    read -rp "Enter commit message: " MESSAGE
    MESSAGE="${MESSAGE:-Updated engineering notes}"

    git commit -m "$MESSAGE"

else
    echo "No new local changes."
fi

git rev-parse --verify HEAD >/dev/null 2>&1 ||
    error_exit "No local commit exists."

# ------------------------------------------
# Fetch remote
# ------------------------------------------

echo "Fetching GitHub changes..."

git fetch origin "$BRANCH" ||
    error_exit "Fetch failed."

REMOTE_SHA="$(git ls-remote --heads origin "$BRANCH" | awk 'NR==1 {print $1}')"

# ------------------------------------------
# Integrate remote history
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
# Push
# ------------------------------------------

git push -u origin "$BRANCH" ||
    error_exit "Push failed."

echo
echo "Upload completed successfully!"

