# Contributing to Carbide

Thanks for your interest. Carbide aims for a faithful, well-tested Carbon port,
so contributions are held to a deliberately high bar.

## License

Carbide is licensed under the [Apache License, Version 2.0](LICENSE). By
opening a pull request you agree your contribution is licensed under those
terms.

## Ground rules

- **Base widgets only.** Do not import `package:flutter/material.dart` or
  `package:flutter/cupertino.dart` in `lib/`. Build from
  `package:flutter/widgets.dart`.
- **Fidelity to Carbon.** Port values and behaviour from the upstream sources in
  `documentation/` (tokens from `documentation/carbon/packages`, design guidance
  from `documentation/carbon-website`). Cite the source in the PR.
- **Tests are not optional.** See the definition of done below.
- **Strict analyzer.** `dart analyze` must report zero issues. Format with
  `dart format`.

## Workflow

1. Pick or open an issue; one component / token group per branch.
2. Branch from `master` (e.g. `feat/button`, `tokens/motion`).
3. Implement, document public APIs with `///`, and add tests.
4. Run the checks below locally.
5. Open a PR linked to the issue. CI must be green.

## Local checks

```sh
dart format --set-exit-if-changed .
flutter analyze
flutter test
```

### Coverage

CI runs the package suite with `flutter test --coverage` and gates on a
**90% line floor** via `dart run tool/coverage_gate.dart --floor 90`, which
also appends the percentage to the workflow job summary and uploads
`coverage/lcov.info` as an artifact. Run the same two commands locally to
reproduce the gate.

What the number means:

- The generated icon/pictogram registries
  (`lib/src/{icons,pictograms}/generated/`) are excluded from the
  denominator. Today they are const-only and emit no executable lines
  anyway; the exclusion keeps the number honest if codegen ever changes.
- Const-only foundations (`colors`, `typography`, `fluid_typography`,
  `fonts`) are invisible to lcov for the same reason — they are covered by
  value-equality tests but do not appear in the report.
- The floor is a **total**, not per-file. The gate prints every file under
  the floor as an informational tail; keep new components out of it.

### CI

The [gallery coverage report](docs/testing/gallery-coverage.md) classifies every
barrel export as a live page reference, a composition building block, or a
nonvisual API. Update `tool/gallery_coverage.json` when changing the public
surface or routes, then run `python3 tool/gallery_coverage.py`. CI checks the
policy and generated report with `--check`; a reasoned exemption describes a
discovery decision and does not claim visual parity for every variant.

PR CI, tag publication and publication rehearsal call the same
[`verify.yaml`](.github/workflows/verify.yaml) workflow on the **latest Flutter
stable**. Publication depends on its complete result, including gallery checks:

- **Format, analyze, test** — plus the coverage gate (above), the icon
  lockfile drift guard, and the dartdoc reference gate. Ubuntu only, so
  golden comparison is strict and authoritative.
- **Gallery — analyze & test** — the example app's suite + contact sheet.
- **Compiled gallery examples** — `python3 tool/generate_gallery_examples.py
  --check` rejects source-template drift; `python3 tool/check_gallery_examples.py`
  collects displayed examples and compiles them against the real package API.
  Run both after changing demo previews. Source templates come from the preview
  builders, with immutable snapshots of current demo fields. The separate Button
  configuration is checked across every enum/boolean combination. No sample
  depends on the gallery scaffold or knob helpers.
- **Consumer fonts** — the gallery's dependency manifest check and native glyph
  contract verify the package-qualified font names without test aliases. See
  [font resolution](docs/testing/font-resolution.md); real Plex VM goldens do
  not establish correct font selection in a consuming app.
- **Font provenance** — `python3 tool/check_font_provenance.py` hashes every
  file under `fonts/` against `tool/plex_fonts.lock.json` and requires the lock
  to name the `documentation/plex` gitlink. To update a font, copy the IBM/plex
  file unmodified, move the gitlink, update the lock entry and run the check
  with `--upstream` against an IBM/plex clone with full history (a blob-less
  clone is enough). Then run `python3 tool/documentation_facts.py`, update
  `NOTICE` and regenerate text goldens on Linux.
- **Browser component contracts** — the explicit `tool/pr_chrome_suites.json`
  subset runs in Chrome on every PR, including component focus, state,
  semantics, scaling, RTL and overlay lifetimes. It must cover every component
  family that imports a `lib/src/utils/native_*` bridge plus the high-risk
  interactive families pinned in `tool/run_pr_chrome.py`;
  `python3 tool/test_pr_chrome_suites.py` enforces both. Run
  `python3 tool/run_pr_chrome.py` locally with Chrome available. These are
  behavior checks: browser test fonts are placeholders and their pixels are
  excluded from golden comparison.
- **Native gallery browser** — every catalog route must render its registered
  page and preview in a release browser; the same job builds the deployed WASM
  configuration. Deployment downloads that verified artifact and depends on
  the complete verification result.
- **Native bridge contracts** — VM coverage cannot see the
  `native_*_web.dart` bridges, so the manifest's `nativeContracts` give every
  bridge at least one gallery contract in a real browser. They run in parallel
  shards (`gallery-web.yaml`), each keeping its debug/release mode inside the
  15-minute job limit. With chromedriver on port 4444, run one shard with
  `python3 tool/run_pr_chrome.py --native-shard focus`. A new bridge fails
  the manifest check until a contract names it.
- **Minimum SDK** — `tool/sdk_floor.py` cross-checks both independent packages
  (tested by `tool/test_sdk_floor.py`), installs their declared Flutter floor
  and verifies its bundled Dart version. Both packages are analyzed and tested
  at that floor (currently Flutter 3.50.4 / Dart 3.14.4); bump both pubspecs
  together. `tool/check_documentation.py` requires this citation to match.
  Release adoption guides keep the floor of their own release. Latest-stable
  jobs remain separate checks.
- **Strict package validation** — `python3 tool/release_verification.py dry-run`
  allows only Pub's complete ignored-reference-gitlinks warning. Additional
  warnings, hints, errors, unexpected paths or changed diagnostic text fail.
- **Motion policy source guard** — `python3 tool/test_motion_policy.py` and
  `python3 tool/check_motion_policy.py` enforce duration resolution and the
  documented loading/indeterminate-progress exceptions. See
  [loading accessibility](docs/patterns/loading.md#accessibility).
- **Publish rehearsal** (`publish-rehearsal.yaml`) — on PRs touching packaging
  inputs: the shared verification followed by a dry-run publication surrogate.
  It has no OIDC permission and never uploads a package.

Off-PR cadence: **OS matrix** is a broader scheduled canary
(`os-matrix.yaml`, weekly + on demand via
`gh workflow run os-matrix.yaml`) runs the full package suite on macOS and
Windows (text goldens get the lenient off-Linux bound), the dart:io-free
suites on the web platform (`--platform chrome`, goldens skipped), and the
gallery's `integration_test/` contracts driven in a real browser — the same
configuration the deployed gallery ships. The web run includes every
dart:io-free component test directory; `tool/platform_support.py` fails when
one is missing. Native web contracts other than the PR bridge shards run in
six parallel groups (gallery, lifecycle, data, controls, pickers,
preferences), each preserving its debug/release modes and limited to 15
minutes; the generator also rejects a bridge contract repeated there. A
failing group does not cancel the others, so the full matrix remains visible.
It also runs when its workflow changes. Its macOS/Windows hosts run widget
tests; they do not prove native Android/iOS runners. The PR Chrome subset,
native bridge shards, native route smoke and minimum-SDK jobs are in the
shared verification graph, so both publication and gallery deployment depend
on them. CI runs on all PR
bases, including stacked branches; branch-protection configuration is separate
from these workflow definitions.

### Accessibility gates

Two machine-checked gates back the DoD's accessibility bullet (#226):

- **Token-pair contrast** (`test/theme/contrast_test.dart`): every
  (foreground, background) token pairing components render is swept per
  theme against WCAG 2.1 — ≥4.5:1 for text, ≥3:1 for meaningful non-text.
  That includes the component pairs Carbon's SCSS draws for tags,
  notifications, the content switcher, support status icons, AI surfaces
  and the danger and ghost buttons, with translucent fills composited over
  their surface, on all four themes and their high-contrast adaptations.
  Exceptions are allowed only where Carbon itself is below AA (placeholder
  text is 40%-alpha by definition; the dark themes' `layer03` pairings;
  warning yellow, whose glyph carries a black inner path). They live in an
  allowlist that cites Carbon's DTCG theme tokens
  (`documentation/carbon/packages/themes/tokens`); a high-contrast theme
  inherits an entry only while its colors for that pair are unchanged. An
  entry whose pair starts passing again fails the sweep until removed. New
  tokens or new pairings belong in the sweep, not around it.
- **Guideline matchers**: each interactive component's test file calls
  `expectA11y(tester)` from `test/support/a11y.dart`, running Flutter's
  `androidTapTargetGuideline` (48×48dp) and `labeledTapTargetGuideline`.
  Carbon deliberately ships sub-48dp densities (fields are 40px, menu
  items 32px, tags 24px); where that makes the tap-target guideline
  unattainable at the default size, the test keeps the label check and
  carries a comment citing the SCSS size — never silently omit the gate.
  Composite components (modal, menu, data table, form, UI shell) also
  assert reading order via
  `tester.semantics.simulatedAccessibilityTraversal()`, in LTR and RTL. The
  `traversalLabels(tester)` helper returns the labels in that order.
- **Large sizes** (`test/accessibility/large_size_guidelines_test.dart`): a
  family that waives the 48×48dp target at a compact size runs the full
  `expectA11y(tester)` at a size of 48dp or more. A family Carbon never draws
  that large is listed there with its SCSS citation, and the test fails once
  it does reach 48dp.
- **High contrast** (`test/theme/high_contrast_test.dart`): each family in
  `test/support/high_contrast_families.dart` keeps its semantics and paints
  every text at 4.5:1 or better, with popups open. Its golden scenes are in
  `test/theme/high_contrast_goldens_test.dart`.

The family inventory in `tool/accessibility_inventory.json` distinguishes
interactive families from presentation-only primitives and split suites.
Run `python3 tool/check_accessibility_inventory.py` after changing tests.
Every guideline-axis override must have an adjacent reason and a pinned
`// a11y-exception: https://github.com/...` source citation (or a tracked issue).
A Carbon citation must name the `carbonCommit` in
`tool/carbon_reference.lock.json`; the check rejects any other SHA, so a
reference bump must re-point every waiver it keeps.
Larger densities must keep the full target check when they can satisfy it.

The labeled-target guideline inspects nodes that already have a tap action;
an action-less node can pass it. Assert the required activation/editing actions
and exercise callbacks independently. Disabled/read-only states must expose
their documented focus policy while preventing mutation. The shared family
matrix checks these states, including named icon controls, alongside each
component's behavior tests.

### Text scaling

Spec heights are **minimums**: chrome grows with text under
`MediaQuery.textScaler` instead of clipping, and no component clamps the
user's scale (policy + rationale in [docs/text-scaling.md](docs/text-scaling.md)).
The sweep in `test/scaling/` renders every specimen from
`test/support/specimens.dart` at 1.3× and 2.0× and fails on overflow or a
text squeezed below one scaled line box. Responsive components also run at
320px from `test/support/narrow_specimens.dart`, which additionally rejects
text cut off at the side. New components add a specimen to the registry; use fixed heights only as `minHeight` constraints.

### Reduced motion

Every animated component honors `MediaQueryData.disableAnimations`
(#235): decorative motion — entrances, folds, fades, hover fills, theme
crossfades — collapses to `Duration.zero`
(`MediaQuery.maybeDisableAnimationsOf(context) ?? false`, the toggle
pattern), while essential motion (the loading spinner, the indeterminate
progress sweep) keeps running because it communicates ongoing work; each
widget's doc states its decision. Tests pump with
`MediaQueryData(disableAnimations: true)` and assert the end state on the
next frame. Every animated component also carries a **motion-token
spec-lock** asserting its duration/curve equal the `CarbonDuration` /
`CarbonEasing` constants its SCSS cites — motion drift is invisible in
static goldens by construction.

### Leak testing

Portal owners must be classified in `tool/overlay_lifetimes.json` and exercised
by the parameterized open/close/dispose harness. Run
`python3 tool/check_overlay_lifetimes.py` after adding an overlay; see
[the lifetime contract](docs/testing/overlay-lifetimes.md) for delegated portals,
owned test resources and the leak-tracker oracle.

`LeakTesting.enable()` runs in `test/flutter_test_config.dart`, so **every
`testWidgets` case doubles as a leak test** (#234): an undisposed
`FocusNode`/controller or an overlay entry that outlives its trigger fails
the test that pumped it. Rules:

- Prefer fixing over ignoring; the only global ignores are
  `createdByTestHelpers` and the `Image` class (golden capture allocates
  `ui.Image`s inside the framework; nothing in `lib/` allocates one).
  Any new allowlist entry carries a justification comment.
- Test hosts that build an `Overlay` must create entries via
  `managedOverlayEntry` (`test/support/overlay_entries.dart`) — the
  entry's creator owns disposal, and a bare `OverlayEntry` in a host
  leaks by construction.
- `test/leaks/overlay_lifetime_test.dart` drives every popup component
  through open, close, and tear-down-while-open.

### Golden tests

The bundled IBM Plex fonts are loaded automatically for every test by
`test/flutter_test_config.dart`, so golden output uses real glyphs. Snapshot a
widget on all four themes at once with `expectThemeGoldens` from
`test/support/golden.dart`; baselines are written next to the test under
`goldens/<name>.<variant>.png`.

Generate or update baselines with `flutter test --update-goldens` and review the
images. A small tolerance (0.5%) absorbs sub-pixel anti-aliasing differences
between machines. Vector geometry renders identically across platforms, but
**glyph rasterization does not** (macOS CoreText vs Linux FreeType differ by
~8–9% of pixels on the same text), so text goldens are **Linux-authoritative**:

- Pass `containsText: true` to `expectThemeGoldens` for any snapshot that
  renders glyphs. The golden is named `<name>.text.<variant>.png`; the
  comparator checks it strictly (0.5%) on Linux and leniently (15%) elsewhere,
  so local macOS runs still catch gross errors without false failures.
- Generate text goldens with the **“Regenerate goldens” workflow**
  (`gh workflow run regenerate-goldens.yml --ref <branch>`), which runs
  `--update-goldens` on Linux and commits the result back to the branch. The
  bot commit does not retrigger CI; pull and push (or open the PR) afterwards.
- When the loose off-Linux path saves a text comparison, the comparator
  prints a loud `LOOSE text-golden tolerance applied` notice — treat a
  local off-Linux pass of a text golden as non-authoritative by definition.
- **Small-surface goldens** should pass `strict: true`
  (`<name>.strict.…png`, 0.05% bound): the default 0.5% is whole feature
  rows of pixels on a 32×32 tile.
- **DPR canaries** (`test/harness/dpr_canaries_test.dart`) render the
  hairline-heavy primitives through a 1.5× scale
  (`devicePixelRatio: 1.5`), pinning fractional-DPR anti-aliasing that
  1.0-DPR goldens cannot see. **Narrow-width goldens**
  (`test/harness/responsive_width_test.dart`) pin the 320px wrap/collapse
  behavior of the responsive components. Add to both when a new component
  is hairline-heavy or responsive.

### RTL goldens

`expectThemeGoldens` also takes a `directions` axis. The default `{ltr}`
keeps the golden count flat; pass `{ltr, rtl}` (or `{rtl}` alone) to
re-snapshot every theme under `Directionality(rtl)` as
`goldens/<name>[.text].<variant>.rtl.png`. Add `.rtl` goldens only for
components with direction-sensitive geometry — mirrored fills (slider,
progress bar), side accents (side nav, data table selection, tab
dividers), or overlay sides (submenus, overflow menus); direction-neutral
components stay LTR-only. The repo-wide RTL smoke canvas lives in
`test/rtl/carbon_rtl_test.dart` alongside the crash-guard sweep. Carbon
icons do not mirror — only layout does — except the handful upstream
itself flips (pagination carets, the submenu indicator).

### Icon fidelity sweep

Every icon asset is verified on every PR against committed rasterizations of
the **upstream SVGs** (`test/icons/references/`, produced by `rsvg-convert` at
2× scale — external ground truth, not our own renderer). The sweep
(`test/icons/icon_fidelity_sweep_test.dart`) renders each asset through the
production parser/painter and gates on **blurred-coverage mismatch ≤ 0.5%**
(ADR 0001). On failure, our renders are written to `test/icons/failures/` for
side-by-side comparison with the reference; fix the data (or regenerate after
a deliberate upstream bump) rather than loosening the gate.

When bumping the Carbon submodule, follow [docs/ICON_UPDATES.md](docs/ICON_UPDATES.md):
regenerate data + references, review the lockfile diff report, and commit it
all together — CI's drift guard rejects a bump without regeneration.

## Definition of done

A token group or component is done only when it has:

- All variants, sizes, and interaction states Carbon specifies.
- Correct rendering under all four themes (White, Gray 10, Gray 90, Gray 100).
- Accessibility: `Semantics`, focus traversal, keyboard handling.
- **State-matrix widget tests**, **golden tests**, and **semantics tests**.
- `///` documentation on public APIs with at least one example.
- Public symbols exported from `lib/carbide.dart`.

## Commit messages

Use clear, imperative messages (Conventional Commits encouraged:
`feat(button): …`, `tokens(motion): …`, `test: …`, `docs: …`).

## Releasing

Review the [0.5.0 adoption guide](docs/releases/0.5.0-adoption.md),
[release metadata decisions](docs/release-metadata.md), and checked parity,
platform, stability and README outputs before the version/tag steps below.
Keep the Unreleased changelog consistent with the final API and regenerate
Linux listing screenshots when their gallery inputs change.

Carbide publishes to [pub.dev](https://pub.dev/packages/carbide) automatically
from CI. The repository is a **trusted publisher** (pub.dev's OIDC flow), so
there are no long-lived credentials — a release is just a tag.

1. On `master`, bump `version` in `pubspec.yaml` and add a matching section to
   the top of `CHANGELOG.md`.
2. Commit (`chore(release): vX.Y.Z`) and merge to `master`.
3. Tag the release commit and push the tag:

   ```sh
   git tag vX.Y.Z      # must match the version in pubspec.yaml
   git push origin vX.Y.Z
   ```

The [`Publish to pub.dev`](.github/workflows/publish.yaml) workflow triggers on
any matching version tag. An explicit precondition requires the tag to equal
`v` plus the package version exactly, including prerelease/build suffixes.
The full shared verification must also pass. The publication job rechecks the
strict package dry-run before using `dart pub publish --force`; its OIDC token
is confined to that job. The tag pattern is also enforced on the pub.dev
trusted-publisher side.

We deliberately do **not** use pub.dev's reusable publish workflow: it checks
out with `submodules: false` and runs a strict dry-run that fails on the
expected "the `documentation/` submodules are excluded from the package"
warning. `--force` publishes through that warning (it is not an error).
The strict archive check runs in the shared gate, rehearsal and publication
runner. Its allowlist validates the complete diagnostic and exact known
gitlink paths, rather than accepting a log substring.

To prove dependency blocking safely, dispatch the rehearsal with
`gh workflow run publish-rehearsal.yaml --ref <branch> -f fail-closed-probe=true`.
The shared package verification deliberately fails; the publication surrogate
must be **skipped**, and a separate assertion checks both results. That run is
expected to conclude with failure. Run a normal rehearsal afterwards to verify
the successful path. Neither dispatch creates a tag or publishes to pub.dev.

**One-time setup (required for the action to work).** Automated publishing only
works once `carbide` is registered as a trusted publisher: on pub.dev →
*Admin → Automated publishing*, enable GitHub Actions for repository
`sunderee/carbide` with tag pattern `v[0-9]+.[0-9]+.[0-9]+*`. Until that
is configured, `dart pub publish` falls back to interactive auth and the action
hangs.

### Publishing manually

The OIDC action is the normal path, but you can always publish by hand from a
clean checkout — useful for the very first release of a new package (pub.dev
can only configure a trusted publisher for a package that already exists):

```sh
dart pub publish        # authenticates via your pub.dev account in a browser
```

### Carbon reference generation

For Carbon reference bumps, run the nonmutating generator checks and independent
token readers described in [token verification](docs/testing/token-verification.md).
The Carbon reference generation workflow checks token output before a bump can
merge; update generated files and artwork locks explicitly and review the diff.

### Reference freshness

`dart run tool/check_reference_freshness.dart` runs on every PR without a Carbon
checkout. The committed reference lock must match the parent gitlink, and the
manifest must record a review against that exact pin. Every capture batch needs
a version, date and provenance; no newer batch can hide an older stale one.
The allowed window is the same React major and at most one minor behind the pin.
Captures from a newer minor fail. Patch releases within that minor are allowed.

After staging a Carbon gitlink bump, run
`python3 tool/update_carbon_reference.py --tag <release-tag>`, then capture and
review references. The capture tool observes the deployed Welcome story's
package version and requires it to match the pin; it never guesses from npm
latest or writes a null version. A failed/incomplete batch remains in temporary
storage and cannot replace repository references. Review all changed images and
commit their manifest together. `python3 tool/check_reference_images.py` checks
the recorded image hashes.

Retained animation frames keep their original capture version/date. They can
remain within the window only after a documented review of the current default
story, component and styles; updating the pin alone fails. The current two
loading captures retain the 1.117 phase, while their default source/selector
behavior has been reviewed against 1.118. See
[the capture pipeline](tool/fidelity/README.md) for historical version limits.

### Public surface and layout specimens

Every declaration exported from `lib/carbide.dart` is inventoried in
`tool/public_surface.json`. Run `python3 tool/test_public_surface.py` and
`python3 tool/public_surface.py --check` when changing exports or specimens.
Review the classification rather than updating the inventory blindly. Visual
families need representative scaling/RTL builders and open-state actions where
popup geometry differs. See [the specimen policy](docs/testing/public-surface.md)
for the coverage contract and Chrome font limitations.
