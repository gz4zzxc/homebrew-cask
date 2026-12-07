#!/usr/bin/env bash
set -euo pipefail

CURRENT_VERSION="${CURRENT_VERSION:?CURRENT_VERSION is required}"
GITHUB_OUTPUT="${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"

manifest=$(cat)
if [[ -z "${manifest:-}" ]]; then
  echo "::error::Failed to fetch Longbridge Desktop release manifest."
  exit 1
fi

# Trust only what the vendor manifest declares: version, asset URLs,
# and asset SHA256 checksums. Never reconstruct URLs or blindly
# trust the checksum of whatever was downloaded.
NEW_VERSION=$(printf "%s" "$manifest" | jq -r '.version // empty')
ARM_URL=$(printf "%s" "$manifest" | jq -r '.assets[] | select(.name | endswith("macos-aarch64.dmg")) | .url // empty' | head -n1)
ARM_EXPECTED_SHA=$(printf "%s" "$manifest" | jq -r '.assets[] | select(.name | endswith("macos-aarch64.dmg")) | .sha256 // empty' | head -n1)
INTEL_URL=$(printf "%s" "$manifest" | jq -r '.assets[] | select(.name | endswith("macos-x86_64.dmg")) | .url // empty' | head -n1)
INTEL_EXPECTED_SHA=$(printf "%s" "$manifest" | jq -r '.assets[] | select(.name | endswith("macos-x86_64.dmg")) | .sha256 // empty' | head -n1)
ARM_ASSET_NAME=$(printf "%s" "$manifest" | jq -r '.assets[] | select(.name | endswith("macos-aarch64.dmg")) | .name // empty' | head -n1)
# 1.2.0+ asset names carry a git build hash: longbridge-v<version>-g<sha>-macos-<arch>.dmg
NEW_BUILD=$(printf "%s" "$ARM_ASSET_NAME" | sed -n 's/^longbridge-v.*-g\([0-9a-f]\{7,\}\)-macos-aarch64\.dmg$/\1/p')

if [[ -z "${NEW_VERSION:-}" || ! "$NEW_VERSION" =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
  echo "::error::Failed to parse Longbridge Desktop version."
  exit 1
fi
if [[ ! "${NEW_BUILD:-}" =~ ^[0-9a-f]{7,40}$ ]]; then
  echo "::error::Manifest macOS asset has no -g<sha> build suffix; manual update required."
  echo "::error::manifest arm: $ARM_ASSET_NAME"
  exit 1
fi
if [[ -z "${ARM_URL:-}" || ! "${ARM_EXPECTED_SHA:-}" =~ ^[0-9a-f]{64}$ ]]; then
  echo "::error::Manifest has no usable macos-aarch64.dmg asset (url/sha256)."
  exit 1
fi
if [[ -z "${INTEL_URL:-}" || ! "${INTEL_EXPECTED_SHA:-}" =~ ^[0-9a-f]{64}$ ]]; then
  echo "::error::Manifest has no usable macos-x86_64.dmg asset (url/sha256)."
  exit 1
fi

# Contract guard: the Cask `url` stanza is a fixed template that
# automation never rewrites (commit-update only bumps version/sha256).
# If upstream renames its assets, stop instead of committing a
# version whose Cask URL would 404 on `brew upgrade`.
# The build hash is the second CSV component of the Cask `version`.
# NOTE: keep these two lines in sync with Casks/longbridge-desktop.rb.
EXPECTED_ARM_URL="https://assets.lbkrs.com/github/release/longbridge-desktop/stable/longbridge-v${NEW_VERSION}-g${NEW_BUILD}-macos-aarch64.dmg"
EXPECTED_INTEL_URL="https://assets.lbkrs.com/github/release/longbridge-desktop/stable/longbridge-v${NEW_VERSION}-g${NEW_BUILD}-macos-x86_64.dmg"
if [[ "$ARM_URL" != "$EXPECTED_ARM_URL" || "$INTEL_URL" != "$EXPECTED_INTEL_URL" ]]; then
  echo "::error::Manifest asset URL no longer matches the Cask URL template; manual update required."
  echo "::error::manifest arm:   $ARM_URL"
  echo "::error::manifest intel: $INTEL_URL"
  exit 1
fi

NEW_CASK_VERSION="${NEW_VERSION},g${NEW_BUILD}"
echo "Latest version: $NEW_VERSION (build g$NEW_BUILD)"

if [[ "$NEW_CASK_VERSION" == "$CURRENT_VERSION" ]]; then
  echo "::notice::Already at latest version: $CURRENT_VERSION"
  echo "update_needed=false" >> "$GITHUB_OUTPUT"
  exit 0
fi

echo "::notice::New version available: $NEW_CASK_VERSION"

{
  echo "new_version=$NEW_CASK_VERSION"
  echo "new_version_display=$NEW_VERSION"
  echo "old_version=$CURRENT_VERSION"
  echo "arm_url=$ARM_URL"
  echo "arm_expected_sha=$ARM_EXPECTED_SHA"
  echo "intel_url=$INTEL_URL"
  echo "intel_expected_sha=$INTEL_EXPECTED_SHA"
  echo "update_needed=true"
} >> "$GITHUB_OUTPUT"
