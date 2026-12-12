# xwysyy-typst

A personal Typst slide template with a Universe package, examples, and a semantic layout layer. `xwysyy.typ` is the public facade over `src/`; the theme derives from Carlos-Mero/may and uses touying.

## Read for the task

- Before generating slide content or changing the layout/checker, read [docs/LAYOUT.md](docs/LAYOUT.md). It defines typed items, component APIs, telemetry, diagnostics, and the generation contract.
- Before changing a public API or authoring examples, read the relevant sections of [docs/USAGE.md](docs/USAGE.md).
- Before changing themes, fonts, headers, show rules, visual baselines, or release packaging, read the corresponding sections of [docs/CUSTOMIZATION.md](docs/CUSTOMIZATION.md).
- [README.md](README.md) and [README-zh.md](README-zh.md) are the user-facing entrypoints. [docs/THEME-GENERATOR.md](docs/THEME-GENERATOR.md) is the custom-theme prompt.

## Generating slides

Use semantic components for body pages. Leave spacing and positioning to the component; do not hand-write large `v(...)` gaps, absolute positions, `place`, `align(bottom)`, or stacks of unconstrained body blocks. Do not change `tuning`: numeric fine-tuning is reserved for humans and is an error under the agent profile.

Choose the component by the content relationship:

| Content | Component |
| --- | --- |
| Figure above explanation | `duo-slide` |
| One sparse conclusion | `focus-slide` |
| Peer columns | `grid-slide` |
| Vertical sequence | `stack-slide` |
| Left/right contrast | `compare-slide` |
| Row of numbers | `stat-slide`, with `metric(value, label)` entries |
| Figure, caption, and takeaway | `figure-slide` |
| Narrow label beside content | `sidebar-slide`, with plain content, not `textbox` |

Use `visual(...)` explicitly for slot-filling visuals, such as `visual(image("fig.png", width: 100%, height: 100%, fit: "contain"))`. Use `image(width: 100%)` for intrinsic-size images. Percentage-sized content in a text slot has no measurable width and panics. Fill required slots with real content, not spacers, empty strings, bare rules, `hide(...)`, or empty stretch visuals.

For stepwise reveal use `reveal: true` or explicit `reveal-from`; explicit steps take precedence. `focus` and `sidebar` have no reveal sequence. Do not put `#pause`, `#meanwhile`, or global `#uncover` inside component content. `xwysyy-slide` has no `kind` parameter; title/outline and other exempt pages use their dedicated layouts.

After compiling, run:

```bash
scripts/xwysyy-check <deck.typ> --profile agent
```

The agent profile includes pixel cross-validation. Fix diagnostics according to their `action`, rerun after changes, and inspect the rendered slides. `report_bug` diagnostics identify exporter/telemetry defects and must not be silenced by editing content. Components guarantee spacing; the checker judges overflow, content sufficiency, imbalance, and telemetry integrity. Symmetric whitespace on a focus page is intentional. Full diagnostics and examples are in the required LAYOUT document.

## Maintaining the template

| Area | Source |
| --- | --- |
| Theme fields, validation, runtime color state | `src/themes.typ` |
| `xwysyy-elements`, `info`, `textbox` | `src/elements.typ` |
| Slide entry, header/footer, dedicated slide layouts | `src/slides.typ` |
| Semantic components and telemetry export | `src/layout.typ` |
| Geometry checks and pixel QA | `scripts/slide-check.py`, `scripts/xwysyy-check` |
| Release metadata and scaffold | `typst.toml`, `template/main.typ` |

Keep these implementation constraints:

- Themes require `sea`, `sky`, `skyll`, `paper`, and `page-fill`. Changes must stay consistent with `config-colors` in `xwysyy-pre` and runtime `_theme-state`; the header font is carried in `config-store`.
- Theme entry functions use the `xwysyy-` prefix; general helpers such as `title-slide` and `textbox` retain their unprefixed names. Current package dependencies are touying and physica; evaluate existing Typst/source capabilities before adding another package.
- Use `author: " "` for an empty author. `config-info(author: [])` fails touying's type check.
- Slide wrappers merge `config-page` with `utils.merge-dicts`; nesting `show: touying-slides.with(...)` creates ghost slides. Do not wrap the call that produces a semantic slide in `context {}`; apply context-dependent styling inside its content.
- Header inset and top page margin must change together, and customized headers must keep emitting telemetry. Header/footer values and editing instructions live in CUSTOMIZATION.
- Block and inline raw code use separate show rules; check both when changing code styling. Arrow replacements enter math mode, keep longer patterns before shorter ones, and preserve literal code content.

## Verification

For changes to the facade, runtime source, examples, or template, compile both theme demos:

```bash
typst compile --root . examples/slides-sky.typ /tmp/slides-sky.pdf
typst compile --root . examples/slides-sunset.typ /tmp/slides-sunset.pdf
```

For theme, script, or preview changes, also run:

```bash
scripts/check-theme-contrast
scripts/render-visuals /tmp/xwysyy-visual-current
scripts/compare-png tests/visual-baseline /tmp/xwysyy-visual-current
```

For semantic-layout or checker changes, run:

```bash
scripts/xwysyy-check examples/layout-demo.typ
python3 -m unittest discover -s tests
```

The layout demo deliberately contains bad pages, so its checker exits nonzero. Preserve all good-page passes and all intended bad-page detections; the regression tests cover fit states, panic fixtures, handouts, and pixel checks. Threshold changes must use real measurements and retain those expectations. Before release, also run `scripts/xwysyy-check examples/layout-demo.typ --pixels`.

Visual baselines come from the CI font environment. Local font fallback can produce differences, so inspect their cause and do not adopt local renders as the baseline. After an authorized push, adopt the matching completed CI run with `scripts/adopt-baseline`, review the images, and check the README preview page mapping in CUSTOMIZATION. Both READMEs reference baseline images at the release tag directly.

## Documentation and releases

Update the existing canonical documents with the affected contract:

- Public API: README component reference and USAGE; semantic APIs and telemetry also update LAYOUT.
- Theme fields: both README theme tables, USAGE, and THEME-GENERATOR.
- Show rules: USAGE; maintenance/CI commands: CUSTOMIZATION.
- Example page order: preview mapping and README previews after adopting the CI baseline.
- Releases: `CHANGELOG.md`, `typst.toml`, template import version, and version tag.

The root MIT license covers the repository, Universe package, and template. Keep the upstream attribution and single license; do not introduce MIT-0, a second license, or a template exception.

`master` is the development and release authority. Release staging uses `universe-X.Y.Z` from a validated master commit and `scripts/build-universe-package <output> --ref universe-X.Y.Z`; the package PR receives the generated allowlist only. Development scripts, tests, docs, and examples stay in this repository. General reviewer fixes go to master before regeneration; official-repository-only changes stay on the PR branch. Follow CUSTOMIZATION for release staging. Keep the manifest's minimum `compiler` version equal to every workflow job's `typst-version`, including the default-input compile before CI installs fonts.
