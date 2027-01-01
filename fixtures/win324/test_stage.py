"""Run with the two pinned local Git repositories as arguments."""
from pathlib import Path
import subprocess
import sys
import tempfile

here = Path(__file__).resolve().parent


def stage(out, *args):
    subprocess.run([sys.executable, here / "stage.py", blood, out, *args], check=True)
    ui = out / "pkg/ui"
    return {f.relative_to(ui): f.read_bytes() for f in ui.rglob("*") if f.is_file()}


if __name__ == "__main__":
    blood, renderer = sys.argv[1:3]
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)

        baseline = stage(root / "stock")
        assert b'"win/d3d12_win.c"' in baseline[Path("package.blood")]
        candidate = stage(root / "candidate", "--d3d11", renderer)
        assert b'"native/d3d11_win.c"' in candidate[Path("package.blood")]
        assert Path("native/d3d11_win.c") in candidate
        assert baseline == stage(root / "rollback")

        for name, source in zip(["gpui", "rune"], sys.argv[3:]):
            dest = root / name
            subprocess.run([sys.executable, here / "stage.py", source, dest, "--reference", name], check=True)
            subprocess.run(["cargo", "metadata", "--no-deps", "--offline", "--format-version=1"],
                           cwd=dest, check=True, stdout=subprocess.DEVNULL)
