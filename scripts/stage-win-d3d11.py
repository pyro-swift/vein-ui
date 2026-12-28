#!/usr/bin/env python3
"""Explicit, diagnostic-only D3D11 overlay on the already checked ordinary .22 Windows stage."""
import argparse
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import shutil
import subprocess
import tarfile

STEM = Path(__file__).resolve().parents[1] / "patches/blood-v0.0.22-win-d3d11"


def manifest(suffix):
    rows = {}
    for line in Path(str(STEM) + suffix).read_text().splitlines():
        digest, name = line.split(maxsplit=1)
        path = PurePosixPath(name)
        if path.is_absolute() or ".." in path.parts or name in rows:
            raise ValueError(f"unsafe manifest path: {name}")
        rows[name] = digest
    return rows


def digest(data):
    return hashlib.sha256(data).hexdigest()


def check(root, rows):
    for name, expected in rows.items():
        path = root / name
        if path.is_symlink() or not path.resolve().is_relative_to(root) or digest(path.read_bytes()) != expected:
            raise ValueError(f"SHA256 mismatch: {name}")


def renderer_bytes(repo):
    pin = json.loads(Path(str(STEM) + ".lock.json").read_text())
    revision = pin["commit"] + ":pkg/ui/native"
    git = ["git", "--no-replace-objects", "-C", str(repo)]
    tree = subprocess.check_output(git + ["rev-parse", revision], text=True).strip()
    if tree != pin["native_tree"]:
        raise ValueError("D3D11 renderer tree mismatch")
    # Never trust mutable checkout bytes or execute the upstream build scripts.
    archive = subprocess.check_output(git + ["archive", "--format=tar", revision])
    expected = manifest(".renderer.sha256")
    files = {}
    with tarfile.open(fileobj=io.BytesIO(archive), mode="r:") as tar:
        for member in tar:
            name = "pkg/ui/native/" + member.name
            if not member.isfile() or name not in expected or name in files or member.size > 4 * 1024 * 1024:
                raise ValueError(f"unexpected renderer archive member: {member.name}")
            data = tar.extractfile(member).read()
            if digest(data) != expected[name]:
                raise ValueError(f"D3D11 renderer SHA256 mismatch: {name}")
            files[name] = data
    if files.keys() != expected.keys():
        raise ValueError("incomplete renderer archive")
    return files


def outside_git(path):
    result = subprocess.run(["git", "-C", str(path), "rev-parse", "--is-inside-work-tree"],
                            capture_output=True, text=True)
    if result.returncode == 0 and result.stdout.strip() == "true":
        raise ValueError("staging directory cannot be inside a Git worktree")


def stage(workspace, renderer_repo):
    root = workspace.resolve()
    outside_git(root)
    native = root / "pkg/ui/native"
    if native.exists() or native.is_symlink():
        raise ValueError("require a fresh canonical Windows workspace without a native overlay")
    check(root, manifest(".canonical.sha256"))
    files = renderer_bytes(renderer_repo)
    package = root / "pkg/ui/package.blood"
    original_manifest = package.read_bytes()
    patch = str(STEM) + ".patch"
    native.mkdir()
    try:
        for name, data in files.items():
            (root / name).write_bytes(data)
        check(root, manifest(".renderer.sha256"))
        subprocess.run(["git", "apply", "--check", patch], cwd=root, check=True)
        subprocess.run(["git", "apply", patch], cwd=root, check=True)
        check(root, manifest(".after.sha256"))
    except Exception:
        # The adapter edits only the package manifest and new renderer directory.
        # Leave the original ordinary Windows stage intact on refusal.
        package.write_bytes(original_manifest)
        shutil.rmtree(native)
        raise
    print("Staged explicit experimental D3D11 ordinary renderer; strict GPU-custody profile unavailable.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("workspace", type=Path)
    parser.add_argument("renderer_repo", type=Path, help="local Git repository containing the exact pinned public renderer commit")
    args = parser.parse_args()
    stage(args.workspace, args.renderer_repo)
