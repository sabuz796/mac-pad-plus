#!/bin/bash
set -euo pipefail

RUN=0
INSTALL=0
for arg in "$@"; do
    case "$arg" in
        --run) RUN=1 ;;
        --install) INSTALL=1 ;;
        *) echo "Unknown option: $arg" >&2; exit 1 ;;
    esac
done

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
# Sparkle (updates) ships as a framework next to the binary.
mkdir -p "$APP/Contents/Frameworks"
ditto "$BIN_DIR/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework"
install_name_tool -add_rpath "@executable_path/../Frameworks" "$APP/Contents/MacOS/MacPadPlus"
# Debug notes name the folder the app was built in; they must not ship.
strip -S -x "$APP/Contents/MacOS/MacPadPlus"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
# Sparkle compares build numbers, so each commit gets a higher one by itself.
# A copy without git history keeps the number in Resources/Info.plist.
if BUILD_NUMBER="$(git -C "$ROOT" rev-list --count HEAD 2>/dev/null)"; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"
fi

if [ -f "$ROOT/Resources/AppIcon.icns" ]; then
    cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

# Ad hoc by default: there is no Apple Developer ID. macOS knows an ad-hoc app
# only by its code hash, which changes on every build, so Accessibility must be
# granted again after each build or update. CODESIGN_IDENTITY picks a
# certificate instead; "MacPad Dev" keeps the grant across local builds.
IDENTITY="${CODESIGN_IDENTITY:-}"

# Every identity gets the hardened runtime: without it, any app running as
# this user could load its own code into MacPad+ through DYLD_* variables and
# act with MacPad+'s Accessibility grant.
sign() {
    case "$IDENTITY" in
        "Developer ID Application"*) codesign --force --options runtime --timestamp --sign "$IDENTITY" "$@" ;;
        "") codesign --force --options runtime --sign - "$@" ;;
        *) codesign --force --options runtime --sign "$IDENTITY" "$@" ;;
    esac
}

if [ -z "$IDENTITY" ]; then
    echo "warning: ad-hoc signed. Accessibility must be granted again after each build. See DEVELOPING.md." >&2
fi

# Inside out: Sparkle's helpers, then the framework, then the app.
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework/Versions/B"
sign "$SPARKLE/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$SPARKLE/XPCServices/Downloader.xpc"
sign "$SPARKLE/Autoupdate"
sign "$SPARKLE/Updater.app"
sign "$APP/Contents/Frameworks/Sparkle.framework"
sign --entitlements "$ROOT/Resources/MacPadPlus.entitlements" "$APP"

echo "Built $APP (signed with: ${IDENTITY:-ad hoc})"

if [ "$INSTALL" = 1 ]; then
    INSTALLED="/Applications/MacPadPlus.app"
    # A graceful quit flushes settings and clears the saved mic state.
    if pgrep -x MacPadPlus >/dev/null; then
        osascript -e 'tell application id "app.macpad.plus" to quit' >/dev/null 2>&1 || true
        for _ in 1 2 3 4 5 6 7 8 9 10; do
            pgrep -x MacPadPlus >/dev/null || break
            sleep 0.5
        done
        pkill -x MacPadPlus 2>/dev/null || true
    fi
    # Copy over the bundle instead of deleting it first: a delete and relaunch
    # of this bundle ID once wedged the menu bar (see HANDOFF).
    ditto "$APP" "$INSTALLED"
    echo "Installed $INSTALLED"
    open "$INSTALLED"
elif [ "$RUN" = 1 ]; then
    open "$APP"
fi
