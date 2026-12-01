#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [ -n "${KEYMOLE_APP_DIR:-}" ]; then
    DEST="$KEYMOLE_APP_DIR"
elif [ -w /Applications ]; then
    DEST="/Applications"
else
    DEST="$HOME/Applications"
fi
BIN_DIR="$HOME/.local/bin"

"$ROOT/scripts/build-app.sh"

mkdir -p "$DEST" "$BIN_DIR"
osascript -e 'quit app "Keymole"' >/dev/null 2>&1 || true
osascript -e 'quit app "Keyhole"' >/dev/null 2>&1 || true
rm -rf "$DEST/Keymole.app"
cp -R "$ROOT/build/Keymole.app" "$DEST/Keymole.app"
ln -sf "$DEST/Keymole.app/Contents/MacOS/Keymole" "$BIN_DIR/keymole"
if [ -L "$BIN_DIR/keyhole" ]; then
    ln -sf "$DEST/Keymole.app/Contents/MacOS/Keymole" "$BIN_DIR/keyhole"
fi

"$DEST/Keymole.app/Contents/MacOS/Keymole" install-skill || echo "LLM 스킬은 설치하지 않았습니다. 앱 설정의 \"LLM 연동\"에서 다시 시도할 수 있습니다."

echo "설치 완료: $DEST/Keymole.app"
echo "CLI: $BIN_DIR/keymole"
case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *) echo "PATH에 $BIN_DIR 가 없습니다. 셸 설정에 다음을 추가하세요: export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
esac
open "$DEST/Keymole.app"
if [ -d "$DEST/Keyhole.app" ] && [ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$DEST/Keyhole.app/Contents/Info.plist" 2>/dev/null)" = "local.keyhole.Keyhole" ]; then
    LEGACY_BACKUP="$(mktemp -d "$ROOT/build/legacy-app.XXXXXX")"
    mv "$DEST/Keyhole.app" "$LEGACY_BACKUP/Keyhole.app"
    echo "이전 앱 백업: $LEGACY_BACKUP/Keyhole.app"
fi
