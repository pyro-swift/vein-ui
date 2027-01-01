#!/usr/bin/env python3
"""Apply one exact, opt-in Blood 0.0.27 profile to a disposable archive."""
import argparse
from pathlib import Path
import subprocess

from blood27_stage import PATCHES, read_manifest, sha, stage_ui, ui_digest


def apply(root, data):
    subprocess.run(["git", "apply", "--whitespace=nowarn", "-"], cwd=root, input=data, check=True)


def patch_fragment(data, part):
    """Return an exact bounded byte range of a verified immutable patch."""
    offset, length, path = part["offset"], part["length"], part["path"]
    if type(offset) is not int or type(length) is not int or offset < 0 or length <= 0 or offset + length > len(data):
        raise ValueError("invalid patch fragment range")
    if (not isinstance(path, str) or not path.startswith("pkg/ui/") or
            any(c not in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-./" for c in path) or
            any(p in ("", ".", "..") for p in path.split("/"))):
        raise ValueError("invalid patch fragment path")
    fragment = data[offset:offset + length]
    header = f"--- a/{path}\n+++ b/{path}\n".encode("ascii")
    if not fragment.startswith(header) or b"\n--- a/" in fragment or b"\ndiff --git " in fragment:
        raise ValueError("patch fragment file mismatch")
    return fragment


def stage(root, profile, start, lock, manifest_sha):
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
    with stage_ui(root, start, profile, lock, manifest_sha) as work:
        for name in reversed(chain):
            for patch in profiles[name]["patches"]:
                version = "0.0.27" if patch in lock["native"] else "0.0.26"
                filename = f"blood-v{version}-{patch}.patch"
                part = lock.get("patch_fragments", {}).get(patch)
                if part is not None and (not isinstance(part, dict) or set(part) != {"source", "offset", "length", "path"}):
                    raise ValueError("invalid patch fragment declaration")
                source = part["source"] if part is not None else lock.get("rebase_sources", {}).get(patch, patch)
                if part is not None and (not isinstance(source, str) or not source or
                        any(c not in "abcdefghijklmnopqrstuvwxyz0123456789-" for c in source) or
                        source == patch or source in lock["patch_fragments"] or source not in lock["patches"] or
                        (source in lock["native"]) != (patch in lock["native"]) or
                        patch in lock["rebases"] or source in lock["rebases"] or
                        patch in lock.get("rebase_sources", {})):
                    raise ValueError("invalid patch fragment source")
                data = (PATCHES / f"blood-v{version}-{source}.patch").read_bytes()
                if part is not None:
                    if sha(data) != lock["patches"][source]:
                        raise ValueError(f"{source} patch fragment source mismatch")
                    data = patch_fragment(data, part)
                elif source != patch and (patch not in lock["rebases"] or sha(data) != lock["patches"][source]):
                    raise ValueError(f"{source} rebase source mismatch")
                if patch in lock["rebases"]:
                    (work / filename).write_bytes(data)
                    apply(work, (PATCHES / f"blood-v0.0.27-{patch}.rebase.patch").read_bytes())
                    data = (work / filename).read_bytes()
                if sha(data) != lock["patches"][patch]:
                    raise ValueError(f"{patch} patch mismatch")
                apply(work, data)
            if name != profile and ui_digest(work / "pkg/ui") != profiles[name]["sha256"]:
                raise ValueError(f"{name} postimage mismatch")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("workspace", type=Path)
    lock, manifest_sha = read_manifest()
    profiles = lock["profiles"]
    parser.add_argument("profile", choices=sorted(k for k, v in profiles.items() if "base" in v))
    parser.add_argument("--from", dest="start", choices=sorted(profiles), default="stock", help="exact predecessor profile")
    args = parser.parse_args()
    try:
        stage(args.workspace.resolve(strict=True), args.profile, args.start, lock, manifest_sha)
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f"Stage refused: {exc}\n")
