#!/usr/bin/env bash
set -euo pipefail

CURRENT_VERSION="${CURRENT_VERSION:?CURRENT_VERSION is required}"
GITHUB_OUTPUT="${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"

feed=$(cat)
SHORT=$(printf "%s" "$feed" | sed -nE 's/.*sparkle:shortVersionString="([^"]+)".*/\1/p' | head -n1)

if [[ -z "${SHORT:-}" ]]; then
  echo "::error::Failed to parse Eudic version."
  exit 1
fi

if [[ ! "$SHORT" =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
  echo "::error::Invalid Eudic version format (Short: $SHORT)."
  exit 1
fi

NEW_VERSION="$SHORT"
echo "Latest version: $NEW_VERSION"

if [[ "$NEW_VERSION" == "$CURRENT_VERSION" ]]; then
  echo "::notice::Already at latest version: $CURRENT_VERSION"
  echo "update_needed=false" >> "$GITHUB_OUTPUT"
  exit 0
fi

echo "::notice::New version available: $NEW_VERSION"

URL="https://static.eudic.net/pkg/eudicmac.dmg"

{
  echo "new_version=$NEW_VERSION"
  echo "new_version_display=$SHORT"
  echo "old_version=$CURRENT_VERSION"
  echo "download_url=$URL"
  echo "update_needed=true"
} >> "$GITHUB_OUTPUT"
