"""Exercise CI artifact adoption using isolated directories and synthetic PNGs."""

import pathlib
import runpy
import subprocess
import tempfile
import unittest
from unittest import mock


SCRIPTS = pathlib.Path(__file__).resolve().parents[1] / "scripts"
COMPARE = SCRIPTS / "compare-png"
write_png = runpy.run_path(str(COMPARE))["write_rgba_png"]
adopt = runpy.run_path(str(SCRIPTS / "adopt-baseline"))["adopt"]
FAMILIES = runpy.run_path(str(SCRIPTS / "render-visuals"))["JOBS"]


class VisualToolsTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = pathlib.Path(tmp.name)
        self.baseline = self.root / "baseline"
        self.baseline.mkdir()
        self.download = self.root / "download"
        self.download.mkdir()

    def compare(self, *args):
        return subprocess.run([COMPARE, self.baseline, self.download, *args],
                              capture_output=True, text=True)

    def test_empty_or_missing_directories_fail(self):
        self.assertNotEqual(self.compare().returncode, 0)
        self.download.rmdir()
        self.baseline.rmdir()
        self.assertNotEqual(self.compare().returncode, 0)

    def test_compare_threshold_counts_pixels(self):
        write_png(self.baseline / "1.png", 1, 1, bytes(4))
        write_png(self.download / "1.png", 1, 1, b"\xff" * 4)
        self.assertEqual(self.compare().returncode, 1)
        self.assertEqual(self.compare("--threshold", "1").returncode, 0)

    def setup_pages(self):
        for family in FAMILIES:
            write_png(self.download / f"{family}-1.png", 1, 1, bytes(4))
        for name in ("slides-sky-1.png", "slides-sky-2.png", "slides-sky-notes.png", "keep.txt"):
            (self.baseline / name).write_bytes(b"old")

    def snapshot(self):
        return {p.name: p.read_bytes() for p in self.baseline.iterdir()}

    def test_adopt_can_shrink_a_deck_and_keeps_unrelated_files(self):
        self.setup_pages()
        expected = (self.download / "slides-sky-1.png").read_bytes()
        self.assertEqual(adopt(self.download, self.baseline), len(FAMILIES))
        files = self.snapshot()
        self.assertNotIn("slides-sky-2.png", files)
        self.assertEqual(files["slides-sky-1.png"], expected)
        self.assertEqual(files["slides-sky-notes.png"], b"old")
        self.assertEqual(files["keep.txt"], b"old")

    def test_rejects_incomplete_or_corrupt_download_before_publication(self):
        for case in ("missing", "gap", "duplicate", "truncated", "checksum"):
            with self.subTest(case=case):
                self.download = self.root / case
                self.download.mkdir()
                page = self.download / "slides-sky-1.png"
                self.setup_pages()
                before = self.snapshot()
                if case == "missing":
                    page.unlink()
                elif case == "gap":
                    page.rename(self.download / "slides-sky-3.png")
                elif case == "duplicate":
                    write_png(self.download / "nested" / page.name, 1, 1, bytes(4))
                elif case == "truncated":
                    page.write_bytes(page.read_bytes()[:-12])
                else:
                    data = bytearray(page.read_bytes())
                    data[-1] ^= 1
                    page.write_bytes(data)
                with self.assertRaises((RuntimeError, ValueError)):
                    adopt(self.download, self.baseline)
                self.assertEqual(self.snapshot(), before)

    def test_failed_replacement_rolls_back(self):
        self.setup_pages()
        before = self.snapshot()
        replace = pathlib.Path.replace

        def fail_during_install(path, target):
            if target == self.baseline / "slides-sunset-1.png":
                raise OSError("write failed")
            return replace(path, target)

        with mock.patch.object(pathlib.Path, "replace", fail_during_install):
            with self.assertRaisesRegex(OSError, "write failed"):
                adopt(self.download, self.baseline)
        self.assertEqual(self.snapshot(), before)
        self.assertFalse(list(self.root.glob(".*")))


if __name__ == "__main__":
    unittest.main()
