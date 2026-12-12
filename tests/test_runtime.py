"""Exercise the template through its public facade with real Typst output."""
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
DECK = "tests/fixtures/runtime-checks.typ"


@unittest.skipUnless(shutil.which("typst"), "requires the Typst CLI")
class RuntimeChecks(unittest.TestCase):
    def run_tool(self, *args, status=0):
        result = subprocess.run(args, cwd=ROOT, text=True, capture_output=True)
        self.assertEqual(result.returncode, status, result.stderr or result.stdout)
        return result

    def test_tile_overflow_and_fixed_size_header(self):
        result = self.run_tool("scripts/xwysyy-check", DECK, "--format", "json", status=1)
        reports = json.loads(result.stdout)["slides"]
        diagnostics = {r["id"]: [d["type"] for d in r["diagnostics"]] for r in reports}
        self.assertIn("object_escapes_frame", diagnostics["stat@s1"])
        self.assertNotIn("object_escapes_frame", diagnostics["stat@s2"])
        self.assertIn("header_overflow", diagnostics["<headers>"])

    def test_unmeasurable_fields_and_exhausted_padding(self):
        with tempfile.TemporaryDirectory() as directory:
            for case, error in (("rule", "label renders empty"),
                                ("narrow-grid", "no room after padding"),
                                ("narrow-stat", "no room after padding")):
                with self.subTest(case=case):
                    result = self.run_tool("typst", "compile", "--root", ".", "--input",
                                           f"case={case}", DECK, Path(directory) / "out.pdf",
                                           status=1)
                    self.assertIn(error, result.stderr)

    def test_title_only_and_inline_dash_page_counts(self):
        for case, pages in (("empty-body", 1), ("dash", 2)):
            with self.subTest(case=case):
                result = self.run_tool("typst", "eval", "--root", ".", "--input", f"case={case}",
                                       "--in", DECK, "--format", "json",
                                       "query(<xwysyy-page>).map(m => m.value.page)")
                self.assertEqual(json.loads(result.stdout), list(range(1, pages + 1)))

    def test_overlapping_arrows_match_explicit_math(self):
        with tempfile.TemporaryDirectory() as directory:
            def render(reference):
                output = Path(directory) / f"{reference}.png"
                self.run_tool("typst", "compile", "--root", ".", "--input", "case=arrows",
                              "--input", f"reference={reference}", DECK, output)
                return output.read_bytes()

            self.assertTrue(render("false") == render("true"), "Arrow glyphs differ from math")
