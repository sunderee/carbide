# Upstream fidelity pipeline (W3)

Compares Carbide components against **real IBM Carbon** rendering, so divergence
from the source design system is caught — not just divergence from our own past
output (which the golden tests lock in) or from the SCSS spec (which the
spec-lock tests assert).

It has two phases:

## 1. Capture references (manual, needs network)

`capture_references.mjs` drives Playwright over the published Carbon React
Storybook and screenshots each story in [`stories.json`](stories.json), once per
theme (`white` / `g10` / `g90` / `g100`), into
`test/fidelity/references/<component>/<theme>.png`. A `manifest.json` records the
source URL, capture time, and per-story result.

Capture first observes the package version displayed by the deployed Welcome
story and requires it to match `tool/carbon_reference.lock.json`. It stages every
image in temporary storage and replaces repository images/manifest only after
the complete batch succeeds. The manifest records all capture versions and
SHA-256 image hashes. A missing/unknown version or partial capture fails.

```sh
# Local Playwright (simplest):
tool/fidelity/capture.sh

# Only new or changed stories; other references and provenance are kept:
ONLY=dialog,menu tool/fidelity/capture.sh

# Or fully hermetic, version-matched Docker image:
docker run --rm -v "$PWD":/work -w /work/tool/fidelity \
  -e HOME=/work/tool/fidelity -e OUT=/work/test/fidelity/references \
  -e ONLY="$ONLY" \
  --user "$(id -u):$(id -g)" \
  mcr.microsoft.com/playwright:v1.61.0-jammy \
  sh -c "npm ci || npm install; node capture_references.mjs"
```

The captured PNGs **are committed** — they are the ground truth the offline test
compares against. Re-run capture (and commit the diff) when you bump the
`documentation/carbon` submodule or add stories.

The offline freshness gate compares the authoritative lock and reference review
with the parent gitlink, so normal CI needs no Carbon checkout. Every batch must
use the same React major and be at most one minor behind the pin; newer minors
and unreviewed pin changes fail. Patch differences within a minor are allowed.
Run `dart run tool/check_reference_freshness.dart` and
`python3 tool/check_reference_images.py` before committing.

The first December 2026 batch recaptured the original 33 curated stories,
including the two loading animations, from the deployed 1.123.0 Storybook in one run. Each batch
records the version observed in the deployed Welcome story and must be reviewed
before its images are committed. When reviewing a batch, compare the new images
with the committed ones: unchanged story renders reproduce byte for byte, so
only changed stories and animation phases appear in the diff.

A second batch added 13 stories (#474): Dialog, UIShell, TimePicker, TextArea,
FileUploader, Menu, Popover, Toggletip, AILabel, ContainedList, PaginationNav,
IconButton and PasswordInput. It was captured in the Linux Playwright image
shown above, so later captures of these stories must use the same image to reproduce.
PageHeader has no curated story. The only
deprecated PageHeader story at 1.123.0 is a migration notice without the band
that `CarbonPageHeader` implements, and the compound header is tracked in #476.

## 2. Compare (offline, runs in CI)

[`test/fidelity/fidelity_test.dart`](../../test/fidelity/fidelity_test.dart)
renders the Carbide equivalent of each captured story (a builder keyed by the
same `component` slug) and writes a side-by-side
`Carbon | Carbide` image to `test/fidelity/comparisons/<component>_<theme>.png`.
CI uploads those as an artifact on every PR.

**This is a coarse drift gate over 46 curated default stories.** The metric is
mean absolute luminance difference on a 24×24 grid, not SSIM or pixel identity.
Each entry records all four measured Linux scores, their maximum, a stated
margin and a machine-readable rationale. Every rendered control also has a
size budget, and important controls have exact semantic-token colour and state
checks. Additional render tests cover focused/disabled Button chrome and an
invalid text-input border. Those checks protect small controls that the grid
can dilute or miss.

The gate guards the reviewed default compositions. It does not compare every
variant or establish complete Carbon parity. Known geometry differences and
limited reference crops remain explicit beside the corresponding baseline.
Other variants rely on the package's state matrices, spec locks, golden tests
and browser contracts until additional upstream stories are promoted.

## Matching fixtures

Each of the 46 entries records its pinned story source, capture viewport, root
bounds and audit finding in `stories.json`. The fixtures share their builders
with anatomy tests, so the comparison cannot silently substitute another
component or lose a selected/disabled state. The 1280×720 capture environment,
Plex typography, full story-root width and decorators are reproduced; reference
images remain unchanged when only a Carbide fixture is corrected.

Some stories paint outside `#storybook-root`, which can even be 0px tall. Their
fixtures set `clip`, the captured viewport rectangle, and `target`, the selector
that must be visible before capture. Dialog, UIShell, Menu and Popover use this.
A new overlay story should set a `clip`. Add any story that paints through the
Overlay to `fidelitySceneStories`, or the harness leaves the overlay out.

The existing Modal reference is a 48px story-root crop across the open dialog.
The harness also writes `modal_full_<theme>.png` for complete form review; the
cropped score alone cannot cover its body/footer. Closed Tooltip and Overflow
Menu icons can fall between the grid samples. An exact pixel-range nonblank
check keeps their renders honest; the coarse score needs structural checks for
those small controls. Comparison artifacts are written before drift assertions
so failed cases are available for review.

## Extending coverage

1. Add the component/story id and its `fixture` source, viewport, root bounds
   and audit finding to `stories.json` (ids are in Storybook's `index.json`).
2. Capture only the new or changed upstream story with `ONLY=<slug>`; preserve
   unchanged references.
3. Add its matching builder to `fidelityBuilders` in
   `test/fidelity/support/fixtures.dart` and independent anatomy/state checks.
4. Measure all four themes on Linux using the emitted `FIDELITY-SCORE` and
   `FIDELITY-SIZE` lines. Record the measured `baseline`, justified margin,
   threshold and `rationale`, plus actual control-size and relevant colour/state
   contracts. Review the side-by-side and browser captures before accepting it.
5. Update the expected curated-story count in the fixture and manifest checks.
   These checks intentionally reject a promotion without its complete contract.

## The three fidelity tiers (#230)

Not every component carries the same upstream guarantee — the tier is
explicit so nobody mistakes golden-only coverage for an upstream gate:

1. **Pixel-gated (icons + pictograms)** — every asset rendered through the
   production painter is compared against rsvg-rasterized upstream SVGs at
   ≤0.5% blurred-coverage mismatch, with a mutation guard, on every CI
   run. The strongest guarantee in the repo.
2. **Threshold-gated (components in `stories.json`)** — rendered beside a
   committed Carbon Storybook screenshot; the coarse luminance-grid diff
   must stay within the story's committed `threshold`. Measured budgets plus
   size/colour/state checks detect drift across renderers; they do not establish
   pixel identity. Calibrate from `max(per-theme Linux score) + stated margin`
   and update the recorded baseline when the reviewed fixture changes.
3. **Golden-only (everything else)** — Carbide compared against its own
   past output plus SCSS spec-locks. A systematic spec misreading is
   invisible here; promote components into tier 2 as stories are
   captured.

Reference freshness: `manifest.json` stamps the `@carbon/react` version
the live Storybook ran at capture; the fidelity suite warns when the
submodule pin drifts ≥2 minors ahead. Re-capture on submodule bumps
(the references currently target @carbon/react 1.123.0, matching the
v11.123.0 pin).

## Proving regression rejection

The suite contains permanent tests that render the promoted Button with a red
primary fill or an additional 64px of horizontal spacing, then require the
same colour/size checks to reject it. To see the affected story fail directly:

```sh
flutter test test/fidelity/fidelity_test.dart --plain-name 'fidelity: button' \
  --dart-define=FIDELITY_MUTATION=button-color
flutter test test/fidelity/fidelity_test.dart --plain-name 'fidelity: button' \
  --dart-define=FIDELITY_MUTATION=button-spacing
```

Both commands intentionally fail; normal runs omit the mutation define.
Neither command changes production source or upstream reference images.
