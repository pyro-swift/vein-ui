#!/usr/bin/env python3
"""Apply one exact, opt-in Blood 0.0.27 profile to a disposable archive."""
import argparse
from pathlib import Path
import subprocess

from blood27_stage import PATCHES, read_manifest, sha, stage_ui, ui_digest


def apply(root, data):
    subprocess.run(["git", "apply", "--whitespace=nowarn", "-"], cwd=root, input=data, check=True)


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
                source = lock.get("rebase_sources", {}).get(patch, patch)
                data = (PATCHES / f"blood-v{version}-{source}.patch").read_bytes()
                if source != patch and (patch not in lock["rebases"] or sha(data) != lock["patches"][source]):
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
