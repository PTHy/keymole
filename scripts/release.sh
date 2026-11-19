#!/bin/bash
set -euo pipefail

: "${KEYMOLE_SIGN_IDENTITY:?Developer ID Application 인증서 이름을 지정하세요}"
: "${KEYMOLE_NOTARY_PROFILE:?notarytool store-credentials로 저장한 프로필 이름을 지정하세요}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/build/Keymole.app"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$ROOT/Resources/Info.plist")"
ARCHIVE="$ROOT/build/Keymole-$VERSION.zip"

"$ROOT/scripts/test.sh"
"$ROOT/scripts/build-app.sh"

ditto -c -k --keepParent "$APP" "$ARCHIVE"
xcrun notarytool submit "$ARCHIVE" --keychain-profile "$KEYMOLE_NOTARY_PROFILE" --wait
xcrun stapler staple "$APP"
rm "$ARCHIVE"
ditto -c -k --keepParent "$APP" "$ARCHIVE"

spctl --assess --type execute --verbose "$APP"
"$ROOT/scripts/build-dmg.sh" --skip-build
echo "$ARCHIVE"
