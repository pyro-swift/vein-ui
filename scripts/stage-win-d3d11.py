#!/usr/bin/env python3
"""Explicit, diagnostic-only D3D11 overlay on explicit .22 or pristine .25/.26/.27 Windows staging inputs."""
import argparse
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import shutil
import subprocess
import tarfile

VERSIONS = ("0.0.22", "0.0.25", "0.0.26", "0.0.27")
PATCHES = Path(__file__).resolve().parents[1] / "patches"


def stem_for(version):
    if version not in VERSIONS:
        raise ValueError("unsupported D3D11 staging version")
    return PATCHES / f"blood-v{version}-win-d3d11"


STEM = stem_for("0.0.22")
RUNNER_STEM = PATCHES / "blood-v0.0.22-win-d3d11-runner"


def manifest(suffix, stem=STEM):
    rows = {}
    for line in Path(str(stem) + suffix).read_text().splitlines():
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


def renderer_bytes(repo, stem, expected):
    pin = json.loads(Path(str(stem) + ".lock.json").read_text())
    revision = pin["commit"] + ":pkg/ui/native"
    git = ["git", "--no-replace-objects", "-C", str(repo)]
    tree = subprocess.check_output(git + ["rev-parse", revision], text=True).strip()
    if tree != pin["native_tree"]:
        raise ValueError("D3D11 renderer tree mismatch")
    # Never trust mutable checkout bytes or execute the upstream build scripts.
    archive = subprocess.check_output(git + ["archive", "--format=tar", revision])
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
    if any((directory / ".git").exists() for directory in (path, *path.parents)):
        raise ValueError("staging directory cannot be inside a Git worktree")
    result = subprocess.run(["git", "-C", str(path), "rev-parse", "--is-inside-work-tree"],
                            capture_output=True, text=True)
    if result.returncode == 0 and result.stdout.strip() == "true":
        raise ValueError("staging directory cannot be inside a Git worktree")


def stage(workspace, renderer_repo, stem=STEM):
    root = workspace.resolve()
    outside_git(root)
    if stem.name == stem_for("0.0.27").name:
        from blood27_stage import read_manifest, stage_ui
        lock, manifest_sha = read_manifest()
        with stage_ui(root, "stock", "d3d11", lock, manifest_sha) as work:
            stage_renderer(work, renderer_repo, stem)
            pkg = work / "pkg"
            if set(work.iterdir()) != {pkg} or set(pkg.iterdir()) != {pkg / "ui"}:
                raise ValueError("D3D11 patch wrote outside pkg/ui")
        print("Staged explicit D3D11 for pristine Blood 0.0.27. No Vein receipt adapter.")
        return
    stage_renderer(root, renderer_repo, stem)
    if stem == stem_for("0.0.25"):
        print("Staged experimental D3D11 for pristine Blood .25; no Vein receipt adapter.")
    elif stem == stem_for("0.0.26"):
        print("Staged explicit D3D11 for pristine Blood 0.0.26; no Vein receipt adapter.")
    else:
        print("Staged explicit experimental D3D11 ordinary renderer; strict GPU-custody profile unavailable.")


def stage_renderer(root, renderer_repo, stem):
    native = root / "pkg/ui/native"
    if native.exists() or native.is_symlink():
        raise ValueError("require a fresh canonical Windows workspace without a native overlay")
    before = manifest(".canonical.sha256", stem)
    after = manifest(".after.sha256", stem)
    check(root, before)
    renderer = manifest(".renderer.sha256", stem)
    files = renderer_bytes(renderer_repo, stem, renderer)
    if stem.name == stem_for("0.0.27").name and after.keys() != before.keys() | files.keys():
        raise ValueError("D3D11 stage file set changed")
    # The .25 link and capability changes touch two existing files; the .22
    # overlay only changes the package manifest. Preserve both on refusal.
    originals = {name: (root / name).read_bytes() for name in before if before[name] != after[name]}
    patch = str(stem) + ".patch"
    native.mkdir()
    try:
        for name, data in files.items():
            (root / name).write_bytes(data)
        check(root, renderer)
        subprocess.run(["git", "apply", "--check", patch], cwd=root, check=True)
        subprocess.run(["git", "apply", patch], cwd=root, check=True)
        check(root, after)
    except Exception:
        # Leave the original ordinary Windows stage intact on refusal.
        for name, data in originals.items():
            (root / name).write_bytes(data)
        shutil.rmtree(native)
        raise


def stage_runner(workspace, stem=RUNNER_STEM):
    """Add the explicit typed receipt Runner only after the exact .22 D3D11 stage."""
    root = workspace.resolve()
    outside_git(root)
    check(root, manifest(".after.sha256", STEM))
    before = manifest(".before.sha256", stem)
    after = manifest(".after.sha256", stem)
    if before.keys() != after.keys():
        raise ValueError("runner stage file set changed")
    check(root, before)
    originals = {name: (root / name).read_bytes() for name in before}
    patch = str(stem) + ".patch"
    subprocess.run(["git", "apply", "--check", patch], cwd=root, check=True)
    try:
        subprocess.run(["git", "apply", patch], cwd=root, check=True)
        check(root, after)
    except Exception:
        for name, data in originals.items():
            (root / name).write_bytes(data)
        raise
    print("Staged explicit .22 ordinary Windows receipt Runner; use the typed opt-in root.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("workspace", type=Path)
    parser.add_argument("renderer_repo", nargs="?", type=Path, help="local Git repository containing the exact pinned public renderer commit")
    parser.add_argument("--blood-version", choices=VERSIONS, default="0.0.22",
                        help=".22 exact Vein native stage (default), or .25/.26/.27 pristine Blood renderer")
    parser.add_argument("--runner-receipts-only", action="store_true",
                        help="apply the opt-in .22 Runner overlay after exact composed D3D11 staging")
    args = parser.parse_args()
    if args.runner_receipts_only:
        if args.blood_version != "0.0.22" or args.renderer_repo is not None:
            parser.error("--runner-receipts-only requires a previously composed .22 workspace")
        stage_runner(args.workspace)
    else:
        if args.renderer_repo is None:
            parser.error("renderer_repo is required for the initial D3D11 stage")
        stage(args.workspace, args.renderer_repo, stem_for(args.blood_version))
