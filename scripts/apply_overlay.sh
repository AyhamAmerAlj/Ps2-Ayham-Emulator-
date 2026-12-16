#!/usr/bin/env bash
# Usage: scripts/apply_overlay.sh <path-to-Play!-checkout>
# Copies the Ayham PS2 front-end into a Play! source tree and makes Play!'s iOS CMake build it
# instead of Play!'s own UIKit front-end (Source/ui_ios, which is still used for its renderer glue).
set -euo pipefail
PLAY_DIR="${1:?path to Play! checkout required}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"

rm -rf "$PLAY_DIR/Source/ui_ayham"
cp -R "$HERE/overlay/Source/ui_ayham" "$PLAY_DIR/Source/ui_ayham"

CMAKE="$PLAY_DIR/CMakeLists.txt"
if grep -q 'add_subdirectory(Source/ui_ayham/)' "$CMAKE"; then
  echo "already patched"
elif grep -q 'add_subdirectory(Source/ui_ios/)' "$CMAKE"; then
  sed -i.bak 's#add_subdirectory(Source/ui_ios/)#add_subdirectory(Source/ui_ayham/)#' "$CMAKE"
  rm -f "$CMAKE.bak"
else
  echo "::error::Play! CMakeLists.txt no longer contains add_subdirectory(Source/ui_ios/); the pinned PLAY_REF needs updating the patch." >&2
  exit 1
fi
grep -n 'ui_ayham' "$CMAKE"
