from __future__ import annotations

import os
import pathlib
import subprocess
import tempfile
import textwrap
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[1]
RENDERER = ROOT / "scripts" / "render-visuals"


FAKE_TYPST = textwrap.dedent(
    """\
    #!/usr/bin/env python3
    import os
    import pathlib
    import sys

    target = pathlib.Path(sys.argv[-1].replace("{p}", "1"))
    if target.name == os.environ.get("FAKE_TYPST_FAIL"):
        raise SystemExit(17)
    if target.name == os.environ.get("FAKE_TYPST_SKIP"):
        raise SystemExit(0)
    target.write_text("rendered", encoding="utf-8")
    """
)


def process_output(proc: subprocess.CompletedProcess[str]) -> str:
    return f"stdout:\n{proc.stdout}\nstderr:\n{proc.stderr}"


class RenderVisualsTests(unittest.TestCase):
    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.base = pathlib.Path(temporary.name)
        self.output = self.base / "visuals"
        self.output.mkdir()
        (self.output / "slides-sky-99.png").write_text("old", encoding="utf-8")
        (self.output / "keep.png").write_text("keep png", encoding="utf-8")
        (self.output / "keep.txt").write_text("keep", encoding="utf-8")

        fake_bin = self.base / "bin"
        fake_bin.mkdir()
        typst = fake_bin / "typst"
        typst.write_text(FAKE_TYPST, encoding="utf-8")
        typst.chmod(0o755)

        self.env = os.environ.copy()
        self.env["PATH"] = os.pathsep.join((str(fake_bin), self.env["PATH"]))

    def render(
        self,
        *,
        jobs: int | None = None,
        fail: str | None = None,
        skip: str | None = None,
    ) -> subprocess.CompletedProcess[str]:
        env = self.env.copy()
        if fail:
            env["FAKE_TYPST_FAIL"] = fail
        if skip:
            env["FAKE_TYPST_SKIP"] = skip
        cmd = [str(RENDERER), str(self.output)]
        if jobs is not None:
            cmd.extend(["--jobs", str(jobs)])
        return subprocess.run(
            cmd,
            cwd=ROOT,
            env=env,
            capture_output=True,
            text=True,
        )

    def test_success_replaces_the_complete_png_set(self) -> None:
        proc = self.render()

        self.assertEqual(proc.returncode, 0, process_output(proc))
        names = {path.name for path in self.output.glob("*.png")}
        self.assertEqual(
            names,
            {
                "layout-demo-1.png",
                "slides-sky-1.png",
                "slides-sunset-1.png",
                "theme-forest-1.png",
                "theme-graphite-1.png",
                "theme-midnight-1.png",
                "theme-sky-1.png",
                "theme-sunset-1.png",
                "theme-violet-1.png",
                "keep.png",
            },
        )
        self.assertEqual((self.output / "keep.png").read_text(encoding="utf-8"), "keep png")
        self.assertEqual((self.output / "keep.txt").read_text(encoding="utf-8"), "keep")

    def test_parallel_failure_does_not_publish_or_leave_staging(self) -> None:
        proc = self.render(jobs=3, fail="slides-sunset-1.png")
        self.assertEqual(proc.returncode, 17, process_output(proc))
        self.assertFalse(list(self.base.glob(".visuals.*")))
        self.assertEqual({p.name for p in self.output.iterdir()}, {"keep.txt", "keep.png", "slides-sky-99.png"})

    def test_parallel_render_matches_serial(self) -> None:
        def snapshot():
            return {p.name: p.read_bytes() for p in self.output.iterdir()}

        proc = self.render(jobs=1)
        self.assertEqual(proc.returncode, 0, process_output(proc))
        expected = snapshot()
        (self.output / "slides-sunset-1.png").unlink()
        proc = self.render(jobs=3)
        self.assertEqual(proc.returncode, 0, process_output(proc))
        self.assertEqual(snapshot(), expected)

    def test_invalid_jobs(self) -> None:
        for jobs in (0, -1):
            proc = self.render(jobs=jobs)
            self.assertEqual(proc.returncode, 2, process_output(proc))
            self.assertIn("--jobs", proc.stderr)

    def test_missing_render_is_reported_without_publishing(self) -> None:
        proc = self.render(skip="slides-sunset-1.png")

        self.assertEqual(proc.returncode, 1, process_output(proc))
        self.assertIn("render produced no pages for: slides-sunset-{p}.png", proc.stderr)
        self.assertNotIn("Traceback", proc.stderr)
        names = {path.name for path in self.output.glob("*.png")}
        self.assertEqual(names, {"slides-sky-99.png", "keep.png"})

    def test_failed_render_preserves_the_previous_png_set(self) -> None:
        proc = self.render(fail="slides-sunset-1.png")

        self.assertEqual(proc.returncode, 17, process_output(proc))
        names = {path.name for path in self.output.glob("*.png")}
        self.assertEqual(names, {"slides-sky-99.png", "keep.png"})
        self.assertEqual(
            (self.output / "slides-sky-99.png").read_text(encoding="utf-8"),
            "old",
        )
        self.assertEqual((self.output / "keep.png").read_text(encoding="utf-8"), "keep png")
        self.assertEqual((self.output / "keep.txt").read_text(encoding="utf-8"), "keep")


if __name__ == "__main__":
    unittest.main()
