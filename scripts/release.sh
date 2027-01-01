#!/usr/bin/env bash
# Cut a reviewed release: upstream tag + fork-patches/* + scaffolding overlay -> fork tag.
#
# Usage: scripts/release.sh <upstream-tag> [revision]
#   e.g. scripts/release.sh rust-v0.180.0 0   -> tag rust-v0.180.0-nw.0
#
# Creates the tag locally only. Review it (the tag's tree is the exact build
# input), then: git push origin <tag>
set -euo pipefail

upstream_tag="${1:?usage: scripts/release.sh <upstream-tag> [revision]}"
revision="${2:-0}"
fork_tag="${upstream_tag}-nw.${revision}"

repo_root="$(git rev-parse --show-toplevel)"
cd "$repo_root"

if git rev-parse -q --verify "refs/tags/$fork_tag" >/dev/null; then
  echo "Tag $fork_tag already exists." >&2
  exit 1
fi

# Scaffolding overlay: inert files that must exist in the tagged tree so
# tag-push events can run our workflows. Never affects the cargo build.
overlay_files=(
  FORK.md
  PATCHES.md
  scripts/install.sh
  scripts/release.sh
  .github/workflows/fork-release.yml
  .github/workflows/upstream-bump.yml
)

git fetch --depth 1 upstream tag "$upstream_tag"

wt="$(mktemp -d)"; rmdir "$wt"
git worktree add --detach "$wt" "$upstream_tag"

(
  cd "$wt"
  shopt -s nullglob
  patches=("$repo_root"/fork-patches/*.patch)
  for p in "${patches[@]}"; do
    echo "Applying $(basename "$p")…"
    git am "$p"
  done
  echo "Applied ${#patches[@]} patch(es)."

  for f in "${overlay_files[@]}"; do
    mkdir -p "$(dirname "$f")"
    cp "$repo_root/$f" "$f"
  done
  if [ -d "$repo_root/fork-patches" ]; then
    mkdir -p fork-patches
    cp -r "$repo_root/fork-patches/." fork-patches/
  fi

  git add -A
  git commit -q -m "fork release: ${upstream_tag} + ${#patches[@]} patch(es) (nw.${revision})"
  git tag -a "$fork_tag" -m "codex ${upstream_tag} reviewed build, revision ${revision}"
)

git worktree remove --force "$wt"

echo
echo "Created $fork_tag:"
git log -1 --format='%h %s' "$fork_tag"
echo "Delta vs upstream:"
git diff --stat "$upstream_tag..$fork_tag" | tail -5
echo
echo "Review, then: git push origin $fork_tag"