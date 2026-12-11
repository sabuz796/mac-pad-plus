#!/bin/bash
# Builds a release zip and the Sparkle update feed for it.
# Upload both files to a GitHub release tagged v<version>.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/.build/MacPadPlus.app"
TOOLS="$ROOT/.build/artifacts/sparkle/Sparkle/bin"
VERSION="$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$ROOT/Resources/Info.plist")"
OUT="$ROOT/release/v$VERSION"

"$ROOT/Scripts/build.sh"

# An ad-hoc app gets a new identity each release, so macOS would drop every
# user's Accessibility grant on each update.
if codesign -dvv "$APP" 2>&1 | grep -q "Signature=adhoc"; then
    echo "error: the app is ad-hoc signed. Create the MacPad Dev certificate first (see DEVELOPING.md)." >&2
    exit 1
fi

# Without the hardened runtime, other apps can load code into MacPad+ and use
# its Accessibility grant. Sparkle's helpers need it too.
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework/Versions/B"
for part in "$APP" "$SPARKLE/Autoupdate" "$SPARKLE/Updater.app" \
    "$SPARKLE/XPCServices/Installer.xpc" "$SPARKLE/XPCServices/Downloader.xpc"; do
    if ! codesign -dv "$part" 2>&1 | grep -q "flags=.*runtime"; then
        echo "error: $part is signed without the hardened runtime." >&2
        exit 1
    fi
done

# One version per folder: Sparkle only needs the newest one in the feed.
rm -rf "$OUT"
mkdir -p "$OUT"
ZIP="$OUT/MacPadPlus-$VERSION.zip"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"

# Signs the zip with the private key in your Keychain. The key never leaves it.
"$TOOLS/generate_appcast" \
    --download-url-prefix "https://github.com/sabuz796/mac-pad-plus/releases/download/v$VERSION/" \
    -o "$OUT/appcast.xml" \
    "$OUT"

# Nothing from your home folder may ship.
if grep -rqF "$HOME" "$APP" "$OUT/appcast.xml"; then
    echo "error: your home folder path is inside the release. Nothing to upload." >&2
    exit 1
fi

echo "Ready. Upload to a GitHub release tagged v$VERSION:"
echo "  $ZIP"
echo "  $OUT/appcast.xml"
