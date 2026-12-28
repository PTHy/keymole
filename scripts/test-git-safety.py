#!/usr/bin/env python3
import importlib.util
import os
from pathlib import Path
import secrets
import shutil
import string
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT)
spec = importlib.util.spec_from_file_location("git_safety", ROOT / "scripts/check-secrets.py")
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)
binary = checker.scanner(False)


def run(root, args, **kwargs):
    result = subprocess.run(args, cwd=root, capture_output=True, **kwargs)
    return result


def commit(root, message):
    result = run(root, ["git", "-c", "core.hooksPath=/dev/null", "-c", "commit.gpgsign=false", "commit", "-qm", message])
    assert result.returncode == 0
    return run(root, ["git", "rev-parse", "HEAD"]).stdout.decode().strip()


with tempfile.TemporaryDirectory(prefix="keymole-git-safety-test-") as temporary:
    root = Path(temporary)
    assert run(root, ["git", "init", "-q"]).returncode == 0
    run(root, ["git", "config", "user.name", "Keymole safety test"])
    run(root, ["git", "config", "user.email", "safety-test@example.invalid"])
    (root / "scripts").mkdir()
    shutil.copyfile(ROOT / "scripts/check-secrets.py", root / "scripts/check-secrets.py")
    tool = root / ".git/keymole-tools" / binary.parent.name / "gitleaks"
    tool.parent.mkdir(parents=True)
    shutil.copyfile(binary, tool)
    tool.chmod(0o755)
    (root / "README.md").write_text("Disposable test repository.\n")
    run(root, ["git", "add", "."])
    clean = run(root, ["python3", "scripts/check-secrets.py", "--staged"])
    assert clean.returncode == 0, "normal index must pass"
    base = commit(root, "clean fixture")
    token = "ghp_" + "".join(secrets.choice(string.ascii_letters + string.digits) for _ in range(36))
    (root / "fixture.txt").write_text("access_token=" + token + "\n")
    run(root, ["git", "add", "fixture.txt"])
    blocked = run(root, ["python3", "scripts/check-secrets.py", "--staged"])
    assert blocked.returncode == 1, "provider-shaped disposable fixture must be blocked"
    assert token.encode() not in blocked.stdout + blocked.stderr, "findings must never print values"
    leaked = commit(root, "synthetic token fixture")
    run(root, ["git", "rm", "-q", "fixture.txt"])
    cleaned = commit(root, "remove fixture")
    push_input = f"refs/heads/test {cleaned} refs/heads/test {base}\n"
    push = run(root, ["python3", "scripts/check-secrets.py", "--push", "origin"], input=push_input.encode())
    assert push.returncode == 1, "an intermediate commit must still block the push"
    assert token.encode() not in push.stdout + push.stderr, "push findings must not expose values"
    internal_ref = f"refs/heads/test {cleaned} refs/orca/checkpoints/test {base}\n"
    internal = run(root, ["python3", "scripts/check-secrets.py", "--push", "origin"], input=internal_ref.encode())
    assert internal.returncode == 1, "private Git references must not be published"
    (root / ".context").mkdir()
    (root / ".context/private.txt").write_text("Disposable local work note.\n")
    run(root, ["git", "add", ".context/private.txt"])
    commit(root, "private path fixture")
    run(root, ["git", "rm", "-q", ".context/private.txt"])
    without_private = commit(root, "remove private path")
    private_input = f"refs/heads/test {without_private} refs/heads/test {cleaned}\n"
    private = run(root, ["python3", "scripts/check-secrets.py", "--push", "origin"], input=private_input.encode())
    assert private.returncode == 1, "private files in intermediate history must be blocked"
    (root / ".env").write_text("DISPOSABLE_TEST=not-a-real-secret\n")
    run(root, ["git", "add", "-f", ".env"])
    denied_path = run(root, ["python3", "scripts/check-secrets.py", "--staged"])
    assert denied_path.returncode == 1, "force-adding an env file must be blocked"
    run(root, ["git", "rm", "--cached", "-q", ".env"])
    tool.write_text("#!/bin/sh\nprintf '[]'\nexit 1\n")
    tool.chmod(0o755)
    scanner_failure = run(root, ["python3", "scripts/check-secrets.py", "--staged"])
    assert scanner_failure.returncode == 2, "a failed scanner with an empty report must fail closed"
    tool.unlink()
    unavailable = run(root, ["python3", "scripts/check-secrets.py", "--staged"])
    assert unavailable.returncode == 2, "missing scanner must fail closed"
print("Git safety: clean index, disposable secret blocking, no-value output, intermediate commit blocking, private paths and refs, env denial, scanner errors and missing-tool failure passed.")
