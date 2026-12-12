from __future__ import annotations

import pathlib
import re
import shutil
import subprocess
import tempfile
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[1]
BUILDER = ROOT / "scripts" / "build-universe-package"

VALID_MANIFEST = """\
[package]
name = "xwysyy"
version = "0.4.0"
entrypoint = "xwysyy.typ"
license = "MIT"
disciplines = ["computer-science"]
compiler = "0.15.0"
exclude = []

[template]
path = "template"
entrypoint = "main.typ"
thumbnail = "thumbnail.png"
"""

VALID_README = """\
# xwysyy

```typst
#import "@preview/xwysyy:0.4.0": *
```

## License

[MIT](./LICENSE)
"""

PACKAGE_SUBPATH_README = (
    VALID_README + '#import "@preview/xwysyy:0.4.0/src/layout.typ": *\n'
)


def process_output(result: subprocess.CompletedProcess[str]) -> str:
    return f"stdout:\n{result.stdout}\nstderr:\n{result.stderr}"


class BuildUniversePackageTests(unittest.TestCase):
    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.base = pathlib.Path(temporary.name)
        self.repo = self.base / "repo"
        self.output = self.base / "package"

        files: dict[str, str | bytes] = {
            "LICENSE": "MIT\n",
            "README.md": VALID_README,
            "typst.toml": VALID_MANIFEST,
            "thumbnail.png": b"PNG",
            "xwysyy.typ": "",
            "src/main.typ": "",
            "template/main.typ": '#import "@preview/xwysyy:0.4.0": *\n',
        }
        for relative, content in files.items():
            path = self.repo / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            if isinstance(content, bytes):
                path.write_bytes(content)
            else:
                path.write_text(content, encoding="utf-8")

        target = self.repo / "scripts" / BUILDER.name
        target.parent.mkdir(parents=True)
        shutil.copy2(BUILDER, target)
        target.chmod(0o755)

        self.git("init", "--quiet")
        self.commit("fixture")

    def git(self, *args: str) -> None:
        subprocess.run(["git", "-C", self.repo, *args], check=True, capture_output=True)

    def commit(self, message: str) -> None:
        self.git("add", ".")
        self.git("-c", "user.name=Release Test", "-c", "user.email=release-test@example.invalid",
                 "commit", "--quiet", "-m", message)

    def build(self) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [str(self.repo / "scripts" / BUILDER.name), str(self.output)],
            capture_output=True,
            text=True,
        )

    def test_valid_package_is_published_after_verification(self) -> None:
        result = self.build()

        self.assertEqual(result.returncode, 0, process_output(result))
        self.assertIn("built @preview/xwysyy:0.4.0", result.stdout)
        self.assertIn("tree-sha256:", result.stdout)
        self.assertTrue((self.output / "xwysyy.typ").is_file())
        files = {
            path.relative_to(self.output).as_posix()
            for path in self.output.rglob("*")
            if path.is_file()
        }
        self.assertEqual(
            files,
            {
                "LICENSE",
                "README.md",
                "src/main.typ",
                "template/main.typ",
                "thumbnail.png",
                "typst.toml",
                "xwysyy.typ",
            },
        )
        self.assertEqual(list(self.base.glob(".package.staging-*")), [])

    def assert_rejected(self, relative: str, content: str, diagnostic: str) -> None:
        (self.repo / relative).write_text(content, encoding="utf-8")
        self.commit(f"change {relative}")
        result = self.build()
        self.assertEqual(result.returncode, 2, process_output(result))
        self.assertIn(diagnostic, result.stderr)
        self.assertNotIn("Traceback", result.stderr)
        self.assertFalse(self.output.exists())
        self.assertEqual(list(self.base.glob(".package.staging-*")), [])

    def test_invalid_manifest_table(self) -> None:
        template = VALID_MANIFEST[VALID_MANIFEST.index("[template]"):]
        self.assert_rejected("typst.toml", 'package = "invalid"\n\n' + template,
                             "[package] must be a table")

    def test_invalid_manifest_fields(self) -> None:
        for old, new, diagnostic in (
            ('entrypoint = "xwysyy.typ"', 'entrypoint = "/etc/passwd"',
             "package.entrypoint must be a relative package path"),
            ('disciplines = ["computer-science"]\n', "", "disciplines must be computer-science"),
            ('license = "MIT"', 'license = "MIT AND MIT-0"', "license must be MIT"),
            ('compiler = "0.15.0"', 'compiler = "0.15.1"',
             "compiler must be the tested minimum 0.15.0"),
        ):
            with self.subTest(field=old):
                self.assert_rejected("typst.toml", VALID_MANIFEST.replace(old, new), diagnostic)

    def test_readme_package_subpath_import_is_rejected(self) -> None:
        self.assert_rejected("README.md", PACKAGE_SUBPATH_README, "unsupported package subpath import")

    def test_repo_only_readme_command_is_rejected(self) -> None:
        for indent in ("", "  "):
            with self.subTest(indent=indent):
                readme = VALID_README + indent + "typst compile examples/demo.typ\n"
                self.assert_rejected("README.md", readme, "repo-only example command")


class RepositoryReleaseContractTests(unittest.TestCase):
    def test_single_license(self) -> None:
        self.assertEqual({path.name for path in ROOT.glob("LICENSE*")}, {"LICENSE"})

    def test_readme_quick_start_matches_compiled_fixture(self) -> None:
        readme = (ROOT / "README.md").read_text(encoding="utf-8")
        blocks = re.findall(r"```typst\n(.*?)\n```", readme, flags=re.DOTALL)
        matches = [block for block in blocks if "My Presentation Title" in block]

        self.assertEqual(len(matches), 1)
        fixture = (ROOT / "tests/fixtures/readme-quick-start.typ").read_text(
            encoding="utf-8"
        )
        self.assertEqual(matches[0] + "\n", fixture)


if __name__ == "__main__":
    unittest.main()
