#!/usr/bin/env bash
# Run from the OpenWrt source root.
set -euo pipefail

jobs=${1:?provide the download job count}
for attempt in 1 2 3; do
  if make download -j"$jobs"; then
    # Go modules and Cargo caches contain legitimate small files.
    find dl -maxdepth 1 -type f -size -1024c -print -delete
    exit 0
  fi
  if (( attempt < 3 )); then
    echo "::warning::make download failed (attempt $attempt), retrying in 5s"
    sleep 5
  fi
done
echo "::error::make download failed after 3 attempts"
exit 1
