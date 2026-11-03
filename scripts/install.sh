#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$HOME/Applications"

if ! command -v envchain >/dev/null 2>&1; then
    echo "envchain이 설치되어 있지 않습니다: brew install envchain" >&2
fi

"$ROOT/scripts/build-app.sh"

mkdir -p "$DEST"
osascript -e 'quit app "Keyhole"' >/dev/null 2>&1 || true
rm -rf "$DEST/Keyhole.app"
cp -R "$ROOT/build/Keyhole.app" "$DEST/Keyhole.app"

echo "설치 완료: $DEST/Keyhole.app"
open "$DEST/Keyhole.app"
