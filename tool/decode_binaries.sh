#!/usr/bin/env bash
set -euo pipefail
count=0
while IFS= read -r -d '' f; do
  base64 -d "$f" > "${f%.b64}"
  rm -f "$f"
  count=$((count + 1))
done < <(find . -name '*.b64' -print0)
echo "decoded $count binary files"
