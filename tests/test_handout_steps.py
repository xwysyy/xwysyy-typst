"""Selection-aware frame joins, visibility and pixel QA for handouts."""

import json
import pathlib
import subprocess
import sys
import tempfile
import unittest

if __package__:
    from . import test_slide_check as helpers
else:
    import test_slide_check as helpers


class HandoutFrameTests(unittest.TestCase):
    def test_selection_is_strict(self):
        for steps in (None, "1,3", [], [True], [1.0], [0], [4], [1, 1], [2, 1]):
            with self.subTest(steps=steps), self.assertRaises(helpers.sc.TelemetryError):
                helpers.sc.parse_record(helpers._rec(frame_count=3, extra={"handout_steps": steps}))

    def test_missing_unexpected_and_nonconsecutive_frames(self):
        rec = helpers._rec(frame_count=3, extra={"handout_steps": [1, 3]})
        for steps, pages, handout in [
            ([3], [2], True), ([1, 2], [1, 2], True),
            ([1, 3], [2, 1], True), ([1, 3], [1, 3], True),
            ([1, 2, 3], [1, 2, 3], False),
        ]:
            with self.subTest(steps=steps, pages=pages, handout=handout):
                frames = [helpers._frame(step=step, steps=3, page=page, handout=handout)
                          for step, page in zip(steps, pages)]
                # Make the record page agree so a page mismatch can't mask a missed check.
                report = helpers._analyze(dict(rec, page=pages[-1]), frames=frames)
                self.assertIn("frame_integrity", helpers._diag_types(report))

    def test_blank_selected_frame_remains_an_error(self):
        rec = helpers._rec(frame_count=2, extra={"handout_steps": [1]},
                           objects=[helpers._obj("s:0", visible_from=2)])
        frames = [helpers._frame(step=1, steps=2, handout=True)]
        report = helpers._analyze(rec, frames=frames)
        self.assertIn("empty_frame", helpers._diag_types(report))
        self.assertNotIn("frame_integrity", helpers._diag_types(report))
        self.assertEqual(report.metrics["visual_coverage"], 0)


@unittest.skipUnless(helpers.HAS_TYPST, "typst not on PATH")
class HandoutRenderTests(unittest.TestCase):
    def test_custom_selections(self):
        for select, steps in (("1", [1]), ("1-2", [1, 2]), ("1,3", [1, 3])):
            with self.subTest(select=select), tempfile.TemporaryDirectory() as tmp:
                meta = pathlib.Path(tmp) / "meta.json"
                proc = subprocess.run(
                    [sys.executable, helpers.XCHECK, helpers.FIXTURES / "handout-steps.typ",
                     "--profile", "agent", "--format", "json", "--save-meta", meta,
                     "--input", "steps=" + select],
                    capture_output=True, text=True)
                self.assertEqual(proc.returncode, 0, helpers._process_output(proc))
                raw = json.loads(meta.read_text(encoding="utf-8"))
                buckets = helpers.sc.split_records(helpers.sc._values(raw))
                (record,) = buckets["layout"]
                self.assertEqual(record["extra"]["handout_steps"], steps)
                self.assertEqual(record["frame_count"], 3)
                self.assertEqual(record["page"], len(steps))
                self.assertEqual([f["step"] for f in buckets["frames"]], steps)
                reports = {r["id"]: r for r in json.loads(proc.stdout)["slides"]}
                metrics = reports[record["id"]]["metrics"]
                self.assertEqual([f["visible_objects"] for f in metrics["frames"]], steps)
                self.assertEqual(metrics["visual_coverage"], metrics["frames"][-1]["visual_coverage"])
                self.assertEqual(reports["<deck>"]["metrics"]["covered_pages"], len(steps))
                self.assertEqual(reports["<pixels>"]["diagnostics"], [])
