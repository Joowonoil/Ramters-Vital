#!/usr/bin/env bash
# Renders the menu bar usage examples with the app's own drawing code.
#
# Optional variables:
#   CODEX_VITALS_MENU_BAR_PREVIEW_LAYOUT  "sheet" draws every layout instead of the README gallery.
#   CODEX_VITALS_MENU_BAR_PREVIEW_PATH    Output file.
#   CODEX_VITALS_MENU_BAR_PREVIEW_SCALE   Pixels per point (default 2).
#   CODEX_VITALS_MENU_BAR_PREVIEW_SYMBOL  Menu bar symbol raw value (default pixelV).

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
if [[ "${CODEX_VITALS_MENU_BAR_PREVIEW_LAYOUT:-}" == "sheet" ]]; then
    OUTPUT="${CODEX_VITALS_MENU_BAR_PREVIEW_PATH:-$ROOT/dist/menu-bar-usage-sheet.png}"
else
    OUTPUT="${CODEX_VITALS_MENU_BAR_PREVIEW_PATH:-$ROOT/docs/menu-bar-usage.png}"
fi

SPARKLE_FRAMEWORK_DIR="$ROOT/.build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64"
swift build -c debug
BIN_DIR="$(swift build -c debug --show-bin-path)"
DYLD_FRAMEWORK_PATH="$SPARKLE_FRAMEWORK_DIR" \
    "$BIN_DIR/CodexVitals" --render-menu-bar-usage-preview
test -f "$OUTPUT"
sips -g pixelWidth -g pixelHeight "$OUTPUT"
