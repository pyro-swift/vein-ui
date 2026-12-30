#!/usr/bin/env python3
"""Apply one exact, opt-in Blood 0.0.27 profile to a disposable archive."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

PATCHES = Path(__file__).resolve().parents[1] / "patches"
LOCK = PATCHES / "blood-v0.0.27-profiles.json"


def sha(data):
    return hashlib.sha256(data).hexdigest()


def ui_digest(ui):
    """SHA-256 of sorted UTF-8 relative paths, NUL and each raw SHA-256 digest."""
    digest = hashlib.sha256()
    if ui.is_symlink() or ui.parent.is_symlink() or not ui.is_dir():
        raise ValueError("expected a disposable pkg/ui directory")
    for path in sorted(ui.rglob("*"), key=lambda p: p.relative_to(ui).as_posix()):
        if path.is_symlink() or path.name == ".git":
            raise ValueError(f"unexpected link or checkout: {path}")
        if path.is_dir():
            continue
        if not path.is_file():
            raise ValueError(f"unexpected archive member: {path}")
        digest.update(path.relative_to(ui).as_posix().encode("utf-8") + b"\0")
        digest.update(hashlib.sha256(path.read_bytes()).digest())
    return digest.hexdigest()


def apply(root, data):
    subprocess.run(["git", "apply", "--whitespace=nowarn", "-"], cwd=root, input=data, check=True)


def stage(root, profile, start):
    for key in list(os.environ):
        if key.startswith("GIT_"):
            del os.environ[key]
    if any((d / ".git").exists() for d in (root, *root.parents)):
        raise ValueError("refusing to stage in a Git checkout")
    lock = json.loads(LOCK.read_bytes())
    profiles = lock["profiles"]
    chain = []
    current = profile
    while current != start:
        if current not in profiles or current in chain or "base" not in profiles[current]:
            raise ValueError(f"cannot stage {profile} from {start}")
        chain.append(current)
        current = profiles[current]["base"]
    if not chain:
        raise ValueError("requested profile is already staged")
    source = root / "pkg/ui"
    before = profiles[start]["sha256"]
    if ui_digest(source) != before:
        raise ValueError(f"{start} UI mismatch")
    # Work on a private copy. No partial profile can replace the caller's tree.
    with tempfile.TemporaryDirectory(dir=root) as tmp:
        work = Path(tmp)
        staged = work / "pkg/ui"
        shutil.copytree(source, staged)
        for name in reversed(chain):
            for patch in profiles[name]["patches"]:
                filename = f"blood-v0.0.26-{patch}.patch"
                data = (PATCHES / filename).read_bytes()
                if patch in lock["rebases"]:
                    (work / filename).write_bytes(data)
                    apply(work, (PATCHES / f"blood-v0.0.27-{patch}.rebase.patch").read_bytes())
                    data = (work / filename).read_bytes()
                if sha(data) != lock["patches"][patch]:
                    raise ValueError(f"{patch} patch mismatch")
                apply(work, data)
            after = ui_digest(staged)
            if after != profiles[name]["sha256"]:
                raise ValueError(f"{name} postimage mismatch")
        if ui_digest(source) != before:
            raise ValueError("input changed while staging")
        original = work / "original"
        source.rename(original)
        try:
            staged.rename(source)
        except OSError:
            original.rename(source)
            raise
    print(f"Blood 0.0.27 profile={profile} ui_sha256={after} manifest_sha256={sha(LOCK.read_bytes())}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("workspace", type=Path)
    profiles = json.loads(LOCK.read_bytes())["profiles"]
    parser.add_argument("profile", choices=sorted(k for k, v in profiles.items() if "base" in v))
    parser.add_argument("--from", dest="start", choices=sorted(profiles), default="stock", help="exact predecessor profile")
    args = parser.parse_args()
    try:
        stage(args.workspace.resolve(strict=True), args.profile, args.start)
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f"Stage refused: {exc}\n")
