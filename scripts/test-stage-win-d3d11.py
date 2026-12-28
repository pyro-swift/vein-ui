#!/usr/bin/env python3
"""Test the exact stage against checked local inputs; no compiler, network, or graphics host."""
import argparse
import importlib.util
from pathlib import Path
import subprocess
import tempfile

spec = importlib.util.spec_from_file_location("d3d11_stage", Path(__file__).with_name("stage-win-d3d11.py"))
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


def expect_refusal(action):
    try:
        action()
    except (ValueError, subprocess.CalledProcessError):
        return
    raise AssertionError("unsafe stage was accepted")


def run(canonical, renderer, version):
    stem = mod.stem_for(version)
    canonical = canonical.resolve()
    rows = mod.manifest(".canonical.sha256", stem)
    mod.check(canonical, rows)
    original_manifest = (canonical / "pkg/ui/package.blood").read_bytes()

    def fresh(path):
        path.mkdir()
        for name in rows:
            destination = path / name
            destination.parent.mkdir(parents=True, exist_ok=True)
            destination.write_bytes((canonical / name).read_bytes())
        return path

    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        good = fresh(root / "good")
        mod.stage(good, renderer, stem)
        mod.check(good.resolve(), mod.manifest(".after.sha256", stem))
        # No silent replacement or second overlay.
        expect_refusal(lambda: mod.stage(good, renderer, stem))
        mod.check(good.resolve(), mod.manifest(".after.sha256", stem))

        stale = fresh(root / "stale")
        shell = stale / "pkg/ui/win/shell_win.c"
        shell.write_bytes(shell.read_bytes() + b"\n")
        expect_refusal(lambda: mod.stage(stale, renderer, stem))
        assert not (stale / "pkg/ui/native").exists()
        assert (stale / "pkg/ui/package.blood").read_bytes() == original_manifest

        wrong = fresh(root / "wrong")
        expect_refusal(lambda: mod.stage(wrong, root, stem))
        assert not (wrong / "pkg/ui/native").exists()
        assert (wrong / "pkg/ui/package.blood").read_bytes() == original_manifest

        parent = root / "checkout"
        parent.mkdir()
        subprocess.run(["git", "init", "-q", str(parent)], check=True)
        nested = fresh(parent / "stage")
        expect_refusal(lambda: mod.stage(nested, renderer, stem))
        assert not (nested / "pkg/ui/native").exists()
        assert (nested / "pkg/ui/package.blood").read_bytes() == original_manifest

        # Deliberately fail after applying the patch. Both modified original
        # files must be restored and the imported native tree removed.
        invalid = root / "bad-postimage"
        for suffix in (".canonical.sha256", ".renderer.sha256", ".after.sha256", ".lock.json", ".patch"):
            src = Path(str(stem) + suffix)
            dst = Path(str(invalid) + suffix)
            dst.write_bytes(src.read_bytes())
        post = Path(str(invalid) + ".after.sha256")
        text = post.read_text()
        digest = mod.manifest(".after.sha256", invalid)["pkg/ui/package.blood"]
        post.write_text(text.replace(digest + "  pkg/ui/package.blood", "0" * 64 + "  pkg/ui/package.blood"))
        rollback = fresh(root / "rollback")
        expect_refusal(lambda: mod.stage(rollback, renderer, invalid))
        assert not (rollback / "pkg/ui/native").exists()
        mod.check(rollback.resolve(), rows)

    mod.check(canonical, rows)
    print("PASS exact D3D11 source/postimage; double-stage, stale canonical, wrong renderer and Git worktree refused; rollback and input integrity passed")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("canonical", type=Path)
    p.add_argument("renderer", type=Path)
    p.add_argument("--blood-version", choices=("0.0.22", "0.0.25"), default="0.0.22")
    a = p.parse_args()
    run(a.canonical, a.renderer, a.blood_version)
