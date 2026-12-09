#!/usr/bin/env bash
set -euo pipefail

CURRENT_VERSION="${CURRENT_VERSION:?CURRENT_VERSION is required}"
GITHUB_OUTPUT="${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
FORCE_CHECK="${FORCE_CHECK:-false}"

headers=$(cat)
URL=$(printf "%s" "$headers" | awk 'tolower($1) == "location:" {gsub(/\r/, "", $2); print $2}' | tail -n1)
if [[ -z "${URL:-}" ]]; then
  echo "::error::Failed to resolve Catalyst Browse download URL"
  exit 1
fi

URL_TOKEN=$(printf "%s" "$URL" | sed -E 's#^https://di\.update\.sony\.net/NEX/([^/]+)/Catalyst_Browse\.dmg$#\1#')
if [[ -z "${URL_TOKEN:-}" || "$URL_TOKEN" == "$URL" || ! "$URL_TOKEN" =~ ^[0-9A-Za-z._-]+$ ]]; then
  echo "::error::Failed to extract version token from download URL: $URL"
  exit 1
fi

echo "Resolved download URL: $URL"
echo "Resolved URL token: $URL_TOKEN"

CURRENT_TOKEN=""
if [[ "$CURRENT_VERSION" == *,* ]]; then
  CURRENT_TOKEN="${CURRENT_VERSION#*,}"
fi

if [[ "$FORCE_CHECK" != "true" && -n "$CURRENT_TOKEN" && "$URL_TOKEN" == "$CURRENT_TOKEN" ]]; then
  DOWNLOAD_NEEDED=false
  echo "::notice::URL token unchanged (${URL_TOKEN}); skipping DMG download and PKG inspection"
else
  DOWNLOAD_NEEDED=true
  if [[ "$FORCE_CHECK" == "true" ]]; then
    echo "::notice::Force check enabled; proceeding with DMG inspection"
  else
    echo "::notice::URL token changed (${CURRENT_TOKEN:-<none>} -> ${URL_TOKEN}); DMG inspection required"
  fi
fi

{
  echo "url=$URL"
  echo "url_token=$URL_TOKEN"
  echo "old_version=$CURRENT_VERSION"
  echo "download_needed=$DOWNLOAD_NEEDED"
} >> "$GITHUB_OUTPUT"
