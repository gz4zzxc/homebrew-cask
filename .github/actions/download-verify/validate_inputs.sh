#!/usr/bin/env bash
set -euo pipefail

if [[ ! "$URL" =~ ^https://[^[:space:]]+$ ]]; then
  echo "::error::Invalid download URL: $URL"
  exit 1
fi

if [[ -z "$OUTPUT_PATH" ]]; then
  echo "::error::output_path is required but empty"
  exit 1
fi

if [[ ! "$MIN_SIZE" =~ ^[0-9]+$ ]]; then
  echo "::error::Invalid min_size: $MIN_SIZE"
  exit 1
fi

if [[ -n "$EXPECTED_SHA256" && ! "$EXPECTED_SHA256" =~ ^[0-9a-f]{64}$ ]]; then
  echo "::error::Invalid expected_sha256 format: $EXPECTED_SHA256"
  exit 1
fi
