# Text scaling

What Carbide promises when the user raises the system text scale
(`MediaQuery.textScaler`), and how that promise is enforced.

## The policy

**Component chrome grows with its text.** Every spec height Carbon defines
(buttons 48px, fields 24/32/40/48px, tags 24px, table rows 24–64px, side-nav
rows 32px, the pagination bar 48px…) is implemented as a **minimum**, not a
ceiling. At scale 1.0 the content always fits inside the spec height, so
components render pixel-identical to the fixed-height interpretation; under
scaling the chrome grows downward instead of clipping glyphs.

This mirrors what Carbon itself does on the web: under browser zoom the
whole layout — chrome included — grows. Flutter's `textScaler` scales only
text, so the chrome must yield explicitly.

Corollaries:

- **No component clamps text scale.** Clamping
  (`MediaQuery.withClampedTextScaling`) would trade the user's legibility
  setting for our geometry, which is backwards. If a future component
  genuinely cannot grow (none today), the clamp must be documented on the
  component and justified here.
- **Widths are the host's contract.** Scaled text also grows horizontally.
  Components ellipsize where Carbon ellipsizes (button labels, tag labels,
  list-box values) and otherwise expect the host to provide width or a
  horizontal scroll — the gallery's pagination page is the reference
  pattern.
- **Icons and spacing tokens do not scale.** Only type scales; 16px icons
  and `$spacing-*` stay fixed, matching Flutter platform convention.
- **Component-fixed widths are minimums too.** Where Carbon fixes a width for
  its own content rather than the host's layout, the width grows with that
  content. The time picker's field (4.875rem, or 6.175rem while invalid or
  warned) grows by as much as an `hh:mm` value grows in `code-02`, so the
  value keeps the room the spec gives it at 1.0×. `CarbonTimePickerSelect` and
  the built-in period selector scale their width with the label type, and never
  below the width they have at 1.0×. Selects that do not fit beside the field
  continue on the next line.

### The 24px field size

`CarbonFieldSize.xs` leaves the least room of any field: 24px around an 18px
`body-compact-01` line, or 3px above and below the text. The line grows with
the scale and the field follows once the line no longer fits.

| Scale | Value line | `xs` field |
|---|---|---|
| 1.0× | 18px | 24px |
| 1.3× | about 23.4px | 24px |
| 2.0× | 36px | 36px |

The field starts growing at about 1.33×. Number-input steppers stretch to the
field height and stay 24px wide. The password toggle and the search buttons
stay 24px squares, centered on the line. Because targets do not grow with
text, `xs` stays below the 48px touch-target guideline at every scale; use
`CarbonFieldSize.lg` for touch.

`CarbonFileUploaderItem` rows follow the same table. An invalid `xs` row has no
padding around its filename, so it grows at the same point. The remove control
stays 24px square at every size, so `lg` does not enlarge that target.

## Enforcement

`test/scaling/carbon_text_scaling_test.dart` pumps every specimen in
`test/support/specimens.dart` at **1.3×** (the most common system
accessibility setting) and **2.0×** (the WCAG 1.4.4 requirement) and
asserts:

- the tree lays out without exceptions (overflow errors throw in tests);
- no `Text` or `EditableText` renders below one scaled line box, using resolved
  inherited styles, real font metrics and the effective scaler
  (`expectNoClippedTextAtScale` in `test/support/legibility.dart`).

The same file repeats the check at **320px**, the `sm` breakpoint, for the
responsive compositions in `test/support/narrow_specimens.dart`, in both
directions. There it also asserts that no text is cut off horizontally or
ellipsizes to nothing (`expectNoTextCutOffAtWidth`). Text in a horizontal
scroll view passes, because it stays reachable.

Most goldens stay at scale 1.0. A 1.3× text-input canary and the compact field
canvases in `test/scaling/scaled_fields_test.dart` pin the chrome that previously
clipped: small fields at 2×, fluid label/value stacks at 1.3× and 2×, and open
dropdown rows at 2×. Each field canvas covers four themes and both directions.
`expectThemeGoldens` accepts a `mediaQuery` override for these cases.

The field suite also opens dropdown, select, combo-box, multi-select and the
time picker's period select at both scales, in both directions. It checks
complete editable and option line boxes, popup viewport bounds, Escape
dismissal and unscaled icon artwork. The list-box fold remains bounded and scrollable as rows grow. Viewport
edge collisions and placement after resize are tracked separately in #335.

`test/components/form/field_size_xs_test.dart` checks each `xs` field at 1.3×
and 2.0×: the whole value line stays inside the field box, and a number
input's value, status icon, AI label and steppers never overlap.
`test/components/number_input/carbon_number_input_spacing_test.dart` repeats the
overlap check at every size, in both directions.
`test/components/file_uploader/carbon_file_uploader_test.dart` checks valid and
invalid file rows with a long name at every size and both scales. It also checks
that the drop zone grows past its 96px minimum when its label needs more lines.

`test/scaling/footer_scaling_test.dart` checks the modal and dialog footers up to
3.0×: every button label stays whole, and the buttons share the footer's height.

`test/scaling/batch_actions_scaling_test.dart` checks the data table's
batch-actions bar at 320px up to 3.0×. Buttons that do not fit beside the
selected count wrap below it. Only a visible bar makes room for the extra lines.

`test/scaling/time_picker_select_scaling_test.dart` checks that the time
picker's selects show their whole value up to 3.0×, default and fluid, and that
selects wrap below the field only when they do not fit beside it.

New components join the sweep by adding a specimen to
`test/support/specimens.dart` — the sweep, the RTL crash guard, and the
leak sweep all draw from that registry.

Content switchers preserve equal widths in bounded text compositions. A segment
reserves the larger of 32 scaled pixels and the measured `M…` label width
(in semibold for the low-contrast variant, whose selected label is semibold),
plus 32 px horizontal padding, its divider, and 24 px when an icon accompanies
text. If the host cannot fit that minimum for every segment, the same group
scrolls horizontally. Complete accessible names remain available, and keyboard
or accessibility focus reveals the whole segment. Density height grows by the
extra scaled text line; initial and externally controlled selection reveal the
current choice within the group without moving editor focus or page scroll.
Fitting unscaled and intrinsic icon-only layouts retain
their existing geometry. In particularly constrained layouts, applications can
also choose explicitly named icon-only switches for their view model.
