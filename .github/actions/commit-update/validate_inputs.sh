#!/usr/bin/env bash
set -euo pipefail

# Validate required inputs
if [[ -z "$CASK_NAME" ]]; then
  echo "::error::cask_name is required but empty"
  exit 1
fi

if [[ ! "$CASK_NAME" =~ ^[a-z0-9-]+$ ]]; then
  echo "::error::Invalid cask_name format: $CASK_NAME"
  exit 1
fi

if [[ -z "$NEW_VERSION" ]]; then
  echo "::error::new_version is required but empty"
  exit 1
fi

if [[ ! "$NEW_VERSION" =~ ^[0-9A-Za-z][0-9A-Za-z.,_-]*$ ]]; then
  echo "::error::Invalid new_version format: $NEW_VERSION"
  exit 1
fi

if [[ -z "$OLD_VERSION" ]]; then
  echo "::error::old_version is required but empty"
  exit 1
fi

if [[ ! "$OLD_VERSION" =~ ^[0-9A-Za-z][0-9A-Za-z.,_-]*$ ]]; then
  echo "::error::Invalid old_version format: $OLD_VERSION"
  exit 1
fi

if [[ -n "$DISPLAY_VERSION" && ! "$DISPLAY_VERSION" =~ ^[0-9A-Za-z][0-9A-Za-z.,_-]*$ ]]; then
  echo "::error::Invalid new_version_display format: $DISPLAY_VERSION"
  exit 1
fi

if [[ -z "$DOWNLOAD_URL" ]]; then
  echo "::error::download_url is required but empty"
  exit 1
fi

if [[ ! "$DOWNLOAD_URL" =~ ^https://[^[:space:]]+$ ]]; then
  echo "::error::Invalid download_url format: $DOWNLOAD_URL"
  exit 1
fi

if [[ -n "$NEW_SHA256" && ( -n "$NEW_SHA256_ARM" || -n "$NEW_SHA256_INTEL" ) ]]; then
  echo "::error::Choose universal or architecture-specific checksums"
  exit 1
fi

# Validate at least one SHA256 is provided
if [[ -z "$NEW_SHA256" ]] && [[ -z "$NEW_SHA256_INTEL" ]] && [[ -z "$NEW_SHA256_ARM" ]]; then
  echo "::error::At least one SHA256 checksum (new_sha256, new_sha256_intel, or new_sha256_arm) must be provided"
  exit 1
fi

# If using arch-specific SHA256, both must be provided
if [[ -n "$NEW_SHA256_INTEL" ]] && [[ -z "$NEW_SHA256_ARM" ]]; then
  echo "::error::new_sha256_arm is required when new_sha256_intel is provided"
  exit 1
fi

if [[ -n "$NEW_SHA256_ARM" ]] && [[ -z "$NEW_SHA256_INTEL" ]]; then
  echo "::error::new_sha256_intel is required when new_sha256_arm is provided"
  exit 1
fi

if [[ -n "$NEW_SHA256" && "$NEW_SHA256" != "no_check" && ! "$NEW_SHA256" =~ ^[0-9a-f]{64}$ ]]; then
  echo "::error::Invalid new_sha256 format: $NEW_SHA256"
  exit 1
fi

if [[ -n "$NEW_SHA256_ARM" && ! "$NEW_SHA256_ARM" =~ ^[0-9a-f]{64}$ ]]; then
  echo "::error::Invalid new_sha256_arm format: $NEW_SHA256_ARM"
  exit 1
fi

if [[ -n "$NEW_SHA256_INTEL" && ! "$NEW_SHA256_INTEL" =~ ^[0-9a-f]{64}$ ]]; then
  echo "::error::Invalid new_sha256_intel format: $NEW_SHA256_INTEL"
  exit 1
fi

# Validate cask file exists
if [[ ! -f "Casks/$CASK_NAME.rb" ]]; then
  echo "::error::Cask file Casks/$CASK_NAME.rb not found"
  exit 1
fi

echo "::notice::All inputs validated successfully"
