#!/usr/bin/env bash
set -euo pipefail

CURRENT_VERSION="${CURRENT_VERSION:?CURRENT_VERSION is required}"
GITHUB_OUTPUT="${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"

json=$(cat)
TAG=$(printf "%s" "$json" | jq -r '.tag_name // empty')

if [[ -z "${TAG:-}" ]]; then
  echo "::error::Failed to parse latest GitHub tag."
  exit 1
fi

if [[ ! "$TAG" =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
  echo "::error::Invalid version tag format: $TAG"
  exit 1
fi

echo "Latest tag: $TAG"

if [[ "$TAG" == "$CURRENT_VERSION" ]]; then
  echo "::notice::Already at latest version: $CURRENT_VERSION"
  echo "update_needed=false" >> "$GITHUB_OUTPUT"
  exit 0
fi

if [[ "$(printf '%s\n' "$CURRENT_VERSION" "$TAG" | sort -V | tail -n1)" != "$TAG" ]]; then
  echo "::notice::Latest tag ${TAG} is not newer than ${CURRENT_VERSION}; leaving unchanged."
  echo "update_needed=false" >> "$GITHUB_OUTPUT"
  exit 0
fi

echo "::notice::New version available: $TAG"

URL="https://github.com/X1a0He/Adobe-Downloader/releases/download/${TAG}/Adobe.Downloader.dmg"

{
  echo "new_version=$TAG"
  echo "old_version=$CURRENT_VERSION"
  echo "download_url=$URL"
  echo "update_needed=true"
} >> "$GITHUB_OUTPUT"
