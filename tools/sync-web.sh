#!/usr/bin/env bash
# Build the anatomy-3d bundle and sync it into the Flutter asset tree.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
(cd "$ROOT/anatomy-3d" && npm ci --no-audit --no-fund && npm run build)
rm -rf "$ROOT/mobile/assets/web/anatomy"
mkdir -p "$ROOT/mobile/assets/web/anatomy"
cp -r "$ROOT/anatomy-3d/dist/." "$ROOT/mobile/assets/web/anatomy/"
echo "Synced anatomy-3d/dist → mobile/assets/web/anatomy"
