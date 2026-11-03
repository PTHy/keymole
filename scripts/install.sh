#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [ -n "${KEYHOLE_APP_DIR:-}" ]; then
    DEST="$KEYHOLE_APP_DIR"
elif [ -w /Applications ]; then
    DEST="/Applications"
else
    DEST="$HOME/Applications"
fi
BIN_DIR="$HOME/.local/bin"

"$ROOT/scripts/build-app.sh"

mkdir -p "$DEST" "$BIN_DIR"
osascript -e 'quit app "Keyhole"' >/dev/null 2>&1 || true
rm -rf "$DEST/Keyhole.app"
cp -R "$ROOT/build/Keyhole.app" "$DEST/Keyhole.app"
ln -sf "$DEST/Keyhole.app/Contents/MacOS/Keyhole" "$BIN_DIR/keyhole"

echo "설치 완료: $DEST/Keyhole.app"
echo "CLI: $BIN_DIR/keyhole"
case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *) echo "PATH에 $BIN_DIR 가 없습니다. 셸 설정에 다음을 추가하세요: export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
esac
open "$DEST/Keyhole.app"
