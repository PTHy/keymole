import argparse
from pathlib import Path
import re

parser = argparse.ArgumentParser()
parser.add_argument("mode", choices=("source", "dmg"))
mode = parser.parse_args().mode
url = "https://github.com/PTHy/keymole/releases/latest/download/Keymole.dmg"
labels = {
    "index.html": {"source": "Install on Mac", "dmg": "Download for Mac"},
    "ko/index.html": {"source": "Mac에 설치", "dmg": "Mac용 다운로드"},
    "ja/index.html": {"source": "インストール", "dmg": "ダウンロード"},
    "zh/index.html": {"source": "安装到 Mac", "dmg": "下载 Mac 版"},
}
updates = {}
for name, localized in labels.items():
    path = Path(__file__).parent / name
    content, count = re.subn(
        r'(<a\b[^>]*\bdata-install-link\b[^>]*\bhref=")[^"]*(">)[^<]*(</a>)',
        lambda match: match[1] + (url if mode == "dmg" else "#install")
        + match[2] + localized[mode] + match[3],
        path.read_text(),
    )
    if count != 2:
        raise SystemExit(f"{name}: expected 2 install links, found {count}")
    updates[path] = content
for path, content in updates.items():
    path.write_text(content)
