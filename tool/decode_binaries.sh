#!/usr/bin/env bash
set -euo pipefail
find . -name '*.b64' -print0 | while IFS= read -r -d '' f; do base64 -d "$f" > "${f%.b64}"; done
echo "decoded $(find . -name '*.b64' | wc -l) binary files"
