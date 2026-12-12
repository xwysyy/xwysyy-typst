"""Exercise the standard library pixel checker and the optional Pillow path."""

import importlib.machinery
import importlib.util
import pathlib
import tempfile
import unittest
from types import SimpleNamespace
from unittest.mock import patch

SCRIPTS = pathlib.Path(__file__).resolve().parents[1] / "scripts"
loader = importlib.machinery.SourceFileLoader("pixel_checker", str(SCRIPTS / "xwysyy-check"))
spec = importlib.util.spec_from_loader(loader.name, loader)
checker = importlib.util.module_from_spec(spec)
loader.exec_module(checker)
write_png = checker._load("pixel_test_png", SCRIPTS / "compare-png").write_rgba_png
BBox = checker.check.BBox


class PixelMaskTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = pathlib.Path(tmp.name) / "page.png"

    def analyze(self, ppi=72, geometry=None, boxes=(), objects=()):
        args = self.path, ppi, checker.EDGE_BAND, checker.INK_TOLERANCE, geometry, boxes, objects
        with patch.object(checker, "Image", None):
            actual = checker.analyze_page(*args)
        if checker.Image is not None:
            self.assertEqual(actual, checker.analyze_page(*args))
        return actual

    def test_color_distance_and_alpha(self):
        # At distance 24 from either the background or fill, pixels remain uncounted.
        rgba = bytes.fromhex("ffffff00 f7f7f7ff f6f7f7ff 080808ff 080809ff 00ff0000")
        for backend in (None, checker.Image):
            with self.subTest(backend=backend), patch.object(checker, "Image", backend):
                mask = checker._ink_mask(rgba, (6, 1), (255, 255, 255), 24, (0, 0, 0))
                self.assertEqual(mask, bytes([0, 0, 1, 0, 1, 1]))

    def test_invalid_render_is_reported_as_a_decode_error(self):
        self.path.write_bytes(b"invalid")
        for backend in (None, checker.Image):
            with self.subTest(backend=backend), patch.object(checker, "Image", backend):
                with self.assertRaisesRegex(RuntimeError, "cannot decode rendered PNG"):
                    checker._read_rgba(self.path)

    def test_fractional_frame_payload_and_edge_bands(self):
        pixels = [(255, 255, 255, 255)] * 80
        for x, y in [(0, 2), (0, 3), (0, 4), (1, 1), (3, 3), (4, 4), (6, 4), (9, 7)]:
            pixels[y * 10 + x] = (0, 0, 0, 255)
        pixels[22] = (0, 64, 128, 255)
        write_png(self.path, 10, 8, bytes(c for pixel in pixels for c in pixel))

        frame = BBox(0, 0, 0.4, 1)
        card = SimpleNamespace(id="painted", payload=frame, paint_fill="#004080")
        plain = SimpleNamespace(id="plain", payload=frame, paint_fill=None)
        outside = SimpleNamespace(id="outside", payload=BBox(2, 2, 1, 1), paint_fill=None)
        for ppi in (36, 72, 144):
            with self.subTest(ppi=ppi):
                body = {"x": 1.2, "y": 1.2, "w": 7.5, "h": 5.5}
                geometry = {"body": {k: v * (72 / ppi) for k, v in body.items()}}
                # Repeated frames must mask ink only once. Body bounds round up
                # (7 x 5 pixels), while payload bounds truncate (3 x 5 pixels).
                rep = self.analyze(ppi, geometry, [frame, frame], [card, plain, outside])
                self.assertEqual(rep["page_ink"], 9 / 80)
                self.assertEqual(rep["body_ink"], 4 / 35)
                self.assertEqual(rep["stray_ink"], 1 / 35)
                self.assertEqual(rep["edge_ink"], dict(left=3 / 8, right=1 / 8, top=0, bottom=1 / 10))
                self.assertEqual(rep["edge_row_peak"], dict(left=1, right=1 / 3))
                shares = [o["ink_share"] for o in rep["object_ink"]]
                self.assertEqual(shares, [2 / 15, 3 / 15, 0])

    def test_single_pixel_has_no_overlapping_bands(self):
        write_png(self.path, 1, 1, bytes([7, 8, 9, 255]))
        rep = self.analyze()
        self.assertEqual(rep["edge_ink"], dict(left=0, right=0, top=0, bottom=0))
        self.assertEqual(rep["edge_row_peak"], dict(left=0, right=0))
        self.assertEqual(rep["body_ink"], 0)
        self.assertEqual(rep["stray_ink"], 0)
