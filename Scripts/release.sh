#!/bin/bash
# Builds a release zip and the Sparkle update feed for it.
# Upload both files to a GitHub release tagged v<version>.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/.build/MacPadPlus.app"
TOOLS="$ROOT/.build/artifacts/sparkle/Sparkle/bin"
VERSION="$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$ROOT/Resources/Info.plist")"
OUT="$ROOT/release/v$VERSION"

# Always the same certificate: macOS knows the app by it, so users keep their
# Accessibility grant across updates. A new one costs every user that grant.
# macOS asks for the key once per signed part; choose Allow, not Always Allow.
CODESIGN_IDENTITY="MacPad+ Release" "$ROOT/Scripts/build.sh"

# Without the hardened runtime, other apps can load code into MacPad+ and use
# its Accessibility grant. Sparkle's helpers need it too.
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework/Versions/B"
for part in "$APP" "$SPARKLE/Autoupdate" "$SPARKLE/Updater.app" \
    "$SPARKLE/XPCServices/Installer.xpc" "$SPARKLE/XPCServices/Downloader.xpc"; do
    # Not grep -q: it stops reading at the match, which kills codesign, and
    # pipefail then reports a good signature as bad.
    if ! codesign -dv "$part" 2>&1 | grep "flags=.*runtime" >/dev/null; then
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

# Nothing from your home folder or the project folder may ship.
if grep -rqF -e "$HOME" -e "$ROOT" "$APP" "$OUT/appcast.xml"; then
    echo "error: a home or project folder path is inside the release. Nothing to upload." >&2
    exit 1
fi

# A disk image for people who download by hand: the app and an Applications
# shortcut to drag it onto. Made after generate_appcast, which would otherwise
# list it as a second update. The fixed name keeps the README's
# releases/latest/download/MacPadPlus.dmg link working for every version.
STAGE="$ROOT/.build/dmg"
rm -rf "$STAGE"
mkdir -p "$STAGE"
ditto "$APP" "$STAGE/MacPadPlus.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "MacPad+" -srcfolder "$STAGE" -format UDZO -ov "$OUT/MacPadPlus.dmg" >/dev/null

echo "Ready. Upload to a GitHub release tagged v$VERSION:"
echo "  $OUT/MacPadPlus.dmg"
echo "  $ZIP"
echo "  $OUT/appcast.xml"
