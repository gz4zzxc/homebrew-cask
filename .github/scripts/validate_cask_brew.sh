#!/usr/bin/env bash
set -euo pipefail

export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_ANALYTICS=1
export HOMEBREW_NO_ENV_HINTS=1

if [[ "$#" -eq 0 ]]; then
  echo "::error::At least one cask token must be provided"
  exit 1
fi

GITHUB_REPOSITORY="${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"

repo_name="${GITHUB_REPOSITORY#*/}"
TAP_NAME="${GITHUB_REPOSITORY%/*}/${repo_name#homebrew-}"

declare -a QUALIFIED_CASKS=()
for cask in "$@"; do
  if [[ ! "$cask" =~ ^[a-z0-9-]+$ ]]; then
    echo "::error::Invalid cask token: $cask"
    exit 1
  fi
  ruby -c "Casks/${cask}.rb"
  QUALIFIED_CASKS+=("${TAP_NAME}/${cask}")
done

# Homebrew requires cask names (not file paths) for brew audit/style.
# The CI checkout is not at Homebrew's tap directory, so we symlink it
# so that Homebrew can discover the cask by fully-qualified name.
TAP_DIR="$(brew --repository)/Library/Taps/${GITHUB_REPOSITORY}"
if [[ -d "$TAP_DIR" && ! -L "$TAP_DIR" ]]; then
  rm -rf "$TAP_DIR"
fi
mkdir -p "$(dirname "$TAP_DIR")"
ln -sf "$(pwd)" "$TAP_DIR"

brew trust --cask "${QUALIFIED_CASKS[@]}"
brew style "${QUALIFIED_CASKS[@]}"
brew audit --cask --strict --skip-style --arch=all "${QUALIFIED_CASKS[@]}"
