#!/bin/sh
# Publish site/ as the root of the gh-pages branch, which GitHub Pages serves.
# Usage: scripts/publish_site.sh [--push]
set -e
cd "$(git rev-parse --show-toplevel)"
tree=$(git rev-parse HEAD:site)
if git rev-parse --verify --quiet refs/heads/gh-pages >/dev/null; then
  if [ "$(git rev-parse gh-pages^{tree})" = "$tree" ]; then
    echo "gh-pages already matches site/"
  else
    commit=$(git commit-tree "$tree" -p gh-pages -m "docs: publish landing page")
    git update-ref refs/heads/gh-pages "$commit"
    echo "gh-pages updated to $commit"
  fi
else
  commit=$(git commit-tree "$tree" -m "docs: publish landing page")
  git update-ref refs/heads/gh-pages "$commit"
  echo "gh-pages created at $commit"
fi
if [ "$1" = "--push" ]; then
  git push origin gh-pages
fi
