"""The shared admission fragment must never partially publish an invalid stage."""
import copy
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

repo, stock, old = (Path(arg).resolve(strict=True) for arg in sys.argv[1:])
sys.path.insert(0, str(repo / "scripts"))
from blood27_stage import ui_digest

manifest = json.loads((repo / "patches/blood-v0.0.27-profiles.json").read_text())
base = "mac-field-focus-roles-input-anchor-flow-action-reveal"
target = base + "-groups"
alias = "passive-group-admission"
fragment = manifest["patch_fragments"][alias]
source = fragment["source"]
assert ui_digest(old / "pkg/ui") == manifest["profiles"][base]["sha256"]
with tempfile.TemporaryDirectory(dir=old.parent, prefix="fragment-check-") as tmp:
    root = Path(tmp)
    scripts, patches = root / "scripts", root / "patches"
    scripts.mkdir()
    for name in ("stage-blood27.py", "blood27_stage.py"):
        shutil.copyfile(repo / "scripts" / name, scripts / name)
    shutil.copytree(repo / "patches", patches)
    lock = patches / "blood-v0.0.27-profiles.json"
    def stage(ws, name, start, data):
        lock.write_text(json.dumps(data))
        return subprocess.run([sys.executable, "-B", str(scripts / "stage-blood27.py"),
                               str(ws), name, "--from", start], capture_output=True, text=True)

    # A manifest without fragment metadata still stages an unchanged old leaf.
    legacy = copy.deepcopy(manifest)
    legacy.pop("patch_fragments")
    ws = root / "legacy"
    (ws / "pkg").mkdir(parents=True)
    shutil.copytree(stock / "pkg/ui", ws / "pkg/ui")
    result = stage(ws, "portable", "stock", legacy)
    assert result.returncode == 0, result.stderr
    assert ui_digest(ws / "pkg/ui") == manifest["profiles"]["portable"]["sha256"]

    ws = root / "invalid"
    (ws / "pkg").mkdir(parents=True)
    shutil.copytree(old / "pkg/ui", ws / "pkg/ui")
    before = ui_digest(ws / "pkg/ui")
    def refuse(data, expected):
        result = stage(ws, target, base, data)
        assert result.returncode != 0 and expected in result.stderr, result.stderr
        assert ui_digest(ws / "pkg/ui") == before
    corrupt = patches / f"blood-v0.0.27-{source}.patch"
    original = corrupt.read_bytes()
    corrupt.write_bytes(original + b"\n")
    refuse(manifest, "patch fragment source mismatch")
    corrupt.write_bytes(original)

    for change, expected in (
        ({"length": fragment["length"] - 1}, "patch mismatch"),
        ({"offset": -1}, "invalid patch fragment range"),
        ({"length": len(original) + 1}, "invalid patch fragment range"),
        ({"length": True}, "invalid patch fragment range"),
        ({"path": "pkg/ui/web/surface.blood"}, "patch fragment file mismatch"),
        ({"path": "pkg/ui/../other"}, "invalid patch fragment path"),
        ({"source": "../other"}, "invalid patch fragment source"),
        ({"source": alias}, "invalid patch fragment source"),
    ):
        wrong = copy.deepcopy(manifest)
        wrong["patch_fragments"][alias].update(change)
        refuse(wrong, expected)
    wrong = copy.deepcopy(manifest)
    wrong["profiles"][target]["sha256"] = "0" * 64
    refuse(wrong, "postimage mismatch")
    result = stage(ws, target, base, manifest)
    assert result.returncode == 0, result.stderr
    assert ui_digest(ws / "pkg/ui") == manifest["profiles"][target]["sha256"]
    print("PASS legacy manifest, exact fragment, 10 atomic refusals")
