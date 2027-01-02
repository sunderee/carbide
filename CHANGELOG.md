# Changelog

## Unreleased

- `CarbonMenu` shows checkmarks and icons in separate columns, as in Carbon
  (#538). A menu with both indents its labels by 24px more. A menu with
  checkmarks but no icons is at least 160px wide instead of 192px.
- `CarbonMenuItemSelectable` gains `icon` and `shortcut` (#538).
- A focused menu row shows only the focus outline, without a fill, text color
  change or inner ring (#538). A focused danger row keeps its red fill. This
  also applies to the menus of `CarbonOverflowMenu`, `CarbonMenuButton`,
  `CarbonComboButton`, `CarbonContextMenu` and `CarbonHeaderMenu`.
- Selectable and radio menu items scroll into view when they get keyboard focus
  (#623).
- Arrow keys, Home and End follow the visual order after rows are added to an
  open `CarbonMenu` (#624).
- Assistive technology reads the `shortcut` of a menu item as its hint (#625),
  and an item with a submenu as expanded or collapsed (#627).
- The border of a `CarbonMenu` is outside its surface, where filled rows no
  longer cover it (#626).
- Escape in a submenu closes only the submenu and focuses its parent item
  (#628). It closed the whole menu.
- `CarbonFileUploaderButton` no longer shows an add icon, as in Carbon (#537).
  Its size is unchanged, except for the ghost kinds, which are 24px narrower.
- `CarbonFileUploaderDropContainer` and `CarbonFileUploaderItem` are at most
  320px wide (#614). They filled the available width. A parent that forces a
  width, such as a stretched `Column`, still overrides this.
- A `CarbonFileUploaderDropContainer` or a file's remove control that is disabled
  or has no callback is no longer a Tab stop (#613). Enabled ones now report
  keyboard focus to assistive technology.
- `CarbonFileUploaderDropContainer` has Carbon's link-colored label (#615). Hover
  and focus underline it and draw the focus outline, a press underlines it, and a
  disabled zone ignores `dragOver`. The outline of the zone and of the remove
  control has no inner ring.
- `CarbonFileUploaderDropContainer` grows when its label needs more than 96px,
  such as with large text (#616). The label was cut off.
- The remove control of a `CarbonFileUploaderItem` no longer draws a focus ring
  without focus after `status` changes (#619), and it keeps keyboard focus when
  `invalid` changes (#622).
- A `CarbonFileUploaderDropContainer` or a file's remove control without a
  callback shows the basic cursor instead of the click cursor (#621).
- Disabling a `CarbonCopyButton` or `CarbonCopy` during a press no longer throws
  (#617).
- Disabling a hovered `CarbonCopyButton` or `CarbonCopy` closes its tooltip and
  ends the hover (#620). The tooltip stayed open.
- `CarbonPaginationNav` marks the current page with Carbon's centered 16x4px bar
  instead of a 2px line across the button, and its overflow ellipsis is
  horizontal (#536). With `disableOverflow`, assistive technology reads the
  ellipsis as a disabled "More pages" button. Tests that look for the `…` text
  or the `overflowMenuVertical` icon need `overflowMenuHorizontal`.
- `CarbonPaginationNav` shows fewer items on viewports of at most 320px: 4 for
  `lg`, 5 for `md` and up to 7 for `sm` (#605). It overflowed the screen. An
  `itemsShown` below 4 uses the same counts instead of always 5.
- `CarbonPaginationNav` page numbers have 4px side padding and the letter
  spacing of `body-compact-01` (#606). Buttons grow for wide numbers.
- `CarbonPaginationNav` announces "Page 3 of 25" when the page changes (#607).
- `CarbonPaginationNav` calls `onChange` when the current page is tapped, as in
  Carbon (#610). It did so only with `loop`, which now only affects the arrows.
- `CarbonPaginationNav` keeps the visible pages in place until the current page
  would be hidden (#611). It centered the current page on every change, which
  moved buttons under the pointer and keyboard focus to another page.
- `CarbonPaginationNav` moves focus to the current page when the focused
  overflow disappears, such as after choosing page 2 from it (#612). Focus left
  the control.
- Assistive technology reads the triggers of `CarbonOverflowMenu`,
  `CarbonMenuButton`, `CarbonComboButton`, the `CarbonPaginationNav` overflow
  and the `CarbonPageHeader` action overflow as expanded or collapsed (#608).
- `CarbonIconButton` shows Carbon's compact icon tooltip (#535). The bubble of a
  one-line label is 22px tall instead of 52px, with `body-compact-01` text and an
  8x4px caret, 8px from the button. The new `CarbonTooltip.icon` constructor
  gives other icon-only controls the same tooltip, and `CarbonTooltip.padding`
  changes its padding. `CarbonPopover` gains `offset` and `caretSize`.
- `CarbonPaginationNav` arrows, `CarbonHeaderGlobalAction`,
  `CarbonDialogCloseButton` and `CarbonExpandableSearch` use the compact tooltip
  too (#598). Truncated `CarbonTreeView` labels use its caret, gap and text
  style, and keep 16px padding as in Carbon. The tooltips of the arrows and the
  dialog close button hide after 100ms instead of 300ms.
- Activating a `CarbonIconButton`, a `CarbonPaginationNav` arrow or a
  `CarbonDialogCloseButton` hides its tooltip until the pointer or focus returns
  (#599). It stayed open.
- `CarbonTooltip` no longer casts a shadow (#600), and is 12px from its trigger
  instead of 10px (#601).
- `CarbonToggletip` has Carbon's inverse surface: dark on light themes and light
  on dark themes, without a shadow (#602). Text without a color, links and focus
  rings inside it use the inverse tokens. Content that sets its own color needs
  an inverse one: remove the color, or replace `textPrimary` with `textInverse`.
  `CarbonHeading` now keeps the color of its `style`, so it can do the same. The
  surface is at most 288px wide instead of 368px, and 13px from its trigger
  instead of 10px. The callout of `CarbonAILabel` is also 13px away.
- The caret of a start- or end-aligned `CarbonPopover` stays on a surface that is
  too short to reach the centre of its trigger (#603). It was drawn beside the
  surface.
- Tab and Shift+Tab in an open `CarbonOverflowMenu`, `CarbonMenuButton` or
  `CarbonComboButton` menu close it and return focus to the trigger, as in
  Carbon (#597). Focus moved through the items and into the page, and the menu
  stayed open.
- `CarbonHeader` matches Carbon's interaction states, spacing and menu behavior
  (#589).
  - `CarbonHeaderGlobalAction` icons are `icon-secondary` at rest, and
    `icon-primary` when hovered, pressed or active. The icon of
    `CarbonHeaderMenuButton` stays `icon-primary`, as in Carbon.
  - An active action, including an open menu button, has a `layer` background
    with a 1px `border-subtle` on both sides instead of `background-active`.
  - Links and actions use `background-active` while pressed.
  - The selected underline of a link is 3px instead of 2px. It and the hover
    background no longer cover the bottom border of the header (#592).
  - An open `CarbonHeaderMenu` has a `layer` background, and is underlined only
    when `selected`. Assistive technology reads its trigger as expanded or
    collapsed, and no longer as selected because it is open.
  - Escape and choosing an item return focus to the trigger of a
    `CarbonHeaderMenu` that was opened with the pointer. Tab closes the menu and
    continues with the next element, in the header or after it, and Shift+Tab
    returns to the trigger. The menu also closes when focus moves elsewhere
    (#593).
  - `CarbonHeaderGlobalAction` shows its `label` in a tooltip on hover and focus,
    until it is activated. Assistive technology still reads the label once. Tests
    that use `find.text` can now match the tooltip. There is no tooltip without
    an `Overlay` ancestor (#594).
  - The name and links reserve Carbon's 2px border, so each is 4px wider, and use
    its tighter letter spacing (#591). `CarbonHeaderName` fills the 48px bar, and
    starts 8px instead of 16px after a menu button (#592, #596).
  - `CarbonSkipToContent` is 48px tall with a 4px focus border and
    `text-secondary` text (#595).
- `CarbonHeader` matches Carbon's navigation and action icons (#534).
  - `CarbonHeaderMenu` shows a dropdown chevron after its label, which turns over
    while the menu is open.
  - A 24px divider separates `CarbonHeader.navigation` from the header name. It
    is absent without navigation and below `lg`. From `md` up, the trailing
    padding of `CarbonHeaderName` grows from 16px to Carbon's 32px.
  - Navigation links use `text-secondary`, and `text-primary` when hovered or for
    the selected page. They were always `text-primary`.
  - `CarbonHeaderGlobalAction` and `CarbonHeaderMenuButton` draw 20px icons
    instead of 16px. Their 48px targets are unchanged.
- A `CarbonDialog` or `CarbonModal` that is open inside another one fades out
  with it (#586). The nested surface, its backdrop and the popups opened from it
  stayed opaque during the 240ms exit and then disappeared at once. They also
  follow the entrance of the outer surface. If both close together, the nested
  one fades faster, because the two opacities multiply as in CSS. Focus still
  stays in the nested surface until the exit completes. Closing only the nested
  surface is unchanged.
- Popups opened from inside a `CarbonModal` fade out with it, as in Carbon
  (#584). Like those in a `CarbonDialog` (#582), they stayed opaque during the
  240ms exit and then disappeared at once. They also follow the entrance if they
  are open when the modal appears. Popups in a modal nested in a `CarbonDialog`
  follow the modal. Focus still stays in the modal until the exit completes.
  Popups outside a modal are unchanged.
- Popups opened from inside a `CarbonDialog` fade out with it, as in Carbon
  (#582). Tooltips, popovers, menus and picker lists stayed opaque during the
  240ms exit and then disappeared at once. They also follow the entrance if they
  are open when the dialog appears. Focus still stays in the dialog until the
  exit completes. Popups outside a dialog are unchanged.
- `CarbonDialog` matches Carbon's body and close control (#533).
  - `CarbonDialogBody` content sits one `CarbonLayer` above the dialog surface,
    so fields stand out from it. Anything in the body that reads the layer
    changes color with it.
  - `CarbonDialogCloseButton` shows its `label` in a tooltip on hover and focus.
    A modal dialog normally focuses Close when it opens, so the tooltip is then
    visible from the start. One Escape still closes the dialog, and assistive
    technology still reads the label once. Tests that use `find.text('Close')`
    can now match the tooltip.
  - Content that overflows a tall body leaves the last 48px above the footer
    clear and fades out over the 32px before that. It also has 24px more space
    at its end. An overflowing body of 356px or less no longer fades, as in
    Carbon. The size of a dialog is unchanged.
- The caret of a start- or end-aligned `CarbonPopover` that mounts open points
  at the trigger from the first frame (#531). It was drawn at the centre of the
  surface unless `autoAlign` was set. `CarbonToggletip` and `CarbonTooltip` with
  `defaultOpen` are fixed too. Centred popovers and popovers that open later are
  unchanged. As with those, the caret can sit beside a surface much narrower
  than its trigger (#580).
- `CarbonTimePickerSelect` widens with the text scale, so its value stays
  visible at 1.3× and above (#530). `width` is now the width at 1.0×, like
  `CarbonTimePicker.periodWidth`: if you already multiply it by the text scale,
  pass the unscaled width instead. Selects that do not fit beside the field of a
  `CarbonTimePicker` continue on the next line instead of overflowing. Text
  scales below 1.0× no longer narrow the built-in period selector. The
  appearance at 1.0× is unchanged where the selects fit on one line.
- The batch-actions bar of `CarbonDataTable` no longer overflows in narrow
  tables (#529). Buttons that do not fit beside the selected count continue
  below it, and the bar grows downward. The rows move down while such a bar is
  visible. The appearance is unchanged where the bar fits on one line.
- The footers of `CarbonModal` and `CarbonDialogFooter` grow with the text
  scale instead of clipping their button labels at 2.0× (#528). The 64px height
  is now a minimum, and every button fills the footer. The appearance at 1.0×
  is unchanged. `CarbonDialogFooter` no longer limits a custom child to 64px: a
  taller child makes the footer grow, and a child that fills all available
  height, such as `SizedBox.expand`, needs a height of its own.
- Notifications read their close control last, as in Carbon (#526). Assistive
  technology reached Close before the caption of a `CarbonToastNotification`
  and before the action of a `CarbonActionableNotification`. Tab order and the
  appearance are unchanged.
- `CarbonStructuredList` headers are read by assistive technology, as in Carbon
  (#525). The list is now a table with rows, column headers and cells; before,
  the headers were hidden. A selectable row is one cell that holds the radio
  button, which is still named by the text of the whole row. The appearance is
  unchanged. Tests that find widgets by semantics label can now match the
  headers.
- `CarbonPaginationNav` page buttons have an accessible name and can be
  activated by assistive technology, as in Carbon (#524). They are announced as
  "Page 3", and the current page as "Active, Page 3". Before, a screen reader
  heard an unnamed button that it could not activate. The appearance is
  unchanged. Tests that find widgets by semantics label can now match the page
  buttons.
- Add `CarbonStructuredList.condensed` and `CarbonStructuredList.flush`,
  Carbon's `isCondensed` and `isFlush` (#521). Condensed cells have 8px of
  padding, which makes each row 16px shorter; the first column keeps its 16px
  start inset. Flush text starts at the edge of the list, in line with the
  rules, and the two options combine. As in Carbon, flush has no effect on a
  `selectable` list. Both default to `false`, and the default appearance is
  unchanged.
- Add `CarbonAccordion.flush`, Carbon's `isFlush` (#520). The rules stop 16px
  short of each side, in line with the titles, and one more closes the list
  below the last item. A hovered title row covers the rules next to it. Each
  flush rule takes up 1px, so a flush accordion is slightly taller than a
  default one. As in Carbon, the option has no effect with
  `CarbonAccordionAlign.start`. `CarbonAccordionSkeleton.flush` draws the
  matching placeholder. The default is `false`, and the default appearance is
  unchanged.
- Fit a link and a small primary button in the `CarbonToggletip` actions row,
  Carbon's default composition (#518). Buttons of every kind now hug their
  label there instead of growing to 320px and overflowing the callout. Actions
  too wide for one line continue on the next. `Flexible`, `Expanded` and
  `Spacer` actions still divide a single row. Buttons elsewhere are unchanged.
- Add `CarbonTableRow.aiLabel`, Carbon's `TableDecoratorRow` (#433). The table
  draws the label at `mini` size in a leading column, before the expansion and
  selection controls, and gives the row and its expanded detail the AI aura.
  The column shows while any row has a label; set
  `CarbonDataTable.showAiLabelColumn` to keep it when filtering or paging can
  remove the last one. Tables without row labels look the same as before.
- Add `CarbonInlineCheckbox`, a checkbox with an accessible name and no visible
  label, for boolean table columns (#433). Its target is at least 24px on each
  side. `CarbonDataTable` now uses it for row selection and select-all. As on
  the web, activating select-all moves keyboard focus to it. The
  [target-size policy](docs/accessibility.md#data-tables) covers each row size.
- Hide the invalid and warning text of a disabled or read-only
  `CarbonRadioButtonGroup`, as upstream does (#490). The group shows its helper
  text instead, and that text now uses `textDisabled` whenever the group is
  disabled. The group follows the #450 precedence, disabled > read-only >
  invalid > warning, so an invalid group without `invalidText` no longer falls
  back to `warnText`. Making the group editable again restores the message.
- Document that Carbon Charts are out of scope for `package:carbide` (#357). A
  later milestone remains open for a charts port. The
  [charts guide](docs/charts.md) shows how to theme a third-party chart library
  with Carbon tokens.
- Add `CarbonContentSwitcher.lowContrast`, Carbon's low-contrast variant (#384).
  It draws the container, hover and selected fills from
  `contentSwitcherBackground`, `contentSwitcherBackgroundHover` and
  `contentSwitcherSelected`, and marks the selection with an outline and
  semibold text. The default is `false`, and the default appearance is
  unchanged. Place it on the page background or a layer surface; see the
  [surface requirements](docs/theming-and-layers.md#low-contrast-content-switcher).
- Keep the content switcher, AI label and unselected `CarbonSelectableTag`
  outlines visible under high contrast (#486). They were white on light themes
  and black on dark ones; they now use the boundary ink on every layer, and the
  hovered AI label keeps its text readable. `CarbonThemeData.highContrast` now
  derives `borderInverse` as gray 50, which meets 3:1 on `background`,
  `layer01` and `backgroundInverse`. The four built-in themes are unchanged.
- Review the Carbon reference at v11.123.0 (#444). The parity matrix records
  Coachmark, the compound PageHeader and Tearsheet as deferred until #478, #476
  and #477 land. ADR 0002 records `enable-v12-autoalign`: the pickers and
  overflow menu keep their automatic placement, and the popover family keeps
  `autoAlign: false` until v12 (#447).
- Compare 13 more families with captured Carbon React 1.123.0 stories (#474):
  AILabel, ContainedList, Dialog, FileUploader, IconButton, Menu, PaginationNav,
  PasswordInput, Popover, TextArea, TimePicker, Toggletip and UIShell. The parity
  matrix now lists them as curated stories.
- Regenerate icons and pictograms from Carbon v11.123.0 (#445): 15 new icons
  (2,788 in total) and 8 new pictograms (1,584 in total).
- Deprecate `CarbonIcons.ibmQuantumSafeAdvisor` and
  `CarbonIcons.ibmQuantumSafeRemediator`. Carbon renamed these icons without a
  deprecation period. Use `CarbonIcons.ibmQuantumSafeCryptographyManager` and
  `CarbonIcons.ibmQuantumSafeProxy` instead. The old names are identical
  aliases of the new constants and stay for at least one minor release.
- Define `statusOrangeOutline` and `statusYellowOutline` on the Gray 90 and
  Gray 100 themes as orange 40 and yellow 30, matching Carbon v11.121.0 and
  later (#446). They were `null`. Custom dark themes that omit them get the
  same defaults. Both fields stay `Color?`, so this is not a breaking change.
- The token generators read only Carbon's DTCG 2025.10 `tokens/*.tokens.json`
  sources; the temporary `src/dtcg` reader is removed (#444).
- Update the bundled IBM Plex Sans Light, Regular and SemiBold to v3.6
  (`@ibm/plex-sans` 2.0.0), matching Carbon v11.123.0 (#442). Sans now covers
  the currency signs U+20BC, U+20BE, U+20C0, U+20C1, U+20C3 and U+20C4,
  punctuation such as ‖ (U+2016) and ‾ (U+203E), and transliteration letters
  with marks below, instead of leaving them to a fallback font. Vertical metrics
  and Latin advance widths are unchanged. Kerning changes only for a few pairs
  (for example after ľ, ł, ť, Ą, ð, or j before T/V/W). As upstream, a spacing
  accent (´ \` ¨ ¯ ¸) typed after a letter is now drawn over that letter. The
  package grows by about 21 KB. Bundled font hashes and their IBM/plex sources
  are now recorded and checked.
- Draw Carbon's `WarningFilled` glyph for invalid fields, as upstream does,
  instead of `ErrorFilled` (#449). This covers `CarbonField` and every field
  built on it, the fluid text input and `CarbonListBox`. `CarbonComboBox` and
  the filterable `CarbonMultiSelect` drew no status icon at all; they now draw
  `WarningFilled` when invalid and `WarningAltFilled` when warned, matching
  upstream. Notifications, progress bars, inline loading and the failed icon
  indicator keep `ErrorFilled`.
- Apply Carbon's field precedence, disabled > read-only > invalid > warning
  (#450). A read-only or disabled text input, password input, text area,
  number input, time picker, select, dropdown, combo box, multi-select
  (including filterable), date picker, date range picker or slider value box
  no longer draws the error outline, status icon or requirement text; it shows
  its helper text instead. This covers the default and fluid treatments,
  `CarbonField` and `CarbonListBox`. With both `disabled` and `readOnly` set,
  fields render the disabled treatment instead of a mix of the two. The time
  picker keeps its 4.875rem width while its feedback is hidden, and on the web
  a disabled slider no longer reports `aria-readonly`.
- The fluid `CarbonSelect` now draws the status icon, as upstream does and as
  the default select already did (#488): `WarningFilled` in `supportError`
  when invalid, `WarningAltFilled` in `supportWarning` when warned. The icon
  sits before the chevron inside the box, like the other fluid fields. A
  disabled or read-only fluid select draws none, following the #450
  precedence.
- `CarbonTextArea` now draws the status icon, as upstream does (#451):
  `WarningFilled` in `supportError` when invalid, `WarningAltFilled` in
  `supportWarning` when warned. It sits 12px from the top and 16px from the
  inline end, and mirrors in RTL. Text wraps before the icon at any text
  scale, and an AI label moves to `spacing-08` beside it. A disabled or
  read-only text area draws none, following the #450 precedence. The fluid
  text area is unchanged: upstream draws no icon there.
- `CarbonTimePicker` now widens to `fieldWidthError` (6.175rem) when warned,
  as it already did when invalid, so a full `12:59` shows beside the warning
  icon instead of being clipped (#452). This matches upstream, which widens
  for `invalid || warn`. It covers the default and fluid fields; the fluid
  field still draws no in-field icon. A read-only or disabled field hides its
  warning and keeps 4.875rem. Both widths are now minimums: under text scaling
  the field grows by as much as an `hh:mm` value does instead of clipping it.
- `CarbonPasswordInput` keeps its visibility toggle in the fluid treatment, as
  upstream's `FluidTextInput isPassword` does (#453). Before, a password inside
  `CarbonFluidForm` was obscured with no way to reveal it. It also gains a
  `fluid` flag. The toggle fills the field's 48px end slot for the full height,
  so its target meets 48px, and its 32px focus ring sits 26px from the top and
  8px from the end. Traversal, read-only reveal and disabled behavior match the
  default treatment, and toggling never remounts the editor. The fluid
  `CarbonTextInput` now renders `trailing` in that slot, and its in-field
  status icon moves inside the slot when one is present.
- The fluid text input grows with scaled text: 64px is now a minimum. Before,
  the label and value overlapped and the value clipped at the bottom edge. At
  1.0× nothing changes. A read-only fluid value now reads in `text-secondary`,
  as upstream (`_fluid-text-input.scss`).
- Clicking the password visibility button no longer blurs the editor on web
  and desktop, so focus and any IME composition survive the reveal. This
  applies to the default and fluid treatments.
- The fluid `CarbonTextInput` and `CarbonPasswordInput` now render `aiLabel`
  (#494). Before, `fluid: true` and `CarbonFluidForm` dropped it silently. The
  label sits on the value line, 16px from the end, or 8px before the password
  visibility button. The field gains the AI aura and the `ai-border-strong`
  bottom border, which `aiRevert` and read-only suppress. The value stops
  before the label, and a status icon sits flush before it. Fluid fields
  without a label look the same as before.
- Closing a menu opened with a mouse or touch tap returns focus to its trigger,
  as Carbon v11.123.0 does (#454). Before, Escape or an item tap sent focus
  back to whatever was focused before the tap, or to nothing. This covers
  `CarbonOverflowMenu`, `CarbonMenuButton`, the `CarbonComboButton` chevron and
  the overflow triggers in `CarbonBreadcrumb`, `CarbonPaginationNav` and
  `CarbonTableToolbar`; `CarbonPageHeader` already did this. Focus that an
  item's `onPressed` requests still wins, and an outside tap still leaves
  focus where it lands. A custom `triggerBuilder` should attach the menu's
  `focusNode`; without one, the menu returns focus to the node that was
  focused when it opened.
- `CarbonProgressBar` exposes its status to assistive technology, as Carbon
  v11.123.0 does (#455). An error bar reports 0% plus
  `SemanticsValidationResult.invalid` (`aria-invalid` on the web) instead of
  the 100% its full bar implied. The helper text becomes the bar's semantic
  hint (`aria-description` on the web) rather than a separate node. With
  helper text set, a status change is announced politely, once: Done, Error
  or Loading. The first build stays silent. The new `activeStatusLabel`,
  `finishedStatusLabel` and `errorStatusLabel` parameters localize the words.
  As of Flutter 3.50.4, Android and iOS ignore the validation result, so
  there the error comes through as the 0% value and the announcement.
- A `CarbonRadioTile` scrolls into view when it gains focus, as Carbon
  v11.123.0 does (#456). Before, arrow keys in a height-bounded
  `CarbonTileGroup` could select and focus a tile off-screen, including on
  wrap-around, and so could autofocus or `FocusNode.requestFocus` on a
  standalone tile; only Tab revealed it. The jump is instant and as small as
  possible, nothing moves when the tile is already fully visible, and every
  enclosing scroll view takes part, horizontal ones in RTL included.
- `CarbonTileGroup` is now a single tab stop, like a native radio group (#501).
  Before, Tab stopped twice on every tile. Tab now enters on the selected tile,
  or on the first one when nothing is selected, and the next Tab leaves the
  group. Use the arrow keys to move between tiles, as before. A standalone
  `CarbonRadioTile` keeps its own tab stop.
- Clicking or tapping a selection control now focuses it, as in Carbon (#500):
  `CarbonCheckbox`, `CarbonRadioButton`, `CarbonToggle`, `CarbonRadioTile`,
  `CarbonSelectableTile` and `CarbonSelectableTag`. Before, focus stayed where
  it was. Tab and the arrow keys now continue from the clicked control, a
  focused text field loses focus, and a partly visible `CarbonRadioTile`
  scrolls into view. A read-only control takes focus without changing its
  value, so it now also receives taps that used to reach a tappable parent. A
  disabled control takes no focus.
  - The click does not draw the focus ring; the next key press does. This keeps
    Carbide's rule that the ring marks keyboard focus. Carbon's stylesheets use
    `:focus`, so there a click draws it. `CarbonInlineCheckbox` and data table
    row selectors already took focus on click and now follow this rule too.
  - `CarbonInteraction.focusOnTap` turns this on for custom controls. It is
    `false` by default, and buttons, links and other actions are unchanged.
- An interactive `CarbonProgressIndicator` no longer activates its current
  step, as Carbon v11.123.0 does (#457). A tap, Enter, Space or an
  assistive-technology tap on the step at `currentIndex` no longer calls
  `onStepSelected`, and the step shows the default mouse cursor instead of the
  click cursor. It stays focusable, selected and announced as Current, but has
  no tap action. An invalid step at `currentIndex` behaves the same way. Apps
  that relied on `onStepSelected(currentIndex)`, for example to reopen the
  current step, need their own control for that.
- The collapsed `CarbonExpandableSearch` magnifier matches Carbon v11.123.0
  (#458). Hover fills it with `backgroundHover` instead of the layer's field
  hover, a press fills it with `backgroundSelected`, and the icon is
  `iconPrimary` instead of `iconSecondary`. Disabled is unchanged. Hovering or
  focusing the button shows a "Search" tooltip above it. The new
  `tooltipLabel` localizes that text and `tooltipAlignment` places it; like
  upstream, it never flips to stay on screen. There is no tooltip while the
  search is disabled, read-only or expanded. The tooltip is visual only, so a
  screen reader still hears just `expandLabel`. Like any tooltip trigger, the
  collapsed search now needs an `Overlay` ancestor, which `WidgetsApp`
  provides. The `CarbonTableToolbar` search keeps its current look, because
  upstream's toolbar search has no expandable magnifier.
- A filterable `CarbonMultiSelect` shows a clear (X) control while its filter
  has text, as Carbon v11.123.0 does (#459). Activating it clears only the
  filter text: the selection and the menu stay as they are, and focus returns
  to the input. A mouse press moves focus to the control and draws its 2px
  focus ring without closing the menu. It is hidden while the picker is
  disabled or read-only, and the new `clearFilterLabel` localizes its label.
  Escape on an open filterable menu now also clears the filter text. On a
  closed one it still does nothing, whereas upstream would clear the filter
  text and the whole selection. `CarbonListBoxSelection` gained an optional
  `focusNode` for this.
- A mouse press on `CarbonComboBox`'s clear (X) control now moves focus to it
  and draws its 2px focus ring, like the filterable `CarbonMultiSelect` (#504).
  The field keeps its own focus styling, and the press leaves the menu open or
  closed as it was, even when it is cancelled. Enter or Space activates the
  focused control. Clearing still reports `onChanged(null)`, returns focus to
  the input and opens the menu. The control stays out of Tab order, and
  assistive technology now reads it as a button.
- `CarbonTextArea` gained `wordCountHint`, which localizes the semantic hint
  that announces the word count when `counterMode` is `word` (#460). It
  receives the current count and `maxCount`. The English default, such as
  "3 of 50 words", is unchanged.
- Add `CarbonFieldSize.xs`, Carbon's 24px field size (#461). `CarbonTextInput`,
  `CarbonPasswordInput`, `CarbonSearch`, `CarbonExpandableSearch`,
  `CarbonSelect` and `CarbonNumberInput` support it, and the text-input,
  number-input, select and search skeletons gained a `size`. The default stays
  `md`. An `xs` number input has two 24px steppers, with its status icon 8px
  and its AI label 9px before them; `CarbonField` gained `statusIconGap` and
  `aiLabelGap` for this. Fields grow with scaled text, but `xs` controls are
  below the 48px touch-target guideline, so use `lg` for touch. Accordions,
  content switchers, tabs and the date and time pickers have no `xs` in Carbon
  and assert against it. So do `CarbonListBox`, `CarbonDropdown`,
  `CarbonComboBox` and `CarbonMultiSelect`, which do not implement it yet.
  An exhaustive `switch` over `CarbonFieldSize` needs a new case.
- Space the `CarbonNumberInput` adornments by field size, as Carbon v11.123.0
  does (#462). The invalid or warning icon sits 8px before the steppers at `xs`
  and `sm`, and 16px at `md` and `lg`; a mini AI label sits 1px further away.
  With both, a 1px divider separates them with that same gap on each side. The
  stepper dividers no longer add width at `sm` or beside an AI label, so the
  pair is exactly twice the field height there. Undecorated `md` and `lg`
  fields and fluid fields render as before. `CarbonField` gained
  `statusIconSeparator` for this.
- `CarbonFileUploaderItem` supports `CarbonFieldSize.xs`, a 24px row, and
  derives its invalid spacing from the row height, as Carbon v11.123.0 does
  (#463). The gap above the error message and the padding around the row are 0,
  4, 8 and 12px from `xs` to `lg`; the padding under the divider is 3, 7, 11
  and 16px, plus 4px below the message at `xs`. Before, every size used 8px
  around the row and 16px on each side of the divider, so an invalid `md` row
  is now 13px shorter. Row heights are now minimums, so a row grows with scaled
  text instead of clipping the file name. Valid rows are unchanged at 1.0×. The
  default stays `md`, although Carbon's is `lg`.
- `CarbonDialog` has an accessible name and description (#464). It takes its
  name from the first `CarbonDialogTitle`, or from the new `semanticLabel`, and
  accepts `semanticDescription`. `CarbonModal` also gains
  `semanticDescription`; a `danger` modal is described by its body text unless
  you set it. On the web the description reaches `aria-description`. A
  non-modal dialog is a named group and does not scope a route. Tests that find
  a dialog title with `find.bySemanticsLabel` now also match the dialog itself.
- `CarbonShapeIndicator` outlines its `medium`, `low` and `cautious` shapes, as
  Carbon v11.123.0 does (#465). The outline uses `statusOrangeOutline` or
  `statusYellowOutline`: orange 60 and yellow 60 in White and Gray 10, so the
  pale fills stand out from a light background. Gray 90 and Gray 100 look the
  same as before. Custom outline colors now take effect, and a `null` outline
  uses the fill color. These three kinds no longer build a `CarbonIcon`, so
  tests that look for one need updating.
- `CarbonToggletip` and `CarbonAILabel` triggers report whether they are
  expanded (#466), as Carbon v11.123.0 does. This covers custom toggletip
  triggers, and reaches `aria-expanded` on the web. The callout content is not
  added to the trigger's description. Assistive technology can now also focus
  and activate these triggers; before, they had no semantic tap action.
- `CarbonMenuItem` marks a submenu with a caret, as Carbon v11.123.0 does
  (#467): `caretRight`, or `caretLeft` in RTL. Before, it used a chevron. Tests
  that look for the chevron icon need updating.
- `CarbonTreeView` shows the full text of a truncated node label in a tooltip,
  as Carbon v11.123.0 does (#468). It opens below the label on hover, and when
  the row gains keyboard focus; a click does not open it. Moving focus to
  another row or pressing Escape hides it. Labels that fit have no tooltip, and
  the check follows width and text-scale changes. Screen readers still hear the
  label once. Like any tooltip trigger, a tree with a truncated label now needs
  an `Overlay` ancestor. A `WidgetsApp` with a home or routes has one; with only
  a `builder`, wrap the content in `Overlay.wrap`. The new
  `CarbonTooltip.triggerFocused` lets a larger focusable control open a tooltip
  that wraps only part of it.
- `CarbonFileUploaderItem` shows the full file name in a tooltip when the name
  is truncated, as Carbon v11.123.0 does (#469). The truncated name becomes a
  Tab stop before the remove control, and hovering or focusing it opens the
  tooltip. A name that fits has neither. The new `align` and `autoAlign`
  parameters place the tooltip; they default to `bottom` and `false`. Screen
  readers still hear the name once. The name now ends at least 4px before the
  status icons, which leaves room for its focus outline. A row with a truncated
  name needs an `Overlay` ancestor, as described for `CarbonTreeView` above.
- **Changed defaults:** `CarbonDataTableSkeleton` is now a port of Carbon
  v11.123.0's `DataTableSkeleton` (#470). By default it shows title and
  description bars, a 48px toolbar region with a button placeholder, 5 columns
  instead of 4, and `lg` rows (48px plus the table's 1px divider) instead of
  40px ones. Cells are 64×16 bars instead of full-width ones, on the table's
  own fills and dividers. The new `showHeader`, `showToolbar`, `size`, `zebra`
  and `headers` match the skeleton to the table that replaces it. The toolbar
  region is announced as "data table toolbar"; localize it with `toolbarLabel`.
  The constructor stays source compatible. To migrate:
  - If the loaded table has no title or toolbar, pass `showHeader: false` and
    `showToolbar: false`.
  - If you relied on 4 columns, pass `columnCount: 4`.
  - For rows close to the old height, pass `size: CarbonTableSize.md`.
  - The full-width bars have no replacement in this widget;
    `CarbonStructuredListSkeleton` still draws them.
  - Update goldens, and tests that count `CarbonSkeleton` widgets or expect the
    skeleton to have no semantics.
- An expandable `CarbonDataTable` can show an expand-all toggle in its header,
  as Carbon v11.123.0 does (#475). Set the new `showExpandAll`; it is off by
  default. The toggle collapses every row when all of them are open and expands
  them all otherwise, counting only rows with `expandedContent`. Each
  activation calls `onExpansionChanged` (or the legacy `onExpandedChanged`)
  once with the full set. It works in sticky and virtualized tables. Localize
  it with `expandAllLabel` and `collapseAllLabel`.
- `CarbonIconIndicator` paints the exclamation mark of `cautionMajor` and
  `cautionMinor` black in every theme, as Carbon v11.123.0 does (#511). Before,
  the mark was a hole that showed the surface behind the icon. It stays black
  when `statusOrange` or `statusYellow` is overridden. Goldens that show either
  kind need updating.

## 0.5.0

See the [adoption guide](docs/releases/0.5.0-adoption.md).

- Resolve bundled Plex fonts in consuming applications while preserving
  application fallback and custom-family overrides; document the resulting
  width changes and verify actual native glyph metrics (#427).
- Classify supported stable/advanced APIs, hide the accidental TagSurface
  export, and name the unexported scroll helper according to its visibility
  (#354). Named Carbon tag widgets remain public.
- Add a caller-owned responsive PageHeader hero slot, preserve keyed content
  through reflow, and define its image/decorative semantics (#398).
- Match ProgressIndicator's 128px horizontal grid and growing vertical step
  geometry, with complete semantic names and narrow scrolling (#402).
- Keep text ContentSwitcher segments readable through minimum widths, scrolling
  and keyboard/controlled-selection reveal (#404).
- Give scrolling ButtonSet layouts finite natural shared height; preserve
  popover action names and native trigger focus across semantics changes.
- Supply compiled copy/expand gallery examples, missing composition recipes,
  full table/slider demo states and an in-memory upload lifecycle (#348, #349,
  #353). Copy feedback no longer intercepts unrelated native pointer targets.
- Check public surface/specimens, accessibility and overlay lifetimes; add
  independent token readers and reference provenance guards (#341–#344, #351).
- Share complete verification across PRs, deployment, publication and rehearsal,
  including native Chromium and minimum-SDK checks (#345, #346).
- Publish checked parity/platform/README facts and compatibility policy, correct
  stale architecture/ADR claims, prepare listing/gallery/security metadata, and
  document the final adoption path (#347, #350, #352, #354–#356, #413).

- Recover truncated PageHeader titles through pointer/keyboard tooltips while
  preserving one complete accessible heading. Fitting titles add no focus stop;
  long disclosures support keyboard scrolling and viewport placement (#397).

- Add opt-in measured PageHeader tag collapse with a named `+N` popover,
  original keyed child state, interactive tag actions and localized disclosure
  labels. Preserve wrapping custom tags and caller controller ownership (#396).

- Add opt-in responsive PageHeader actions with stable identities, measured
  button widths, narrow title/action rows and accessible overflow menus.
  Preserve custom action slots and keep keyboard focus during menu reflow (#395).

- Tables and trees offer optional virtual viewports with stable-ID recycling,
  focused-row retention, scrolling semantics and keyboard reveal for unmounted
  tree nodes. Eager intrinsic rendering remains available, with a measured
  100-record performance envelope and large-data guidance (#336).

- Modal and dialog surfaces retain focus and semantics through expressive exit
  motion, cancel removal on reopening, and honor live reduced-motion changes.
  A shared modal boundary blocks ancestor wheel/touch scrolling and background
  pointer interaction while preserving body scrolling and non-modal behavior (#339).

- Validate pagination input, clamp stale pages after result changes, bound page
  choices and avoid integer overflow. Reflow narrow/scaled bars while retaining
  open control state and focus, and add injectable labels, numbering, range
  formatting and active-option localization (#338).

- Add itemBuilder/itemCount data sources to dropdown, select, combo box and
  multi-select, with bounded lazy row mounting, computed keyboard reveal,
  metadata-based search/disabled skipping and visible-option semantics.
  Preserve eager rendering and reconcile fresh option models by value (#337).

- Share viewport placement across pickers, popovers and anchored action menus:
  logical alignment, automatic flipping/clamping, bounded popup constraints,
  composition-time scroll/resize updates and side overrides. Preserve explicit
  dropdown directions and keep popover carets pointing toward their triggers
  after clamping (#335).

- Grow small field, fluid list-box, combo-box, filterable multi-select, search,
  selection-count and menu chrome with scaled text. Add missing specimens,
  inherited-font/editor clipping guards and closed/open scaling coverage while
  preserving normal geometry and fixed icon artwork (#334).

- Measure icon/pictogram path-cache retention and parsing costs, document the
  retained process-lifetime cache policy, and verify value keys, winding rules
  and transformed cached renders. Add a reproducible opt-in benchmark (#340).

- Calibrate the 33-story coarse fidelity gate from measured Linux theme scores
  with recorded margins and rationales. Lock actual control sizes, semantic
  token fills and default states, and prove colour/spacing regression rejection
  with permanent render mutations. Describe the gate's scope accurately (#325).

- Audit all 33 upstream fidelity fixtures against their pinned stories. Use the
  complete Modal and icon Tooltip compositions, correct default copy, variants,
  counts, selection and story framing, and emit full modal review artifacts.
  Correct bounded text content-switcher segments to divide the available width,
  preserving intrinsic icon-only and unbounded layouts (#324).

- Make the gallery shell keyboard accessible with skip-to-main and home actions.
  Move primary navigation between header and side nav at Carbon's lg breakpoint,
  retain full-width mobile content, grow scaled shell labels and preserve
  logical panel borders and native control focus (#330).

- Collapse measured breadcrumb trails into an accessible overflow menu while
  keeping first/current anchors on one line. Localize names, preserve current
  page semantics, mirror RTL and restore hidden ancestor keyboard coverage.
  Expose callback links correctly in native web accessibility (#320).

- Make horizontal tabs scroll with logical edge controls and shared vertical
  overflow/reveal logic. Support automatic/manual activation, preserve roving
  focus independently of selection and expose tab/list/panel roles and panel
  controls. Honor reduced motion, including a preference changed mid-scroll;
  correct the unused underline position and narrow overflow goldens (#321).

- Correct grid tracks and per-column gutters. Wide columns receive their
  documented 16px start/end gutters; narrow removes only the logical start
  gutter and condensed uses 0.5px per edge. Match current Carbon's 16px narrow
  interior gaps, preserve offsets and prevent nested negative hangs (#322).

- Add opt-in time format/parser policies with draft/Enter/Done/group-blur
  commits, canonical normalization, standard parse-error chrome and typed
  12/24-hour behavior with coordinated AM/PM. Keep unconfigured free-text
  typing behavior and caller-owned controllers (#326).

- Add injectable date-picker localization with a shared format/parser pattern,
  derived placeholders, translated calendar labels and configurable week start.
  Use logical RTL day navigation and mirrored month chevrons; retain selection
  and drafts when locale changes and grow long localized text (#319).

- Support Unicode menu typeahead, including supplementary letters and combining
  graphemes. Share documented Latin-1 accent folding with Select and Dropdown,
  preserving single-key cycling and their existing prefix-input policy (#327).

- Resolve menu and list-box elevation colors from the active theme, including
  stronger dark-theme shadows and custom overrides, while retaining Carbon's
  existing offset and blur (#323).

- Add `CarbonFluidText` with automatic viewport breakpoint updates, optional
  enclosing-width resolution, user text scaling and the bundled Plex fonts.
  Preserve text layout/accessibility options and showcase the widget in the
  fluid typography gallery, including serif quotations (#332).

- Generate status and low-contrast content-switcher tokens, honor custom status
  colors in indicators, and publish the token coverage contract. Add viewport
  spacing tokens and fixed expressive heading styles; preserve existing custom
  theme constructors and exact nullable-outline interpolation endpoints (#331).

- Give `CarbonFluidTextStyle` value equality and order-independent hashing for
  breakpoint overrides. Add `copyWith` for deriving a base or replacing the
  override map without reconstructing the cascade (#333).

- Expose structural semantics for nested Carbon lists and document the static
  tag/code-snippet accessibility policy (#318).

- Adapt theme lookup to the nearest platform high-contrast preference with
  `CarbonThemeData.highContrast`. Strengthen boundaries, focus indicators and
  inactive labels across layers, preserve the base theme when the preference
  is off, and apply theme changes instantly in high-contrast mode (#317).

- Resolve decorative animation durations through `carbonDuration`, including
  picker decoration, search clearing, link/list hover, slider focus and tree
  expansion. Vertical tabs reveal selection instantly under reduced motion.
  Guard the shared policy in CI; retain loading and indeterminate progress as
  explicit essential-motion exceptions (#316).

- Open context menus with Shift+F10 or the Context Menu key inside a focused
  target region. Anchor to that focused child's logical start edge, enter the
  first enabled item and restore the opener on dismissal. Tab continues normal
  traversal, while consumer focus requests take precedence (#315).

- Give data tables an accessible name and ordered table, row, header and cell
  roles. Sortable headers expose a named button with a localizable sort-state
  value and an activation target that fills the cell. Preserve keyed row focus,
  expansion and sticky scrolling; enable the table tap-target gate (#307).

- Share active-option semantics across dropdown, select, combo-box and
  multi-select. Announce keyboard navigation without changing the committed
  value or editor query, expose expanded state, and allow localization through
  `activeOptionFormatter`. Each option has one accessible activation target;
  multi-select rows toggle once across their full width (#311).

- Align Select and Dropdown opening keys: Up starts at the last enabled
  option, Down at the first, and Enter/Space at an enabled current selection.
  Let picker keys reach ancestor form/dialog handlers when they perform no
  action, including closed combo-box Enter and Escape and menus with no enabled
  highlight. Closed Escape preserves the combo value; filterable multi-select
  leaves Space available for text entry (#313, #314).

- Add a consistent `readOnly` and localizable `readOnlyHint` contract to the
  picker and search family. Keep names, selected values and keyboard focus
  available while preventing popup opening, editing and clearing; close open
  popups and discard date-range drafts when the policy changes. Distinguish
  read-only and disabled styling and announce multi-select item values (#312).
  **Behavior change:** select, dropdown and multi-select treat a null selection
  callback as disabled, taking precedence over `readOnly`.

- Add `CarbonSwitch.semanticLabel` for icon-only segments and accessible names
  that differ from visible text. **Breaking assertion:** icon-only segments
  must now supply a semantic label in debug mode. Icons remain decorative
  inside their named buttons (#309).

- Make password visibility keyboard-focusable after the input, with Enter,
  Space, pointer and accessibility activation, a keyboard focus ring, and
  density-sized targets matching Carbon. Disable visibility activation and
  traversal with the field, including pending events (#308).

- Make checkbox, radio, toggle and slider use a shared interaction policy.
  Read-only binary controls remain focusable, expose their value, announce a
  localizable read-only hint and use Carbon's outlined styling. Add explicit
  disabled flags to binary controls and radio groups; null callbacks still
  disable them. Read-only radio groups allow focus navigation without changing
  selection (#310).

- Exclude modal scrims from accessibility traversal and give the modal close
  button a 48×48 target while preserving its icon. Verify modal/dialog focus
  containment and restoration, choose safe initial focus, ignore disposed
  openers, and support Escape from inside a non-modal dialog (#305, #306).

- Give opened date pickers a separate focus scope so pointer activation moves
  focus into the calendar even when another control is focused. Keep the native
  opener focused after Escape or completion in the gallery, and keep popup
  content separate from the single-picker trigger in accessibility navigation
  (#298, #299).

- Continue nested ordered-list markers after `z` as `aa`, `ab`, … using
  CSS lower-latin numbering. Keep wide markers on one line in the gutter,
  preserving content alignment in expressive/scaled text and RTL (#304).

- Add stable data-table row IDs, accessible record labels, ID-based selection
  (`selectedRowIds` / `onSelectedRowIdsChanged`) and expansion (`expandedRowIds`
  / `onExpansionChanged`). Counts ignore absent IDs; retained IDs restore when
  records return, and row state follows sorting and reordering. Add IDs to rows
  and migrate the deprecated index properties/callbacks; they remain functional
  for at least one minor release (#301).

- Reconcile tree focus resources with dynamic data and recover focus from
  removed, hidden or disabled rows. Add controlled expansion while preserving
  local expansion, surviving node identity, selection and scroll position.
  Expose native row focus and skip disabled rows during keyboard navigation
  (#300).

- Reconcile calendar selection and bounds without interrupting unchanged
  keyboard navigation. Clamp civil-day/month movement, disable chevrons at
  bounds, and expose focused-day semantics separately from selection (#299).
- Keep range-picker edits local until a complete range is committed once.
  Escape, outside dismissal, trigger toggles and disabling discard drafts,
  including sessions that began empty. New external values rebase an open
  session. Outside dismissal restores focus when needed and preserves a newly
  focused control, including for the single picker (#298).
- Gate every slider interaction on its current disabled/read-only policy,
  including both handles, the value input, pending events and accessibility
  actions. Disabled sliders cannot receive focus; read-only sliders remain
  focusable for value inspection. Fix native web slider names and values (#297).
- Treat number-input typing as a draft. Enter, Done, blur, and step actions
  commit a finite, clamped value and normalize the displayed text before
  notifying the caller. Share field chrome for warning/invalid precedence,
  preserve fluid sizing, and require a finite positive step (#303).
- Enforce text-area `maxCount` on committed input and paste, using grapheme or
  word counts. Preserve active IME composition until commit and announce the
  limit through field semantics, including when the counter is hidden (#302).
- Rebind form controllers and focus nodes after widget updates, preserving text,
  selection, composing state and focus where applicable. Dispose only internally
  owned resources, including expandable search (#295, #296).
- Preserve editable state and native browser focus when field chrome changes;
  expose enabled and disabled fields correctly to the web input engine.
- Update Carbon references to v11.117.0 and regenerate tokens, icons, pictograms,
  and Storybook references; adapt generators to upstream DTCG sources.
- Make data-table selectors activatable through assistive technology, preserve
  mixed/disabled state, and hide and clip inactive batch actions (#292).
- Add keyboard and assistive-technology activation to progress steps, with
  announced states and keyboard focus highlighting in both layouts (#293).
- Validate tab/panel contracts and safely reconcile selection in both tab
  layouts, including release builds (#294). Tab constructors are no longer
  const because list-length assertions require runtime evaluation.

## 0.4.2

Change repository links to new owner, and adjust analysis options.

## 0.4.1

Widen the declared Dart and Flutter SDK floors so Carbide can be consumed on
toolchains older than the latest stable release. CI still pins the primary
analyze/test job to Flutter 3.44.6 for reproducible goldens; a separate
**Min supported Flutter** job proves the package still analyzes and passes
its behavioral suite at the pubspec floor (goldens skipped).

### Changed

- **Dart SDK floor** — `>=3.12.2` → `>=3.12.0` (Flutter 3.44.0 toolchain).
- **Flutter SDK floor** — `>=3.44.6` → `>=3.44.0`.
- **CI min-sdk guard** — the floor job now installs Flutter 3.44.0 and asserts
  the `pubspec.yaml` `flutter:` constraint stays in sync.
- **Gallery example constraints** — aligned with the library floor so
  `flutter pub get` resolves cleanly on the min-sdk job.

## 0.4.0

License and distribution release. Carbide is now free to use in any project —
open source or proprietary — under the Apache License 2.0.

### Changed

- **Apache License 2.0** — Carbide is now licensed under the Apache License,
  Version 2.0, matching the IBM Carbon Design System. The previous
  AGPL-3.0-or-later dual-licensing model and paid commercial tier are
  removed.
- Updated `LICENSE`, `NOTICE`, `README`, `CONTRIBUTING`, source-file copyright
  headers, and code-generation tooling to reflect the new license.
- Removed `COMMERCIAL.md`.

## 0.3.0

TreeView controllable-API parity plus the component fixes the M11
accessibility, keyboard, and scroll sweeps surfaced — and the web test
platform unblocked. The suite grows from 1,661 to 1,684 package tests;
Carbon remains pinned at v11.111.0.

### Added

- **TreeView multiselect + active/selected split** (#253) — the rest of
  upstream's `enable-treeview-controllable` surface: `multiselect`
  (Ctrl/Cmd-activation toggles membership, Ctrl+Shift+Home/End extends,
  Ctrl/Cmd+A selects all visible enabled nodes), `selectedIds` +
  `onSelectionChanged` for the controlled selection set, and `activeId` +
  `onActivate` — the 4px marker now follows the *active* node and the
  layer-selected background the *selected* set, per `_treeview.scss`.
  The existing `selectedId`/`onSelect` single-select API is unchanged
  and renders pixel-identically.
- **Popup scroll-into-view** (#279) — the list-box family (dropdown,
  combo box, multi select) and the select popup keep the
  keyboard-highlighted option inside the 5.5-row fold, and reveal a
  preselected value below the fold on open, matching native list boxes.

### Fixed

- **Unlabelled companion semantics nodes** (#268): tabs and accordion no
  longer expose a second `[focus, tap]` node beside the labelled button
  node — their suites now pass the full labelled tap-target sweep.
- **Keyboard gaps from the #231 sweep** (#270): `CarbonHeaderName` is
  Tab-reachable and activates with Enter/Space; `CarbonSearch` clears a
  non-empty query on Escape; `CarbonExpandableSearch` collapses on
  Escape when empty, returning focus to the magnifier button;
  `CarbonDatePicker` (and the range picker) gain a focusable field
  trigger — Enter/Space open the calendar with focus moving into the
  grid, Escape and date-pick restore it; `CarbonSelect` opens on ArrowUp.
- **`flutter test --platform chrome` no longer hangs** (#271): the Plex
  font load never completed on the web test platform, wedging every
  suite in the loading phase. Font loading now no-ops on the web
  (behavioral runs only; goldens stay Linux-authoritative), and the
  os-matrix web job is back on PR self-validation.

### Testing & infrastructure

- Seven skip-marked keyboard/scroll locks re-enabled and extended; new
  multiselect state-matrix tests and goldens; suite 1,661 → 1,684 at
  97.6% coverage.
- Suite-wide leak tracking now also covers the web run (the CanvasKit
  golden-capture allocation is allowlisted like its VM counterpart).

## 0.2.2

Testing-depth release (M11): the suite grows from 1,175 to 1,661 package
tests with new repo-wide gates — 90% coverage floor, WCAG contrast and
tap-target checks, text-scaling and reduced-motion sweeps, suite-wide
leak tracking, and a threshold-gated comparison against real Carbon
rendering for 33 components. Carbon remains pinned at v11.111.0.

### Added

- **AI decorator slots on selectable and radio tiles** — `aiLabel` on
  `CarbonSelectableTile` and `CarbonRadioTile`, sharing the checkmark
  corner per the upstream `decorator` prop (completes the AI decorator
  surface across the tile family).
- **Modal entrance motion** — `CarbonModal` gains the upstream
  fade-and-slide entrance (`moderate-02` × entrance-expressive).
- 13 new pattern docs under `docs/patterns/` (common actions, dialog,
  disabled/read-only states, disclosures, empty states, fluid styles,
  filtering, global header, login, overflow content, search, text
  toolbar) and a text-scaling policy doc.

### Fixed

- **Radio tile indicator was invisible**: the tile's `Stack` clipped the
  `CheckmarkFilled` indicator out of existence (the golden had baked the
  bug in).
- **Page-header actions stretched**: a bare `CarbonButton` in
  `pageActions` expanded toward its 320px max width; actions now size to
  their content.
- **Text no longer clips under system text scaling**: every Carbon spec
  height is a minimum — button, tag pill, the text-field family, select
  option rows, data-table rows and batch bar, side-nav rows, and the
  pagination bar grow with the user's text scale
  (see `docs/text-scaling.md`).
- **Reduced motion is honored catalog-wide**: decorative animation
  completes instantly under `MediaQueryData.disableAnimations`; essential
  motion (loading spinner, indeterminate progress) keeps running.
- **Motion fidelity**: dialog entrance curve (was exit-expressive),
  accordion fold easing, data-table row easing and expand-chevron
  duration, header-panel easing, and the side-nav panel transition now
  match their SCSS citations.
- **RTL roving**: tabs, content switcher, and horizontal radio groups
  mirror Left/Right arrows under `Directionality(rtl)`, like slider and
  menu already did.

### Testing & infrastructure

- Coverage collected and gated in CI at a 90% line floor (currently
  97.3%); Flutter pinned across all workflows with a min-supported-SDK
  job; macOS/Windows/web runs on a weekly cadence; publish dry-run
  rehearsal on packaging PRs.
- Golden harness: 1.5× DPR canaries for hairline primitives, per-golden
  strict tolerance, 320px narrow-width goldens, and a `.rtl` golden axis
  for the direction-sensitive set.
- Accessibility gates: WCAG 2.1 token-pair contrast sweep and
  tap-target/label guideline matchers across the catalog; keyboard and
  focus coverage for the 15 previously untested components.
- Suite-wide leak tracking (zero product leaks found) with overlay
  lifetime tests; scroll/drag suites for the data table, modal, code
  snippet, popups, and tree view.
- Upstream fidelity: 33 components compared against captured Carbon
  Storybook references behind per-story drift thresholds, with reference
  version stamping and a staleness guard.

## 0.2.1

Hotfix release.

### Fixed

- Labeled checkboxes no longer expand to fill bounded rows: multi-select
  menu options rendered with the checkbox pinned to the top of the row
  (most visibly on the 64px fluid rows) instead of vertically centred.

## 0.2.0

Component-parity release (M10): the composable Dialog, the AI chat surface,
AI decorator slots and fluid variants across the form components, and
right-to-left (bidi) support across the library.

### New components

- **Dialog** — the composable dialog family (`CarbonDialog` with header,
  controls, close button, title, subtitle, scrollable body, and footer
  slots): modal and non-modal, focus trap and restore, Escape to dismiss,
  width tiers, and entrance motion.
- **Chat button** — the AI chat pill button (`CarbonChatButton`) in four
  kinds and three sizes, plus the outlined quick-action mode with a
  selected state; adds the six `chatButton*` theme tokens.
- **AI skeletons** — `CarbonAISkeletonText`, `CarbonAISkeletonIcon`, and
  `CarbonAISkeletonPlaceholder` with the AI shimmer sweep.
- **Callout** — the contextual callout notification, plus the
  `info-square` and `warning-alt` notification kinds.
- **Vertical tabs** — `CarbonTabsVertical`, the always-contained vertical
  tab list.

### New component features

- **AI decorator slots** — `aiLabel` / `aiRevert` and the AI field
  gradient across text inputs, text area, number input, search, select,
  dropdown, combo box, multi-select, date and time pickers, checkbox and
  radio groups, form groups, tiles, data table, and the modal (AI scrim,
  aura, and drop shadow).
- **Fluid variants** — the contained field style for dropdown, combo box,
  multi-select, time picker, and the date pickers, with `CarbonFluidForm`
  applying it to a whole subtree; fluid skeletons included.
- **Date picker** — range selection mode (`CarbonDateRangePicker`).
- **Modal** — the full-width variant.
- **Button** — expressive mode and link-style semantics.
- **Side nav** — rail mode expands on hover or focus as an overlay.

### Right-to-left support

Every component now renders correctly under `Directionality(rtl)`:
mirrored slider and progress geometry, logical side accents and dividers,
direction-aware submenus, arrow keys, and pagination carets, and a logical
popover caret. `CarbonText` and `CarbonHeading` gain a `textDirection`
override. RTL smoke goldens and a crash-guard sweep back it in CI.

### Fixed

- The determinate progress-bar fill (including the finished and error
  states) never painted; it now fills from the start edge.

### Docs

- Usage-pattern guides under `docs/patterns/`: forms, loading,
  notifications, and status indicators.
- ADR 0002 records the Carbon v12 feature-flag posture; component headers
  name the flagged behaviors Carbide deliberately tracks.
- The gallery gains Fluid typography (live viewport-width slider) and
  Pictograms foundations pages, plus pages for every new component.

Every component ships with spec-lock, state-matrix, semantics, and
four-theme golden tests.

## 0.1.0

Component parity release — closes the remaining gaps against IBM's official
component list, and adds the 2x Grid and the indicator family.

### New components

- **Copy** & **Copy button** — copy-to-clipboard buttons with a transient
  feedback bubble.
- **AI Label** — the AI explainability marker (sizes, inline, and revert
  modes) with an AI-tinted callout; adds the six `ai-*` theme token group.
- **Code snippet** — inline, single-line, and multi-line (show more / show
  less) variants, plus a skeleton.
- **Contained list** — a titled list whose items can carry a leading icon, a
  trailing action, and an `onPressed` that makes the row a layer-contextual
  clickable button.
- **Icon button** — an icon-only button that shows its label in a tooltip.
- **Context menu** — a right-click / long-press menu positioned at the pointer
  and clamped to the viewport.
- **Pagination nav** — page-number navigation with overflow truncation.
- **Aspect ratio** — Carbon's nine fixed ratios.
- **2x Grid** — a responsive 16-column (8 at md, 4 at sm) layout
  (`CarbonGrid` + `CarbonColumn`) with per-breakpoint spans and offsets.
- **Indicators** — badge, icon, and color-blind-safe shape status indicators.
- **Component skeletons** — loading placeholders for the form, selection, and
  structural components.

### Other

- `CarbonPopover` gains `surfaceColor` / `surfaceBorderColor` overrides for
  themed callouts (used by AI Label).
- The example gallery showcases every new component.

Every component ships with spec-lock, state-matrix, semantics, and four-theme
golden tests.

## 0.0.2

Maintenance release — no API or component changes.

- Refresh the gallery screenshots in the README, regenerated from the current
  build (the previous images were from an earlier, broken render).
- Packaging & tooling: trim the published archive with `.pubignore` and scope
  the `.gitignore` lock/editor rules so they no longer reach into the
  `documentation/` submodules, giving a clean `dart pub publish` run.
- Automated pub.dev publishing on `vX.Y.Z` tags via OIDC trusted publishing.

## 0.0.1

Initial public release of **Carbide** — an unofficial Flutter port of the IBM
Carbon Design System, built strictly on Flutter's base widgets (no Material, no
Cupertino).

### Foundations

- Color tokens and the four Carbon themes (White, Gray 10, Gray 90, Gray 100),
  with `CarbonTheme`, `AnimatedCarbonTheme`, and the `CarbonLayer` contextual
  layering model.
- Typography (bundled IBM Plex Sans, Mono, and Serif), spacing/layout tokens,
  motion tokens, and the Carbon icon and pictogram sets.

### Components

- **Foundational:** Button, Tag, Link, Tile, Loading, Progress bar, List,
  Stack, Heading.
- **Forms:** Text input, Text area, Number input, Select, Search, Checkbox,
  Radio button, Toggle, Slider.
- **Composite:** Dropdown, Combo box, Multi-select, Tooltip, Toggletip,
  Overflow menu, Tabs, Accordion, Content switcher, Breadcrumb, Pagination,
  Modal, Notification, Progress indicator, Structured list.
- **Complex & data:** Data table, Date picker, Time picker, File uploader,
  Tree view, Page header, and the UI Shell (header, side nav, switcher).

Every component ships with state-matrix widget tests, golden tests against the
Carbon spec, and semantics/accessibility tests, and is documented on its public
API.

Supports Android, iOS, web, Windows, macOS, and Linux.
