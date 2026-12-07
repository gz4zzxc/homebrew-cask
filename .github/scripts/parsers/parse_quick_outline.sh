#!/usr/bin/env bash
set -euo pipefail

CURRENT_VERSION="${CURRENT_VERSION:?CURRENT_VERSION is required}"
GITHUB_OUTPUT="${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"

json=$(cat)

# Newest non-draft, non-prerelease release whose tag equals the cask
# version (bare dotted numeric tag, no "v" prefix) and that has
# QuickOutline-<ver>-macos.dmg. The cask URL is
# releases/download/#{version}/..., so a v-prefixed tag would 404.
selected=$(printf '%s' "$json" | jq -r '
  (if type == "array" then . else [] end)
  | map(
      select(.draft == false and .prerelease == false)
      | select((.tag_name // "") | test("^[0-9]+(\\.[0-9]+)+$"))
      | .tag_name as $ver
      | ((.assets // [])
          | map(select(.name == ("QuickOutline-" + $ver + "-macos.dmg"))
            | .browser_download_url)
          | .[0] // empty) as $url
      | select($url != null and $url != "")
      | $ver + "\t" + $url
    )
  | .[0] // empty
')

if [[ -z "${selected:-}" ]]; then
  echo "::notice::No installable stable GitHub release found; leaving ${CURRENT_VERSION} unchanged."
  echo "update_needed=false" >> "$GITHUB_OUTPUT"
  exit 0
fi

TAG="${selected%%$'\t'*}"
URL="${selected#*$'\t'}"

echo "Latest stable tag: $TAG"

if [[ "$TAG" == "$CURRENT_VERSION" ]]; then
  echo "::notice::Already at latest stable version: $CURRENT_VERSION"
  echo "update_needed=false" >> "$GITHUB_OUTPUT"
  exit 0
fi

# Selected tag is the newest *installable* stable release. If the
# current version lost its DMG, that can be an older tag — do not
# commit a downgrade.
if [[ "$(printf '%s\n' "$CURRENT_VERSION" "$TAG" | sort -V | tail -n1)" != "$TAG" ]]; then
  echo "::notice::Newest installable stable tag ${TAG} is not newer than ${CURRENT_VERSION}; leaving unchanged."
  echo "update_needed=false" >> "$GITHUB_OUTPUT"
  exit 0
fi

echo "::notice::New version available: $TAG"

{
  echo "new_version=$TAG"
  echo "old_version=$CURRENT_VERSION"
  echo "download_url=$URL"
  echo "update_needed=true"
} >> "$GITHUB_OUTPUT"
