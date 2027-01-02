#!/usr/bin/env bash
# Install a reviewed codex build from the fork's GitHub releases.
#
# Usage:
#   CODEX_FORK_REPO=<owner>/codex scripts/install.sh [tag]
#
# Tag defaults to the latest release. Private repos need auth:
# `gh auth login` (preferred) or GH_TOKEN=<fine-grained PAT with
# contents:read on the fork>.
set -euo pipefail

REPO="${CODEX_FORK_REPO:?Set CODEX_FORK_REPO=<owner>/codex (your private fork)}"
TAG="${1:-}"
INSTALL_DIR="${CODEX_INSTALL_DIR:-$HOME/.local/bin}"

detect_target() {
  local os arch
  os="$(uname -s | tr '[:upper:]' '[:lower:]')"
  arch="$(uname -m)"
  case "$os-$arch" in
    linux-aarch64) echo aarch64-unknown-linux-gnu ;;
    linux-x86_64) echo x86_64-unknown-linux-musl ;;
    darwin-arm64) echo aarch64-apple-darwin ;;
    darwin-x86_64) echo x86_64-apple-darwin ;;
    *) echo "unsupported platform: $os $arch" >&2; exit 1 ;;
  esac
}

have_gh() { command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; }

target="$(detect_target)"
archive="codex-${target}.tar.gz"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

if [ -z "$TAG" ]; then
  if have_gh; then
    TAG="$(gh api "repos/$REPO/releases/latest" --jq .tag_name)"
  elif [ -n "${GH_TOKEN:-}" ]; then
    TAG="$(curl -fsSL -H "Authorization: Bearer $GH_TOKEN" \
      "https://api.github.com/repos/$REPO/releases/latest" | sed -n 's/.*"tag_name": "\([^"]*\)".*/\1/p')"
  else
    echo "Need a tag argument, or gh auth / GH_TOKEN to resolve the latest release." >&2
    exit 1
  fi
fi

echo "Fetching $REPO release $TAG ($target)…"
if have_gh; then
  gh release download "$TAG" --repo "$REPO" \
    --pattern "$archive" --pattern "$archive.sha256" --dir "$tmp"
elif [ -n "${GH_TOKEN:-}" ]; then
  base="https://github.com/$REPO/releases/download/$TAG"
  curl -fsSL -H "Authorization: Bearer $GH_TOKEN" -o "$tmp/$archive" "$base/$archive"
  curl -fsSL -H "Authorization: Bearer $GH_TOKEN" -o "$tmp/$archive.sha256" "$base/$archive.sha256"
else
  echo "Need gh auth or GH_TOKEN for private-repo downloads." >&2
  exit 1
fi

echo "Verifying checksum…"
( cd "$tmp" && sha256sum --check "$archive.sha256" )

tar xzf "$tmp/$archive" -C "$tmp"
mkdir -p "$INSTALL_DIR"
install -m 0755 "$tmp/codex" "$INSTALL_DIR/codex"
echo "Installed $INSTALL_DIR/codex"
"$INSTALL_DIR/codex" --version