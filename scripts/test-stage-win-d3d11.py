#!/usr/bin/env python3
"""Test the exact stage against checked local inputs; no compiler, network, or graphics host."""
import argparse
import importlib.util
from pathlib import Path
import shutil
import subprocess
import sys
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


def snapshot(root):
    return {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()}


def test_extra_patch(root, renderer, stem):
    # Exercise the same version selection as a standalone CLI invocation.
    scripts = root / "scripts"
    patches = root / "patches"
    scripts.mkdir()
    patches.mkdir()
    for name in ("stage-win-d3d11.py", "blood27_stage.py"):
        shutil.copy(Path(__file__).with_name(name), scripts)
    for path in stem.parent.glob(stem.name + ".*"):
        shutil.copy(path, patches)
    shutil.copy(stem.parent / "blood-v0.0.27-profiles.json", patches)
    before = snapshot(root / "pkg")
    patch = patches / (stem.name + ".patch")
    original = patch.read_text()

    def refuse(hunk, reason):
        patch.write_text(original + hunk)
        result = subprocess.run([sys.executable, scripts / "stage-win-d3d11.py", root, renderer,
                                 "--blood-version", "0.0.27"], capture_output=True, text=True)
        assert result.returncode and reason in result.stderr, result
        assert snapshot(root / "pkg") == before

    refuse("""diff --git a/pkg/ui/view.blood b/pkg/ui/view.blood
--- a/pkg/ui/view.blood
+++ b/pkg/ui/view.blood
@@ -1 +1,2 @@
+// unexpected change
 namespace ui.engine
""", "d3d11 postimage mismatch")
    refuse("""diff --git a/pkg/unlisted b/pkg/unlisted
new file mode 100644
--- /dev/null
+++ b/pkg/unlisted
@@ -0,0 +1 @@
+unexpected
""", "outside pkg/ui")


def run(canonical, renderer, version):
    stem = mod.stem_for(version)
    canonical = canonical.resolve()
    rows = mod.manifest(".canonical.sha256", stem)
    mod.check(canonical, rows)
    original_manifest = (canonical / "pkg/ui/package.blood").read_bytes()

    def fresh(path):
        if version == "0.0.27":
            shutil.copytree(canonical / "pkg/ui", path / "pkg/ui")
            return path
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

        if version == "0.0.27":
            for name in ("view.blood", "unlisted.blood"):
                changed = fresh(root / name)
                with (changed / "pkg/ui" / name).open("ab") as f:
                    f.write(b"\n")
                before = snapshot(changed)
                expect_refusal(lambda: mod.stage(changed, renderer, stem))
                assert snapshot(changed) == before
            test_extra_patch(fresh(root / "extra"), renderer, stem)

            checkout = fresh(root / "checkout-pkg")
            subprocess.run(["git", "init", "-q", checkout / "pkg"], check=True)
            before = snapshot(checkout)
            expect_refusal(lambda: mod.stage(checkout, renderer, stem))
            assert snapshot(checkout) == before
            print("PASS complete .27 UI, changed and unlisted files, extra patch hunks, pkg/.git and refusal integrity")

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
        invalid = root / stem.name
        for suffix in (".canonical.sha256", ".renderer.sha256", ".after.sha256", ".lock.json", ".patch"):
            src = Path(str(stem) + suffix)
            dst = Path(str(invalid) + suffix)
            dst.write_bytes(src.read_bytes())
        post = Path(str(invalid) + ".after.sha256")
        text = post.read_text()
        digest = mod.manifest(".after.sha256", invalid)["pkg/ui/package.blood"]
        post.write_text(text.replace(digest + "  pkg/ui/package.blood", "0" * 64 + "  pkg/ui/package.blood"))
        rollback = fresh(root / "rollback")
        before = snapshot(rollback)
        expect_refusal(lambda: mod.stage(rollback, renderer, invalid))
        assert snapshot(rollback) == before
        assert not (rollback / "pkg/ui/native").exists()
        mod.check(rollback.resolve(), rows)

    mod.check(canonical, rows)
    print("PASS exact D3D11 source/postimage; double-stage, stale canonical, wrong renderer and Git worktree refused; rollback and input integrity passed")


def run_runner(composed):
    composed = composed.resolve()
    base = mod.manifest(".after.sha256", mod.STEM)
    before = mod.manifest(".before.sha256", mod.RUNNER_STEM)
    mod.check(composed, base | before)

    def fresh(path):
        path.mkdir()
        for name in base | before:
            destination = path / name
            destination.parent.mkdir(parents=True, exist_ok=True)
            destination.write_bytes((composed / name).read_bytes())
        return path

    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        good = fresh(root / "good")
        mod.stage_runner(good)
        after = mod.manifest(".after.sha256", mod.RUNNER_STEM)
        mod.check(good.resolve(), base | after)
        expect_refusal(lambda: mod.stage_runner(good))
        mod.check(good.resolve(), base | after)

        stale = fresh(root / "stale")
        runner = stale / "pkg/ui/app/runner.blood"
        runner.write_bytes(runner.read_bytes() + b"\n")
        expected = runner.read_bytes()
        expect_refusal(lambda: mod.stage_runner(stale))
        assert runner.read_bytes() == expected

        parent = root / "checkout"
        parent.mkdir()
        subprocess.run(["git", "init", "-q", str(parent)], check=True)
        nested = fresh(parent / "stage")
        expect_refusal(lambda: mod.stage_runner(nested))
        mod.check(nested.resolve(), base | before)

        invalid = root / "bad-postimage"
        for suffix in (".before.sha256", ".after.sha256", ".patch"):
            Path(str(invalid) + suffix).write_bytes(Path(str(mod.RUNNER_STEM) + suffix).read_bytes())
        post = Path(str(invalid) + ".after.sha256")
        text = post.read_text()
        digest = mod.manifest(".after.sha256", invalid)["pkg/ui/app/runner.blood"]
        post.write_text(text.replace(digest, "0" * 64, 1))
        rollback = fresh(root / "rollback")
        expect_refusal(lambda: mod.stage_runner(rollback, invalid))
        mod.check(rollback.resolve(), base | before)

    mod.check(composed, base | before)
    print("PASS exact receipt Runner overlay; double-stage, stale source and Git worktree refused; rollback tested")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("canonical", type=Path)
    p.add_argument("renderer", nargs="?", type=Path)
    p.add_argument("--blood-version", choices=mod.VERSIONS, default="0.0.22")
    p.add_argument("--runner-receipts-only", action="store_true")
    a = p.parse_args()
    if a.runner_receipts_only:
        if a.renderer is not None or a.blood_version != "0.0.22":
            p.error("provide a composed .22 workspace only")
        run_runner(a.canonical)
    else:
        if a.renderer is None:
            p.error("renderer checkout is required")
        run(a.canonical, a.renderer, a.blood_version)
