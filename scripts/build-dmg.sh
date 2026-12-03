#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
case "${1:-}" in
    "") "$ROOT/scripts/build-app.sh" ;;
    --skip-build) ;;
    *) echo "usage: $0 [--skip-build]" >&2; exit 1 ;;
esac

APP="$ROOT/build/Keymole.app"
codesign --verify --deep --strict "$APP"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")"
ARCH="$(lipo -archs "$APP/Contents/MacOS/Keymole" | tr ' ' '-')"
DMG="$ROOT/build/Keymole-$VERSION-$ARCH.dmg"
STAGING="$(mktemp -d "$ROOT/build/dmg.XXXXXX")"
trap 'rm -rf "$STAGING"' EXIT

ditto "$APP" "$STAGING/Keymole.app"
ln -s /Applications "$STAGING/Applications"
hdiutil create -volname Keymole -srcfolder "$STAGING" -format UDZO -ov "$DMG"
if [ -n "${KEYMOLE_SIGN_IDENTITY:-}" ]; then
    codesign --force --sign "$KEYMOLE_SIGN_IDENTITY" --timestamp "$DMG"
fi
hdiutil verify "$DMG"
cp "$DMG" "$ROOT/build/Keymole.dmg"
echo "$DMG"
echo "$ROOT/build/Keymole.dmg"
