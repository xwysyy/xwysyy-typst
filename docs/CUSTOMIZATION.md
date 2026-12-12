# CUSTOMIZATION - xwysyy Guide

This guide covers color themes, fonts, layout edits, touying options, and maintenance scripts. API signatures are in [USAGE.md](./USAGE.md).

## 1. Theme Colors

### Use A Built-In Theme

```typst
#show: xwysyy-pre.with(theme: "midnight", ...)
```

Built-in themes are defined in `src/themes.typ`:

- `sky`
- `sunset`
- `forest`
- `midnight`
- `violet`
- `graphite`

### Pass A Custom Theme Dictionary

Most users should pass a dictionary directly:

```typst
#let forest = (
  sea: rgb("#1f5d45"),
  sky: rgb("#a8d5ba"),
  skyll: rgb("#f5fbf7"),
  paper: rgb("#f7faf8"),
  page-fill: white,
)

#show: xwysyy-pre.with(theme: forest, ...)
```

The fields and their roles are listed in the [README theme table](../README.md#themes). Missing required fields fail compilation and name the missing field.

### Vendor A Theme Into The Package

If you maintain a private fork and want named themes, edit `src/themes.typ` and add a key to `themes`:

```typst
#let themes = (
  sky: (...),
  sunset: (...),
  forest: (...),
)
```

After changing built-in themes, run `scripts/check-theme-contrast`. Then push, wait for the visual-regression run, adopt its renders as the visual baseline with `scripts/adopt-baseline`, and run `scripts/gen-previews` to refresh the README previews from the adopted baseline.

### Theme Contrast

`scripts/check-theme-contrast` parses `src/themes.typ` by default. Pass another file path to test a temporary candidate:

```bash
scripts/check-theme-contrast
scripts/check-theme-contrast /tmp/themes-candidate.typ
```

- `paper` on `sea`
- header title (`sea`) on `page-fill` (falling back to white)

Each contrast ratio must be at least 4.5:1. The script requires the parsed fields `sea`, `paper`, and `page-fill`.

## 2. Fonts And Language

`xwysyy-pre` takes font and language parameters:

```typst
#show: xwysyy-pre.with(
  font: ("Libertinus Serif",),
  code-font: "DejaVu Sans Mono",
  lang: "en",
  ...
)
```

Defaults:

| Entry | `font` | `heading-font` | `code-font` | `lang` |
|-------|--------|----------------|-------------|--------|
| `xwysyy-pre` | `("Times New Roman", "Noto Serif CJK SC")` | `("Libertinus Sans", "Noto Sans CJK SC")` | `("Maple Mono", "Noto Sans Mono CJK SC")` | `"en"` |

`heading-font` is used by the open header on content slides. The CJK entries in the `code-font` default keep CJK text inside code on a real mono font instead of the Unifont bitmap fallback.

Typst web app users can pass fonts available in the web environment. CI isolates its fonts with `scripts/prepare-visual-fonts`. See section 8 for the same setup on Linux.

`outline-slide(title: auto)` follows `text.lang`: `zh` gives `目录`; other languages give `Contents`. A manual title always wins:

```typst
#outline-slide(title: [Agenda])
```

## 3. Aspect Ratio

```typst
#show: xwysyy-pre.with(
  aspect-ratio: "16-10",
  ...
)
```

`xwysyy-pre` maps this to touying page paper `presentation-<aspect-ratio>`.

## 4. Header And Footer

Content slide header and footer are the `header(self)` and `footer(self)` functions of `_kinded-slide` in `src/slides.typ`, which the public `xwysyy-slide` wraps. Edit them there; the source is the reference.

The header is open: the slide title is set in `heading-font`, bold, at 1.45em, colored `sea`, and sits over a full-width 0.12em rule filled with a gradient running from the title color through `sky` and fading to fully transparent at 92% of the width.

The header block has a 1.1em top inset, and the page top margin set in `xwysyy-pre` is 4.35em; change the two together. Because the margin is fixed, a long title shrinks to fit on one line, down to 0.65 of its size. The header measures the title at its final size, including any fixed-size runs. It exports the applied scale and whether the title fits horizontally and vertically as `<xwysyy-header>` telemetry, which the layout checker reports as `header_shrunk` / `header_overflow`; a customized header should keep emitting it.

The footer shows only the page number in the bottom-right corner, in `neutral-dark` at 0.9em.

## 5. Add A Slide Layout

New slide layouts should follow the existing pattern:

```typst
#let warning-slide(body) = touying-slide-wrapper(self => {
  self = utils.merge-dicts(
    self,
    config-page(fill: rgb("#ffe5e5"), margin: 0em),
  )
  touying-slide(self: self, align(horizon + center, body))
})
```

Use `utils.merge-dicts(self, config-page(...))` inside the wrapper. This avoids ghost slides in touying 0.8.

## 6. Show Rules

Show rules live in `src/elements.typ` inside `xwysyy-elements`.

Important split:

- `raw.where(block: true)` handles code blocks with `block(width: 100%)`
- `raw.where(block: false)` handles inline code with a `box` whose fill is painted with `outset: (y: 0.2em)`, so the chip does not push the code text below the surrounding baseline

Arrow substitutions use a single regex built from the ordered `arrows` dictionary. Put longer spellings before their prefixes. Include the en dash spelling of `-->` because Typst expands `--` in markup before show rules run. The first font family guard keeps inline and block code literal. Check the resulting math glyphs and both raw forms after editing the map.

## 7. Handouts, Speaker Notes, And pdfpc

`xwysyy-pre` forwards `..args` to touying, so handout mode, `#speaker-note`, second-screen notes, and pdfpc export work as in touying. See [USAGE §5 Handouts](USAGE.md#5-handouts) and [USAGE §6 Speaker Notes And pdfpc](USAGE.md#6-speaker-notes-and-pdfpc).

## 8. Visual Regression And Previews

Adopt a completed GitHub Actions render as the visual baseline. Without an argument the script takes the latest visual-regression run on the current branch and refuses it unless that run rendered the local `HEAD`; pass a run id to adopt a specific run:

```bash
scripts/adopt-baseline
scripts/adopt-baseline <run-id>
```

The README preview PNGs in `assets/` are copies of baseline pages, so they always show the CI font environment. After adopting a baseline that changes a preview page, copy them again (the page mapping lives in the script; update it when the example decks change their page order):

```bash
scripts/gen-previews
```

The adoption script checks PNG integrity, rejects duplicate filenames and requires all nine series with consecutive page numbers. It stages changes and rolls back failed replacements. A series may have fewer pages after a deliberate edit.

For local parity on Linux, use Bash with `curl`, `sha256sum`, `dpkg-deb` and `unzip`. Choose a new or empty directory for the verified font files. Typst still uses its embedded math fonts. Run the following from the checkout in a fresh shell.

```bash
fonts=$(mktemp -d)
scripts/prepare-visual-fonts "$fonts"
export TYPST_IGNORE_SYSTEM_FONTS=true TYPST_FONT_PATHS="$fonts"
```

The script downloads Noto CJK (including extra weights), Liberation Serif, DejaVu Sans Mono and Libertinus Sans from pinned archives and checks every SHA-256 digest. It leaves system fonts untouched. The Python tests and checker use only the standard library by default. Install Pillow in your Python environment to accelerate pixel checks.

To render locally, use `--jobs 3` for up to three concurrent compilers or omit it for serial execution. Both modes wait for successful renders before replacing any files. The comparison command fails on missing or empty directories.

```bash
scripts/render-visuals --jobs 3 /tmp/xwysyy-visual-current
scripts/compare-png tests/visual-baseline /tmp/xwysyy-visual-current --diff-dir /tmp/xwysyy-diffs
```

`render-visuals` passes `--input visual-ci=true`. The visual examples use the fixed date `2026-07-10` together with Liberation Serif, Noto Serif CJK SC, and DejaVu Sans Mono, so repeated renders have stable inputs. `render-visuals` builds the complete set in a temporary sibling directory and publishes it only after every compile succeeds. Publication replaces only the PNG families owned by the script and preserves unrelated files in the target directory.

Both GitHub Actions jobs use Ubuntu 24.04 and the minimum supported Typst compiler (0.15.0).

1. `render` compiles the example decks with default inputs before isolating fonts, enables the pinned fonts and Pillow, compiles the sky deck in handout mode, runs the Python regression tests, checks theme contrast, compiles the API fixtures and the missing-field error case, renders the visual set with up to three concurrent compilers, compares it against `tests/visual-baseline`, and uploads the current renders and diff images on failure.
2. `package-shape` reads the package version from `typst.toml`, stages the Universe package from `HEAD`, checks its file set, and compiles the template, the README quick start, and a `typst init` project through the package resolver.

Pure documentation pull requests are ignored by the visual workflow through `paths-ignore`.

## 9. Upgrade Checks

When changing `src/*.typ`, examples, template, themes, or scripts, run:

```bash
typst compile --root . examples/slides-sky.typ /tmp/slides-sky.pdf
typst compile --root . examples/slides-sunset.typ /tmp/slides-sunset.pdf
scripts/check-theme-contrast
scripts/render-visuals --jobs 3 /tmp/xwysyy-visual-current
scripts/compare-png tests/visual-baseline /tmp/xwysyy-visual-current
```

## 10. Universe Release Staging

The source repository is the authority for every published package version. Commit and validate release changes here before creating the `typst/packages` branch. The package copy must not receive manual fixes.

Build a package directory from a clean committed ref:

```bash
scripts/build-universe-package /tmp/xwysyy-universe-head --ref HEAD
```

For a release, create the `universe-X.Y.Z` branch from the validated `master` commit and build the final directory from it:

```bash
scripts/build-universe-package /tmp/xwysyy-universe-X.Y.Z --ref universe-X.Y.Z
```

The builder copies only the package files: the manifest, MIT license, English README, thumbnail, the `xwysyy.typ` entrypoint, `src/`, and `template/`. Development scripts, tests, examples, and internal documentation remain in the source repository. The builder rejects a dirty source repository, an existing output path, an output path inside this repository, malformed package metadata, and missing required files. Extraction and verification happen in a temporary sibling directory, so a failed build leaves no partial output. Its final line reports a tree SHA-256 for review.

Create one branch per package version in the `xwysyy/packages` fork, based on the current `typst/packages:main`. Copy the generated directory to `packages/preview/xwysyy/<version>/`, run package-check and consumer-boundary compilation there, then open the upstream pull request. Apply reviewer changes to this source repository first and regenerate the directory.
