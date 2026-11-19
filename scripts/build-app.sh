#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

swift build -c release --product Keymole
BIN="$(swift build -c release --show-bin-path)/Keymole"

APP="$ROOT/build/Keymole.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Keymole"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/Keymole.icns" "$ROOT/Resources/Keymole.png" "$APP/Contents/Resources/"
if [ -n "${KEYMOLE_SIGN_IDENTITY:-}" ]; then
    codesign --force --sign "$KEYMOLE_SIGN_IDENTITY" --options runtime --timestamp "$APP"
else
    codesign --force --sign - --options runtime "$APP"
fi

echo "$APP"
