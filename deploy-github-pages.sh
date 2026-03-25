#!/usr/bin/env bash

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 OWNER/REPO" >&2
  exit 1
fi

repo="$1"
branch="main"

if ! gh auth status >/dev/null 2>&1; then
  echo "GitHub CLI is not authenticated. Run: gh auth login" >&2
  exit 1
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "This directory is not a Git repository." >&2
  exit 1
fi

current_branch="$(git branch --show-current)"
if [[ "$current_branch" != "$branch" ]]; then
  echo "Current branch is '$current_branch'. Expected '$branch'." >&2
  exit 1
fi

if gh repo view "$repo" >/dev/null 2>&1; then
  echo "Repository $repo already exists."

  if git remote get-url origin >/dev/null 2>&1; then
    remote_url="$(git remote get-url origin)"
    expected_https="https://github.com/${repo}.git"
    expected_ssh="git@github.com:${repo}.git"

    if [[ "$remote_url" != "$expected_https" && "$remote_url" != "$expected_ssh" ]]; then
      echo "Existing origin remote points to $remote_url" >&2
      echo "Expected $expected_https or $expected_ssh" >&2
      exit 1
    fi
  else
    git remote add origin "https://github.com/${repo}.git"
  fi

  git push -u origin "$branch"
else
  gh repo create "$repo" \
    --public \
    --source=. \
    --remote=origin \
    --push \
    --disable-issues \
    --disable-wiki
fi

if gh api "repos/${repo}/pages" >/dev/null 2>&1; then
  gh api \
    --method PUT \
    -H "Accept: application/vnd.github+json" \
    "repos/${repo}/pages" \
    -f source[branch]="$branch" \
    -f source[path]=/
else
  gh api \
    --method POST \
    -H "Accept: application/vnd.github+json" \
    "repos/${repo}/pages" \
    -f source[branch]="$branch" \
    -f source[path]=/
fi

echo
echo "GitHub Pages is being published from ${repo}@${branch}:/"
echo "Repository: https://github.com/${repo}"
echo "Pages URL: https://${repo%%/*}.github.io/${repo#*/}/"
