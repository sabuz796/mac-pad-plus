#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT/.build"
APP="$BUILD_DIR/MacPadPlus.app"
TMP="$BUILD_DIR/tmp"
CACHE="$BUILD_DIR/modulecache"

mkdir -p "$TMP" "$CACHE"
export TMPDIR="$TMP"
export CLANG_MODULE_CACHE_PATH="$CACHE"

cd "$ROOT"
swift build -c release --disable-sandbox --arch arm64 --arch x86_64

BIN_DIR="$(swift build -c release --disable-sandbox --arch arm64 --arch x86_64 --show-bin-path)"
BIN="$BIN_DIR/MacPadPlus"

if [ ! -f "$BIN" ]; then
    echo "Build product not found at $BIN" >&2
    exit 1
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/MacPadPlus"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"

if [ -f "$ROOT/Resources/AppIcon.icns" ]; then
    cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

if [ -n "${CODESIGN_IDENTITY:-}" ]; then
    codesign --force --options runtime --timestamp --sign "$CODESIGN_IDENTITY" "$APP"
else
    codesign --force --sign - "$APP"
fi

echo "Built $APP"

if [ "${1:-}" = "--run" ]; then
    open "$APP"
fi
