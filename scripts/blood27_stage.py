"""Whole-package checks for disposable Blood 0.0.27 profiles."""
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import shutil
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


def read_manifest():
    data = LOCK.read_bytes()
    return json.loads(data), sha(data)


@contextmanager
def stage_ui(root, start, profile, lock, manifest_sha):
    """Publish the private UI copy only after checking both complete trees."""
    for key in list(os.environ):
        if key.startswith("GIT_"):
            del os.environ[key]
    source = root / "pkg/ui"
    if any(os.path.lexists(d / ".git") for d in source.parents):
        raise ValueError("refusing to stage in a Git checkout")
    profiles = lock["profiles"]
    before = profiles[start]["sha256"]
    if ui_digest(source) != before:
        raise ValueError(f"{start} UI mismatch")
    # Work on a private copy. No partial profile can replace the caller's tree.
    with tempfile.TemporaryDirectory(dir=root) as tmp:
        work = Path(tmp)
        staged = work / "pkg/ui"
        shutil.copytree(source, staged)
        yield work
        after = ui_digest(staged)
        if after != profiles[profile]["sha256"]:
            raise ValueError(f"{profile} postimage mismatch")
        if ui_digest(source) != before:
            raise ValueError("input changed while staging")
        original = work / "original"
        source.rename(original)
        try:
            staged.rename(source)
        except OSError:
            original.rename(source)
            raise
    print(f"Blood 0.0.27 profile={profile} ui_sha256={after} manifest_sha256={manifest_sha}")
