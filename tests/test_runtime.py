"""Exercise the template through its public facade with real Typst output."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "tests" / "fixtures"
DECK = FIXTURES / "runtime-checks.typ"


def diagnostics(slide):
    return [d["type"] for d in slide["diagnostics"]]


def metadata(path):
    raw = [v for v in json.loads(path.read_text(encoding="utf-8")) if isinstance(v, dict)]
    layouts = [v for v in raw if v.get("schema") == "xwysyy-slide-layout/v4"]
    frames = [v for v in raw if v.get("schema") == "xwysyy-frame/v2"]
    return layouts, frames


@unittest.skipUnless(shutil.which("typst"), "requires the Typst CLI")
class RuntimeChecks(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.tmp = Path(temporary.name)

    def run_tool(self, *args, status=0, source=None):
        result = subprocess.run(args, cwd=ROOT, input=source, text=True, capture_output=True)
        self.assertEqual(result.returncode, status, result.stderr + result.stdout)
        return result

    def check(self, deck, *args, status=1):
        result = self.run_tool(sys.executable, "scripts/xwysyy-check", deck,
                               "--input", "visual-ci=true", "--format", "json", *args, status=status)
        self.assertTrue(result.stdout, result.stderr)
        return {s["id"]: s for s in json.loads(result.stdout)["slides"]}

    def test_invalid_slides_panic(self):
        preamble = """\
#import "xwysyy.typ": *
#show: xwysyy-pre.with(theme: "sky", config-info(title: [P], author: " ", institution: " "))
= S
"""
        # Compile each invalid slide independently so one panic cannot mask another.
        for slide, message in (
            ('#duo-slide(title: [x], bottom: [b])', 'top is required'),
            ('#duo-slide(title: [x], top: [], bottom: [b])', 'renders empty'),
            ('#grid-slide(title: [x], columns: ([only one],))', 'at least 2 columns'),
            ('#stack-slide(title: [x], items: ([a], [b]), tuning: ("widht": 0.5))',
             'unknown tuning key'),
            ('#stack-slide(title: [x], items: ([a], [b]), tuning: ("width": 1.5))', 'outside'),
            ('#stack-slide(title: [x], items: (card([a], reveal-from: 0), [b]))', 'reveal-from'),
            ('#stat-slide(title: [x], stats: ((value: [38%]),))', 'metric'),
            ('#xwysyy-slide(title: [x], kind: "image")[not really an image page]',
             'kind is not a parameter'),
            ('#duo-slide(title: [x], top: visual([v], fit: "cover"), bottom: [b])', 'fit must be'),
            ('#grid-slide(title: [x], columns: (card(v(6em)), card(v(6em))))', 'no measurable width'),
            ('#stack-slide(title: [x], items: (card(line(length: 3cm)),))', 'no measurable height'),
            ('#focus-slide(title: [x], body: card([point], reveal-from: 2))', 'has no reveal steps'),
            ('#figure-slide(title: [x], fig: [figure body], takeaway: visual([t], fit: "stretch"))',
             'cannot be visual'),
            ('#sidebar-slide(title: [x], label: card([L]), body: [b])', 'not typed items'),
            ('#image-slide(body: [caption without an image])', 'img is required'),
            ('#stack-slide(title: [x], items: (plain([a], role: "decorative"),))', 'closed role set'),
            ('#stat-slide(title: [x], stats: (metric([], [label]),))', 'renders empty'),
            ('#stat-slide(stats: (metric([20], line(length: 2cm)),))', 'label renders empty'),
            ('#grid-slide(columns: ([Example],) * 14)', 'no room after padding'),
            ('#stat-slide(stats: (metric([1], [Count]),) * 14)', 'no room after padding'),
        ):
            with self.subTest(slide=slide):
                result = self.run_tool("typst", "compile", "--root", ".", "--diagnostic-format",
                                       "short", "-", self.tmp / "out.pdf",
                                       source=preamble + slide, status=1)
                self.assertIn("panicked with:", result.stderr)
                self.assertIn(message, result.stderr)

    def test_tile_overflow_and_fixed_size_header(self):
        reports = self.check(DECK)
        self.assertIn("object_escapes_frame", diagnostics(reports["stat@s1"]))
        self.assertNotIn("object_escapes_frame", diagnostics(reports["stat@s2"]))
        self.assertIn("header_overflow", diagnostics(reports["<headers>"]))

    def test_title_only_and_inline_dash_page_counts(self):
        for case, pages in (("empty-body", 1), ("dash", 2)):
            with self.subTest(case=case):
                result = self.run_tool("typst", "eval", "--root", ".", "--input", f"case={case}",
                                       "--in", DECK, "--format", "json",
                                       "query(<xwysyy-page>).map(m => m.value.page)")
                self.assertEqual(json.loads(result.stdout), list(range(1, pages + 1)))

    def test_overlapping_arrows_match_explicit_math(self):
        def render(reference):
            output = self.tmp / f"{reference}.png"
            self.run_tool("typst", "compile", "--root", ".", "--input", "case=arrows",
                          "--input", f"reference={reference}", DECK, output)
            return output.read_bytes()

        self.assertTrue(render("false") == render("true"), "Arrow glyphs differ from math")

    def test_custom_selections(self):
        for select, steps in (("1", [1]), ("1-2", [1, 2]), ("1,3", [1, 3])):
            with self.subTest(select=select):
                meta = self.tmp / f"steps-{select}.json"
                reports = self.check(FIXTURES / "handout-steps.typ", "--profile", "agent",
                                     "--save-meta", meta, "--input", "steps=" + select, status=0)
                (record,), frames = metadata(meta)
                self.assertEqual(record["extra"]["handout_steps"], steps)
                self.assertEqual(record["frame_count"], 3)
                self.assertEqual(record["page"], len(steps))
                self.assertEqual([f["step"] for f in frames], steps)
                metrics = reports[record["id"]]["metrics"]
                self.assertEqual([f["visible_objects"] for f in metrics["frames"]], steps)
                self.assertEqual(metrics["visual_coverage"], metrics["frames"][-1]["visual_coverage"])
                self.assertEqual(reports["<deck>"]["metrics"]["covered_pages"], len(steps))
                self.assertEqual(reports["<pixels>"]["diagnostics"], [])

    def test_demo_good_pages_pass_and_bad_pages_flagged(self):
        slides = self.check(ROOT / "examples/layout-demo.typ")
        good = [k for k in slides if k.startswith("good-")]
        self.assertEqual(len(good), 10)
        for k in good:
            self.assertEqual(slides[k]["diagnostics"], [], msg=f"{k}: {slides[k]['diagnostics']}")
        expected = {
            "bad-lowdensity": "low_density",
            "bad-smallfig": "low_density",
            "bad-imbalance": "column_imbalance",
            "bad-empty-card": "underfilled_card",
            "bad-overflow": "content_overflow",
            "bad-grid-overflow": "content_overflow",
        }
        for k, dtype in expected.items():
            types = diagnostics(slides[k])
            self.assertIn(dtype, types, msg=f"{k}: {types}")
        # coverage: every content page carries telemetry
        self.assertEqual(slides["<deck>"]["metrics"]["missing_pages"], [])
        # archetypes survive the pipeline
        self.assertEqual(slides["good-stat"]["archetype"], "stat")
        self.assertEqual(slides["good-figure"]["archetype"], "figure")

    def test_fit_states(self):
        meta_path = self.tmp / "fit-meta.json"
        slides = self.check(FIXTURES / "layout-fit.typ", "--save-meta", meta_path)
        types = {k: diagnostics(slide) for k, slide in slides.items()}
        self.assertIn("margin_squeeze", types["sidebar-tight"])
        self.assertIn("content_overflow", types["duo-overflow-starved"])
        self.assertNotIn("invalid_fit_state", types["duo-overflow-starved"])
        self.assertIn("gap_compressed", types["duo-compressed"])
        # the raw fit states, from the saved metadata
        layouts, _ = metadata(meta_path)
        states = {v["id"]: v["fit"]["state"] for v in layouts}
        self.assertEqual(states["sidebar-tight"], "tight")
        self.assertEqual(states["duo-overflow-starved"], "overflow")
        self.assertEqual(states["duo-compressed"], "compressed")

    def test_handout_coverage_gap_not_masked(self):
        for extra in ([], ["--input", "handout=true"]):
            with self.subTest(extra=extra):
                slides = self.check(FIXTURES / "layout-handout.typ", "--profile", "agent", *extra)
                self.assertIn(2, slides["<deck>"]["metrics"]["missing_pages"])

    def test_pixel_stage_catches_escape_and_edge(self):
        slides = self.check(FIXTURES / "layout-pixel.typ", "--pixels", "--ppi", "54")
        types = diagnostics(slides["<pixels>"])
        self.assertIn("render_telemetry_mismatch", types)
        self.assertIn("edge_ink", types)

    def test_adversarial_autoid_blank_frame_fails(self):
        slides = self.check(FIXTURES / "adversarial/autoid-blank-frame.typ", "--profile", "agent")
        all_types = [kind for slide in slides.values() for kind in diagnostics(slide)]
        self.assertIn("empty_frame", all_types)
        self.assertNotIn("orphan_frame", all_types)

    def test_adversarial_empty_stretch_fails_pixels(self):
        slides = self.check(FIXTURES / "adversarial/empty-stretch.typ", "--profile", "agent")
        self.assertIn("hollow_object", diagnostics(slides["<pixels>"]))

    def test_header_shrink_telemetry(self):
        slides = self.check(FIXTURES / "header-shrink.typ", status=0)
        self.assertIn("header_shrunk", diagnostics(slides["<headers>"]))

    def test_title_slide_date_override(self):
        result = self.run_tool("typst", "eval", "--root", ".", "--in",
                               FIXTURES / "title-date-override.typ", "--format", "json",
                               "query(<date-probe>).map(m => m.value)")
        self.assertEqual(json.loads(result.stdout), ["local"])


if __name__ == "__main__":
    unittest.main()
