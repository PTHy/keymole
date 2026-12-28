#!/usr/bin/env python3
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import platform
import re
import subprocess
import sys
import tarfile
import tempfile
from urllib.request import urlopen

VERSION = "8.30.1"
CHECKSUMS = {
    ("Darwin", "arm64"): ("darwin_arm64", "b40ab0ae55c505963e365f271a8d3846efbc170aa17f2607f13df610a9aeb6a5"),
    ("Darwin", "x86_64"): ("darwin_x64", "dfe101a4db2255fc85120ac7f3d25e4342c3c20cf749f2c20a18081af1952709"),
    ("Linux", "aarch64"): ("linux_arm64", "e4a487ee7ccd7d3a7f7ec08657610aa3606637dab924210b3aee62570fb4b080"),
    ("Linux", "x86_64"): ("linux_x64", "551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb"),
}
PRIVATE_SUFFIXES = {".p8", ".p12", ".pfx", ".key", ".pem", ".cer", ".csr", ".certsigningrequest", ".mobileprovision", ".provisionprofile", ".keychain", ".keychain-db"}
PRIVATE_NAMES = {".npmrc", ".netrc", "credentials.json"}
LOCAL_FOLDERS = {".aws", ".secrets", ".impeccable", ".context", ".claude", ".codex", ".agents", ".agent-browser", ".ego", ".playwright-mcp", ".swiftpm", "__pycache__", ".build", "build", "site-variants", "security-reports"}


def fail(message, code=2):
    print(message, file=sys.stderr)
    raise SystemExit(code)


def git(*args):
    result = subprocess.run(["git", *args], capture_output=True)
    if result.returncode:
        fail("Git 조회에 실패했습니다. 원본 출력은 민감 정보 보호를 위해 표시하지 않습니다.")
    return result.stdout


def private_path(name):
    path = Path(name)
    return (
        path.suffix.lower() in PRIVATE_SUFFIXES
        or path.name in PRIVATE_NAMES
        or path.name.startswith("AuthKey_")
        or (path.name.startswith(".env") and path.name not in {".env.example", ".env.template"})
        or bool(set(path.parts) & LOCAL_FOLDERS)
    )


def scanner(bootstrap):
    target = CHECKSUMS.get((platform.system(), platform.machine()))
    if not target:
        fail("이 플랫폼에는 고정된 Gitleaks 빌드가 없습니다. 검사를 생략하지 않습니다.")
    asset, checksum = target
    common = Path(git("rev-parse", "--git-common-dir").decode().strip()).resolve()
    binary = common / "keymole-tools" / f"gitleaks-{VERSION}-{asset}" / "gitleaks"
    if binary.is_file():
        return binary
    if not bootstrap:
        fail("비밀 정보 검사기가 없습니다. python3 scripts/check-secrets.py --bootstrap --staged 를 먼저 실행하세요.")
    url = f"https://github.com/gitleaks/gitleaks/releases/download/v{VERSION}/gitleaks_{VERSION}_{asset}.tar.gz"
    try:
        data = urlopen(url, timeout=45).read()
        if hashlib.sha256(data).hexdigest() != checksum:
            fail("Gitleaks 다운로드 체크섬이 일치하지 않습니다.")
        with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as archive:
            member = archive.getmember("gitleaks")
            if not member.isfile():
                fail("Gitleaks 배포 파일 형식이 올바르지 않습니다.")
            payload = archive.extractfile(member).read()
        binary.parent.mkdir(parents=True, exist_ok=True)
        temporary = binary.with_suffix(".tmp")
        temporary.write_bytes(payload)
        temporary.chmod(0o755)
        temporary.replace(binary)
    except (OSError, KeyError, tarfile.TarError):
        fail("Gitleaks 준비에 실패했습니다. 검사 없이 진행하지 않습니다.")
    return binary


def scan(binary, args, temporary, label):
    config = Path(temporary) / "scanner.toml"
    config.write_text("[extend]\nuseDefault = true\n")
    environment = {k: v for k, v in os.environ.items() if k not in {"GITLEAKS_CONFIG", "GITLEAKS_CONFIG_TOML"}}
    command = [str(binary), *args, "--config", str(config), "--gitleaks-ignore-path", temporary, "--ignore-gitleaks-allow", "--report-format", "json", "--report-path", "-", "--log-level", "fatal", "--no-banner"]
    result = subprocess.run(command, capture_output=True, env=environment)
    if result.returncode not in {0, 1}:
        fail("비밀 정보 검사 실행에 실패했습니다. 원본 로그는 출력하지 않습니다.")
    try:
        findings = json.loads(result.stdout or b"[]")
    except (ValueError, UnicodeError):
        fail("비밀 정보 검사 결과를 해석하지 못했습니다. 검사를 통과한 것으로 처리하지 않습니다.")
    if not isinstance(findings, list) or not all(isinstance(item, dict) for item in findings):
        fail("비밀 정보 검사 결과 형식이 올바르지 않습니다.")
    if result.returncode == 1 and not findings:
        fail("검사기가 실패했지만 검출 결과가 없습니다. 검사 성공으로 처리하지 않습니다.")
    if findings:
        print(f"{label}: 의심 항목 {len(findings)}개. 값과 원본 문맥은 출력하지 않습니다.", file=sys.stderr)
        for finding in findings:
            name = finding.get("File", "")
            try:
                name = str(Path(name).relative_to(Path(temporary) / "tree"))
            except ValueError:
                pass
            print(json.dumps({"file": name, "line": finding.get("StartLine"), "rule": finding.get("RuleID")}, ensure_ascii=False), file=sys.stderr)
        raise SystemExit(1)
    print(f"{label}: 비밀 정보 패턴 검사를 통과했습니다.")


def index_scan(binary, temporary):
    tree = Path(temporary) / "tree"
    tree.mkdir()
    for entry in git("ls-files", "--stage", "-z").split(b"\0"):
        if not entry:
            continue
        metadata, raw_name = entry.split(b"\t", 1)
        mode, oid, stage = metadata.decode().split()
        name = os.fsdecode(raw_name)
        if stage != "0":
            fail("충돌 중인 인덱스는 비밀 정보 검사를 통과시킬 수 없습니다.")
        if private_path(name):
            fail("Git에서 제외해야 하는 경로가 추적 중입니다: " + json.dumps(name, ensure_ascii=False), 1)
        destination = tree / name
        if not destination.resolve().is_relative_to(tree.resolve()):
            fail("안전하지 않은 Git 경로입니다.")
        if mode == "160000":
            fail("서브모듈은 별도 비밀 정보 검사가 필요합니다.")
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(git("cat-file", "blob", oid))
    scan(binary, ["dir", str(tree)], temporary, "Git 인덱스")


def push_scan(binary, temporary, remote):
    if not re.fullmatch(r"[A-Za-z0-9._-]+", remote):
        fail("원격 이름을 확인할 수 없습니다.")
    for line in sys.stdin:
        fields = line.split()
        if len(fields) != 4:
            fail("푸시 대상 참조를 해석하지 못했습니다.")
        _, local, remote_ref, previous = fields
        if not remote_ref.startswith(("refs/heads/", "refs/tags/")):
            fail("브랜치·태그 외의 로컬 내부 참조는 푸시할 수 없습니다.", 1)
        if not all(re.fullmatch(r"[0-9a-f]{40,64}", value) for value in [local, previous]):
            fail("푸시 커밋 ID 형식이 올바르지 않습니다.")
        if set(local) == {"0"}:
            continue
        if set(previous) == {"0"}:
            published = git("for-each-ref", "--format=%(objectname)", f"refs/remotes/{remote}/").decode().split()
            log_options = " ".join([local, "--not", *published]) if published else local
        else:
            log_options = f"{previous}..{local}"
        for commit in git("rev-list", *log_options.split()).decode().split():
            paths = git("diff-tree", "--root", "-m", "--no-commit-id", "--name-only", "-r", "--diff-filter=ACMRT", "-z", commit)
            for raw_name in paths.split(b"\0"):
                if raw_name and private_path(os.fsdecode(raw_name)):
                    fail("푸시할 이력에 비공개 경로가 포함되어 있습니다: " + json.dumps(os.fsdecode(raw_name), ensure_ascii=False), 1)
        scan(binary, ["git", ".", "--log-opts=" + log_options], temporary, "푸시할 커밋")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bootstrap", action="store_true")
    parser.add_argument("--staged", action="store_true")
    parser.add_argument("--push", metavar="REMOTE")
    options = parser.parse_args()
    os.chdir(Path(__file__).resolve().parents[1])
    binary = scanner(options.bootstrap)
    with tempfile.TemporaryDirectory(prefix="keymole-secret-check-") as temporary:
        index_scan(binary, temporary)
        if options.push:
            push_scan(binary, temporary, options.push)


if __name__ == "__main__":
    main()
