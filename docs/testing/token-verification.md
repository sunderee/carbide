# Checking generated Carbon tokens

Every `generate_carbon_*` script supports `--check`. It reads the pinned Carbon
checkout, prepares its normal output, formats Dart artifacts in a temporary
directory using the package's declared language floor, and compares the result
with the committed files. A difference, missing output or obsolete generated
bucket fails without modifying the repository. Ordinary generation uses the
same deferred output and formatting path, then writes the artifacts.

The checks cover palette colors, semantic themes, fixed/fluid typography, fixed
and fluid layout, grid breakpoints, motion durations/curves, icons and pictograms.
Fixed layout and motion retain the surrounding handwritten API helpers; their
constant declarations must exactly match the upstream token family. Unknown
units, breakpoint expressions, source structures or public-family additions
fail for review.

Carbon v11.119 moved the color, theme, layout and motion sources from
`packages/<package>/src/dtcg/*.json` to DTCG 2025.10 files under
`packages/<package>/tokens/`. The generators parse the DTCG 2025.10 shapes:
sRGB color objects (by `hex`), the theme files listed by
`themes/tokens/themes.resolver.json`, JSON-pointer `$ref` colors with their own
`alpha`, `{value, unit}` dimensions, and `number` tokens with the
`com.ibm.carbon` layout unit `vw`. They ignore the experimental v12 tokens in
`themes/tokens/next/`. They never read the legacy `src/dtcg` files: a package
without a `tokens/` source fails generation instead of falling back.
`tool/test_carbon_generation.py` covers these shapes with fixtures that run
without the submodule.

Run all checks with Flutter's `dart` on `PATH`:

```sh
git submodule update --init documentation/carbon
for family in colors themes type fluid_type layout motion icons pictograms; do
  python3 "tool/generate_carbon_${family}.py" --check
done
for family in colors themes type layout motion; do
  python3 "tool/check_upstream_${family}.py"
done
```

The Carbon reference generation workflow fetches only the Carbon submodule and
runs this on reference/generator/token PR changes. Normal CI also runs the guard
regressions without requiring a reference checkout. Icon/pictogram lock metadata
records the source commit, so changing the Carbon gitlink requires relocking even
when the artwork itself did not change. Reference-image freshness is checked
separately from token generation.

Regeneration consistency cannot establish that a parser is correct: the same
parser can generate matching wrong implementation and test values. Each token
family therefore has an independent reader that compares the generated Dart
constants with upstream through code of its own. The readers share only
`tool/independent_readers.py`; none imports a generator, `generation_check` or
a generated Dart test, and `tool/test_upstream_tokens.py` enforces that. They
evaluate the Dart source numerically (palette references, `_alpha`, aliases,
`TextStyle` arguments) rather than comparing generator output strings, and
they fail closed on any unknown source shape.

| Reader | Upstream source | Dart checked |
| --- | --- | --- |
| `check_upstream_colors.py` | `@carbon/colors` JS public-API snapshot | `CarbonColors` |
| `check_upstream_themes.py` | `themes/tokens/` DTCG 2025.10 files listed by `themes.resolver.json`, plus `colors/tokens/colors.tokens.json` | the four `CarbonThemeData` themes, their brightness and the constructor's light/dark component defaults |
| `check_upstream_type.py` | `@carbon/type` Jest snapshots (scale, weights, printed styles), the type styles and `breakpoints` re-exported in the `@carbon/themes` JS snapshot, and the `@carbon/type` SCSS alias declarations | `CarbonTypeScale`, `CarbonFontWeight`, `CarbonTypeStyles`, `CarbonFluidTypeStyles` |
| `check_upstream_layout.py` | `layout/tokens/layout.tokens.json`, plus breakpoints from the `@carbon/layout` JS snapshot | spacing, container, size and icon-size constants, `CarbonSpacing.steps`, `CarbonFluidSpacing`, `CarbonBreakpoint` |
| `check_upstream_motion.py` | `motion/tokens/motion.tokens.json` | `CarbonDuration`, `CarbonEasing` |

The theme reader resolves colors from their sRGB `components`, while the
generator reads `hex`; a token whose two forms disagree fails. Following DTCG
2025.10, a color built from `$ref` pointers is opaque unless it names its own
`alpha`. `@carbon/type` publishes no DTCG tokens, so its reader uses Carbon's
JavaScript exports instead of the `styles.ts` source the generators parse. A
style without `font-family` or `font-weight` inherits Carbon's body reset
(IBM Plex Sans, regular). The layout reader takes breakpoints from the
`@carbon/layout` JavaScript exports, while the generator reads `@carbon/grid`
SCSS, so the two upstream packages must agree. A new upstream layout group
fails until it is ported or listed as out of scope; a new type style export
fails until it is ported.

No reader reads the legacy `src/dtcg` files. The Jest snapshots come from
Carbon's own build and test pipeline. These comparisons catch our parser
mistakes but cannot prove that an upstream snapshot is current.

Binary golden/reference capture and locale-font fixture tools have separate
reviewed generation workflows. They do not generate the Carbon token families
checked here. Linux remains the golden authority.
