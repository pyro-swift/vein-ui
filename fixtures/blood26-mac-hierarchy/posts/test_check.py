"""Negative controls for the saved AppKit replay."""
import re
import tempfile
import unittest
from pathlib import Path

from check import check


class ReceiptTests(unittest.TestCase):
    def test_new_receipt_between_observation_and_route_is_rejected(self):
        evidence = Path(__file__).resolve().parents[3] / "evidence/blood26-mac-outline-posts"
        for after, traced in (("Post step=2 ", True), ("Read step=2 ", False)):
            with self.subTest(after=after), tempfile.TemporaryDirectory() as out:
                source = evidence / ("posts.log" if traced else "posts-plain.log")
                check(source, "posts", traced)
                lines = source.read_text().splitlines()
                start = next(i for i, line in enumerate(lines) if line.startswith(after)) + 1
                frame = next(line for line in reversed(lines[:start]) if line.startswith("VEIN_FRAME "))
                lines.insert(start, frame)
                # Make the later Route agree with a second, monotone acceptance.
                tail = re.sub(r"(rev|serial|presented_ns)=(\d+)",
                              lambda m: f"{m[1]}={int(m[2]) + 1}", "\n".join(lines[start:]))
                path = Path(out) / "split.log"
                path.write_text("\n".join(lines[:start] + [tail]))
                with self.assertRaises(AssertionError):
                    check(path, "posts", traced)


if __name__ == "__main__":
    unittest.main()
