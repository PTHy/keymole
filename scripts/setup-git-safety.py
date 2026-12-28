#!/usr/bin/env python3
import importlib.util
import os
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
os.chdir(root)
spec = importlib.util.spec_from_file_location("git_safety", root / "scripts/check-secrets.py")
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)
common = Path(checker.git("rev-parse", "--git-common-dir").decode().strip()).resolve()
destination = common / "keymole-hooks"
configured = subprocess.run(["git", "config", "--get", "core.hooksPath"], capture_output=True, text=True)
if configured.returncode == 0 and Path(configured.stdout.strip()).resolve() != destination:
    checker.fail("기존 hooksPath 설정이 있어 자동 교체하지 않았습니다. 기존 훅과 통합해야 합니다.")
if configured.returncode != 0:
    for name in ["pre-commit", "pre-push"]:
        previous = Path(checker.git("rev-parse", "--git-path", "hooks/" + name).decode().strip())
        if previous.exists():
            checker.fail("기존 Git 훅이 있어 자동 교체하지 않았습니다. 기존 훅과 통합해야 합니다.")
checker.scanner(True)
destination.mkdir(parents=True, exist_ok=True)
for name in ["pre-commit", "pre-push"]:
    content = (root / ".githooks" / name).read_bytes()
    target = destination / name
    if target.exists() and target.read_bytes() != content:
        checker.fail("기존 Keymole 훅에 변경이 있어 덮어쓰지 않았습니다.")
    target.write_bytes(content)
    target.chmod(0o755)
result = subprocess.run(["git", "config", "--local", "core.hooksPath", str(destination)], capture_output=True)
if result.returncode:
    checker.fail("Git 훅 경로 설정에 실패했습니다.")
print("저장소의 공통 Git 메타데이터에 커밋·푸시 전 검사를 설정했습니다. 모든 작업 트리에 적용됩니다.")
