"""Isolated Windows #320 stages. Only --d3d11 selects the diagnostic renderer."""
import argparse
import json
from pathlib import Path
import runpy
import shutil
import subprocess
import sys
import tarfile

ROOT = Path(__file__).resolve().parents[2]
SHARED = ROOT / "fixtures/list320"
sys.path.insert(0, str(SHARED))
from build import PINS, steps, write_blood_steps
from trace import workload


def git(source, *args):
    return subprocess.check_output(["git", "--no-replace-objects", "-C", source, *args])


def blood(source, dest, renderer):
    packages = ["ui", "ui/authority", "ui/doc", "ui/handoff", "ui/render_plan",
                "ui/tokens", "abi", "color", "gpu", "motion"]
    members = ["pkg/" + p for p in packages]
    with (dest / "source.tar").open("wb+") as stream:
        subprocess.run(["git", "--no-replace-objects", "-C", source, "archive", PINS["blood"],
                        *members, ":(exclude)pkg/ui/kit", ":(exclude)pkg/ui/examples"],
                       stdout=stream, check=True)
        stream.seek(0)
        with tarfile.open(fileobj=stream) as archive:
            archive.extractall(dest, filter="data")
    (dest / "source.tar").unlink()
    if renderer:
        overlay = runpy.run_path(str(ROOT / "scripts/stage-win-d3d11.py"))
        stem = overlay["stem_for"]("0.0.27")
        lock = json.loads(Path(str(stem) + ".lock.json").read_text())
        files = overlay["renderer_bytes"](renderer, stem, overlay["manifest"](".renderer.sha256", stem))
        (dest / "pkg/ui/native").mkdir()
        for name, data in files.items():
            (dest / name).write_bytes(data)
        for name in ["LICENSE", "THIRD-PARTY-NOTICES.md"]:
            (dest / name).write_bytes(git(renderer, "show", lock["commit"] + ":" + name))
        subprocess.run(["git", "apply", str(stem) + ".patch"], cwd=dest, check=True)
        overlay["check"](dest, {k: v for k, v in overlay["manifest"](".after.sha256", stem).items()
                                if k in files})
    (dest / "workspace.blood").write_text("Workspace { members: " + json.dumps(members + ["sample"]) + " }")
    sample = dest / "sample"
    sample.mkdir()
    for name in ("list.blood", "package.blood", "driver.m"):
        shutil.copy(SHARED / name, sample)
    write_blood_steps(sample, steps())


def reference(name, source, dest):
    if (git(source, "rev-parse", "HEAD").decode().strip() != PINS[name]
            or git(source, "status", "--porcelain")):
        sys.exit(f"need clean {name} at {PINS[name]}")
    deps = ({"rune-core": [], "rune": ["text-system-core", "direct-dx12", "flat-core"]}
            if name == "rune" else {"gpui": [], "gpui_platform": ["runtime_shaders", "font-kit"]})
    with (dest / "Cargo.toml").open("w") as out:
        print(f'[package]\nname = "list324-{name}"\nversion = "0.1.0"\nedition = "2024"', file=out)
        for crate, features in deps.items():
            path = (source.resolve() / "crates" / crate).as_posix()
            print(f"[dependencies.{crate}]\npath = {json.dumps(path)}", file=out)
            print(f"features = {json.dumps(features)}", file=out)
            if name == "rune":
                print("default-features = false", file=out)
    shutil.copy(source / "Cargo.lock", dest)
    (dest / "src").mkdir()
    (dest / "src/main.rs").write_text(
        f"const STEPS: &[(usize, usize, usize, usize)] = &{steps()};\n"
        + (SHARED / "list.rs").read_text() + (SHARED / f"{name}.rs").read_text())


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--d3d11", type=Path)
    parser.add_argument("--headless", action="store_true")
    parser.add_argument("--log-d3d12", action="store_true")
    parser.add_argument("--reference", choices=["gpui", "rune"])
    args = parser.parse_args()
    if args.reference and (args.headless or args.log_d3d12 or args.d3d11):
        parser.error("renderer options require Blood")
    if args.log_d3d12 and args.d3d11:
        parser.error("the candidate already logs its adapter")
    out = args.out.resolve()
    out.mkdir(parents=True)
    runpy.run_path(str(ROOT / "scripts/stage-win-d3d11.py"))["outside_git"](out)
    if args.reference:
        reference(args.reference, args.source, out)
        print(workload()["digest"])
        sys.exit()
    blood(args.source, out, args.d3d11)
    if args.log_d3d12:
        path = out / "pkg/ui/win/d3d12_win.c"
        text = path.read_text()
        for anchor, message in [
            ("                    COM_RELEASE(adapter);\n                    break;",
             r'fprintf(stderr, "D3D12 vendor=%04x device=%04x warp=0\n", (unsigned)desc.VendorId, (unsigned)desc.DeviceId);'),
            ("        s->is_warp = true;", r'fprintf(stderr, "D3D12 software_warp=1\n");'),
        ]:
            if text.count(anchor) != 1:
                sys.exit("D3D12 adapter selection changed")
            text = text.replace(anchor, message + "\n" + anchor)
        path.write_text(text)
    if args.headless:
        app = out / "sample/list.blood"
        prefix, marker, _ = app.read_text().partition("pub fn main()")
        if not marker:
            sys.exit("list entry changed")
        app.write_text(prefix + Path(__file__).with_name("headless.blood").read_text())
    print(workload()["digest"])
