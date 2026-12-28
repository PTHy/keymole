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

LANGUAGE="$(defaults read com.eoadal.keymole appLanguage 2>/dev/null || true)"
case "$LANGUAGE" in
    ko|en|ja|zh-Hans) ;;
    *) LANGUAGE="$(defaults read -g AppleLanguages 2>/dev/null | sed -n '2s/[^A-Za-z]*\([A-Za-z]*\).*/\1/p' || true)" ;;
esac

L() {
    case "$LANGUAGE" in
        ko) printf '%s\n' "$1" ;;
        ja) printf '%s\n' "$3" ;;
        zh*) printf '%s\n' "$4" ;;
        *) printf '%s\n' "$2" ;;
    esac
}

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

"$DEST/Keymole.app/Contents/MacOS/Keymole" install-skill || L \
    "LLM 스킬은 설치하지 않았습니다. 앱 설정의 \"LLM 연동\"에서 다시 시도할 수 있습니다." \
    "The LLM skill was not installed. You can try again under \"LLM integration\" in the app's settings." \
    "LLM スキルはインストールされませんでした。アプリ設定の「LLM 連携」から再試行できます。" \
    "未安装 LLM 技能。可在应用设置的“LLM 集成”中重试。"

L "설치 완료: $DEST/Keymole.app" "Installed: $DEST/Keymole.app" "インストール完了: $DEST/Keymole.app" "安装完成：$DEST/Keymole.app"
echo "CLI: $BIN_DIR/keymole"
case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *)
        L "PATH에 $BIN_DIR 가 없습니다. 셸 설정에 다음을 추가하세요:" \
            "$BIN_DIR is not in your PATH. Add this to your shell configuration:" \
            "PATH に $BIN_DIR がありません。シェルの設定に次を追加してください:" \
            "PATH 中没有 ${BIN_DIR}。请在 shell 配置中添加："
        echo 'export PATH="$HOME/.local/bin:$PATH"'
        ;;
esac
open "$DEST/Keymole.app"
if [ -d "$DEST/Keyhole.app" ] && [ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$DEST/Keyhole.app/Contents/Info.plist" 2>/dev/null)" = "local.keyhole.Keyhole" ]; then
    LEGACY_BACKUP="$(mktemp -d "$ROOT/build/legacy-app.XXXXXX")"
    mv "$DEST/Keyhole.app" "$LEGACY_BACKUP/Keyhole.app"
    L "이전 앱 백업: $LEGACY_BACKUP/Keyhole.app" "Previous app backed up: $LEGACY_BACKUP/Keyhole.app" "以前のアプリのバックアップ: $LEGACY_BACKUP/Keyhole.app" "旧版应用备份：$LEGACY_BACKUP/Keyhole.app"
fi
