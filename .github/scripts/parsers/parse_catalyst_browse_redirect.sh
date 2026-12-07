#!/usr/bin/env bash
set -euo pipefail

CURRENT_VERSION="${CURRENT_VERSION:?CURRENT_VERSION is required}"
GITHUB_OUTPUT="${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"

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

{
  echo "url=$URL"
  echo "url_token=$URL_TOKEN"
  echo "old_version=$CURRENT_VERSION"
} >> "$GITHUB_OUTPUT"
