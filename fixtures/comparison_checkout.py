"""Pinned sources shared by the standalone Mac comparison builders."""
import subprocess
from pathlib import Path

PINS = {
    "blood": "5efea40fba346e8f81540ba851b9c5e12fbde042",
    "rune": "a9c429fe8c2e4815d49437b196edeb5909c634c6",
    "gpui": "17109f07a5a7f75b484de73404341b40497c957a",
}


def require_checkout(parser, name, source):
    expected = PINS[name]
    def git(*args):
        return subprocess.check_output(["git", *args], cwd=source, text=True).strip()

    if (Path(git("rev-parse", "--show-toplevel")).resolve() != source
            or git("rev-parse", "HEAD") != expected
            or git("status", "--porcelain", "--untracked-files=all")):
        parser.error(f"need clean {name} checkout root at {expected}")
    return expected
