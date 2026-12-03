#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

BUILD_TMP="$(mktemp -d "${TMPDIR:-/tmp}/keymole-universal.XXXXXX")"
trap 'rm -rf "$BUILD_TMP"' EXIT
for ARCH in arm64 x86_64; do
    SCRATCH="$BUILD_TMP/$ARCH"
    swift build -c release --product Keymole --triple "$ARCH-apple-macosx14.0" --scratch-path "$SCRATCH"
    BIN="$(swift build -c release --triple "$ARCH-apple-macosx14.0" --scratch-path "$SCRATCH" --show-bin-path)/Keymole"
    cp "$BIN" "$BUILD_TMP/Keymole-$ARCH"
    rm -rf "$SCRATCH"
done

APP="$ROOT/build/Keymole.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create "$BUILD_TMP/Keymole-arm64" "$BUILD_TMP/Keymole-x86_64" -output "$APP/Contents/MacOS/Keymole"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/Keymole.icns" "$ROOT/Resources/Keymole.png" "$APP/Contents/Resources/"
if [ -n "${KEYMOLE_SIGN_IDENTITY:-}" ]; then
    codesign --force --sign "$KEYMOLE_SIGN_IDENTITY" --options runtime --timestamp "$APP"
else
    codesign --force --sign - --options runtime "$APP"
fi

echo "$APP"
