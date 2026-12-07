#!/usr/bin/env bash
set -euo pipefail

if [[ ! -f "$OUTPUT_PATH" ]]; then
  echo "::error::Download failed - file not found: $OUTPUT_PATH"
  exit 1
fi

FILE_SIZE=$(stat -f%z "$OUTPUT_PATH" 2>/dev/null || stat -c%s "$OUTPUT_PATH" 2>/dev/null || echo "0")
if [[ "$FILE_SIZE" -lt "$MIN_SIZE" ]]; then
  echo "::error::Downloaded file is too small (${FILE_SIZE} bytes, expected >= ${MIN_SIZE})"
  exit 1
fi

echo "::notice::File downloaded successfully - ${FILE_SIZE} bytes"

if command -v shasum >/dev/null 2>&1; then
  SHA=$(shasum -a 256 "$OUTPUT_PATH" | awk '{print $1}')
elif command -v sha256sum >/dev/null 2>&1; then
  SHA=$(sha256sum "$OUTPUT_PATH" | awk '{print $1}')
else
  echo "::error::Neither shasum nor sha256sum is available"
  exit 1
fi

if [[ ! "$SHA" =~ ^[0-9a-f]{64}$ ]]; then
  echo "::error::Failed to compute valid SHA256 checksum: $SHA"
  exit 1
fi

if [[ -n "$EXPECTED_SHA256" && "$SHA" != "$EXPECTED_SHA256" ]]; then
  echo "::error::SHA256 mismatch (downloaded $SHA, expected $EXPECTED_SHA256)"
  exit 1
fi

{
  echo "sha256=$SHA"
  echo "file_size=$FILE_SIZE"
} >> "$GITHUB_OUTPUT"
