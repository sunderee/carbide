# Accessibility semantics

Carbide uses Flutter's public semantics APIs. Applications supply the meaning
of their content and localized labels. This policy covers static tags, lists,
and code snippets; platform preferences are described in
[theming and layers](theming-and-layers.md#increased-contrast-accessibility)
and [loading motion](patterns/loading.md#accessibility).

## Static tags

`CarbonTag.label` is ordinary accessible text, including the complete label
when the visible pill truncates it. Disabled styling does not hide that text
or turn a static tag into a control. Leading icons are decorative; communicate
status in words rather than relying on a color or icon alone.

The #318 investigation found that a status such as “Active” was already
present once in the semantics tree. An extra component `semanticLabel` or
`status` parameter is therefore unnecessary. To provide context, replace the
label using Flutter's existing API:

```dart
Semantics(
  label: 'Service status: Active',
  excludeSemantics: true,
  child: const CarbonTag(label: 'Active'),
);
```

Use `ExcludeSemantics` around a tag only when it repeats information already
available nearby or is purely decorative. Do not exclude the only status
label. Static tags do not announce updates automatically; applications decide
whether a changing status needs a localized live region.

## Lists

`CarbonOrderedList` and `CarbonUnorderedList` provide
`SemanticsRole.list` containers and `SemanticsRole.listItem` nodes for their
direct children. Nested lists keep their own containers. Item traversal follows
the supplied order in LTR and RTL. Text, visible markers and interactive child
controls remain available; controls keep their own actions rather than being
merged into one list label. Empty lists have no item nodes, and Flutter may
omit their zero-area container.

Before #318, list content and markers were readable, but there were no list
roles. The supported roles now supply that missing structure without adding
synthetic “item N of M” strings. With Flutter 3.47.6, the web backend exposes
`role="list"` and `role="listitem"`, including the nested DOM hierarchy.
It does not emit `aria-setsize`, `aria-posinset` or an explicit nesting-depth
attribute for these widgets. The hierarchy and direct child counts are present;
the exact spoken count, position or depth depends on the browser and assistive
technology. Carbide does not promise a particular announcement.

## Keyboard typeahead

Menu typeahead accepts one Unicode letter or number grapheme, including
supplementary characters such as Deseret letters and a letter with combining
marks. It searches after the current item, skips disabled rows and wraps around.
Repeated characters cycle through matching labels. Overflow, menu-button and
context-menu consumers inherit this behavior from `CarbonMenu`.

Menu, Select and Dropdown compare Unicode lowercase prefixes with a limited
Latin-1 fold: accents and stroked letters match ASCII (`e` matches `Éditer`,
`u` matches `Über`), and `æ`, `þ`, `ß` expand to `ae`, `th`, `ss`. Combining
marks U+0300–036F are removed from Latin-base graphemes, so composed `É` and
decomposed `E` plus an acute accent match consistently. Other scripts and
extended Latin letters retain their marks after lowercasing: for example,
`ć` remains distinct from `c`. This policy does not provide full NFD
normalization, full Unicode case folding or locale-specific collation.
Visible and accessible labels retain their original spelling.

Each keystroke searches independently; there is no prefix buffer or timeout.
Select and Dropdown also retain their existing support for a multi-character
`KeyEvent.character` prefix and punctuation. Menu retains letter/number-only
single-character cycling. Editable ComboBox and MultiSelect use their text
query filters; this navigation policy does not change those filters.

## Data tables

Selection checkboxes and radio buttons fill their 48px cell and the row's
height. The size of the table therefore decides the size of the target:

| `CarbonTableSize` | Selection target | 48px touch guideline |
|---|---|---|
| `xs` | 48 × 24px | No |
| `sm` | 48 × 32px | No |
| `md` | 48 × 40px | No |
| `lg` (default) | 48 × 48px | Yes |
| `xl` | 48 × 64px | Yes |

Every size meets the 24px minimum of
[WCAG 2.2 SC 2.5.8](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html).
Use `lg` or `xl` for touch, and keep the smaller sizes for dense layouts used
with a pointer or keyboard. Carbon v11.123.0 draws checkbox cells at 40px or
less; Carbide keeps the wider cell so that `lg` rows remain usable by touch.

Row AI labels and expansion chevrons keep a 24px target at every row size, as
Carbon does for the `mini` AI label. The expand-all header toggle fills its
cell. Targets do not grow with text, except where a scaled AI label is larger
than 24px.

`CarbonInlineCheckbox` in a boolean column has a 24 × 24px target by default.
Pass `targetSize: Size.square(48)` for touch. Its `semanticsLabel` should name
the record as well as the setting ("Back up Load balancer 1"), because
assistive technology does not add the column header to the name. For the same
reason, set `CarbonAILabel.label` on each `CarbonTableRow.aiLabel`; the default
gives every row a button named "AI Show information".

Reading and Tab order within a row is AI label, expansion, selection, then the
cells, in LTR and RTL.

## Pointer focus

Clicking or tapping a checkbox, radio button, toggle, selectable tag, selectable
tile or radio tile focuses it, as in Carbon, where the browser focuses the
input. Read-only controls take focus too; disabled ones do not. Tab and the
arrow keys then continue from that control.

The focus ring marks keyboard focus only. A click or tap leaves it off, and
hides it on a control that already had keyboard focus; the next key other than a
modifier shows it. Carbon's stylesheets use `:focus`, so Carbon also draws the
ring after a click. Custom controls opt in with `CarbonInteraction.focusOnTap`.

## Tree views

A `CarbonTreeView` row always exposes its full label as its accessible name,
even when the visible label ends in an ellipsis. A truncated label also shows
its full text in a tooltip when the pointer hovers the label or the row gains
focus by any means other than a click or touch. Moving focus to another row or
pressing Escape hides it. That Escape does not reach an enclosing dialog; the
next one does. The tooltip is excluded from semantics, so assistive technology
reads the label once, and it adds no Tab stop.

[Carbon v11.123.0](https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/react/src/components/TreeView/TreeNode.tsx#L314-L342)
(`472442bb88ab`) puts the React tooltip on a button nested in the row. Hovering
the label opens it, but arrow keys do not: a keyboard user has to press Tab
again to reach that button. Carbide rows have one focus stop, so row focus opens
the tooltip, as in Carbon's
[web component](https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/web-components/src/components/tree-view/tree-node.ts#L108-L119).

## File uploader rows

A `CarbonFileUploaderItem` always exposes its full file name to assistive
technology. While the name is truncated it is also a Tab stop, placed before the
remove control. Hovering or focusing it shows the full name in a tooltip, and
Escape hides that tooltip without reaching an enclosing dialog. A name that fits
adds no Tab stop. The tooltip is excluded from semantics, so the name is read
once.

[Carbon v11.123.0](https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/react/src/components/FileUploader/FileUploaderItem.tsx#L148-L176)
(`472442bb88ab`) makes the truncated name a button that does nothing when
pressed. Carbide keeps the focus stop but not the button role.

## Page headers

`CarbonPageHeader` exposes its full title as a heading even when the visible
text is ellipsized. `headingLevel` defaults to one and accepts one through
six; set a deeper level when embedding it beneath an existing page heading,
as the gallery does. The productive-heading-04 visual style stays fixed.
Subtitle and body are supporting prose. The container has no generic English
announcement: the caller's title supplies the accessible name and language.

Flutter 3.47.6 renders native `h1`–`h6` elements on web; browsers expose their
heading role and numeric level. Its Android
[bridge](https://github.com/flutter/flutter/blob/5fc346839b5d0eef006ed8404392afb4dfae428d/engine/src/flutter/shell/platform/android/io/flutter/view/BaseRoleConfigurator.java#L141)
calls `AccessibilityNodeInfo.setHeading` for positive levels on API 28 and
later, covered by its [native heading regression](https://github.com/flutter/flutter/blob/5fc346839b5d0eef006ed8404392afb4dfae428d/engine/src/flutter/shell/platform/android/test/io/flutter/view/AccessibilityBridgeTest.java#L3256).
On iOS the [bridge](https://github.com/flutter/flutter/blob/5fc346839b5d0eef006ed8404392afb4dfae428d/engine/src/flutter/shell/platform/darwin/ios/framework/Source/SemanticsObject.mm#L842)
supplies `UIAccessibilityTraitHeader`. Live iOS 26.5 simulator inspection
confirmed that trait on the title and ordinary static-text traits on its
subtitle/body, compared with the missing heading trait before the fix.
Android evidence is bridge/regression-source inspection; spoken TalkBack
and VoiceOver output is not claimed. Native traits identify a heading,
while the numeric hierarchy is exposed by the web mapping.

Responsive actions, tag `+N` disclosure, truncated-title tooltips and the
hero/content slot are separate visual follow-ups:
[#395](https://github.com/sunderee/carbide/issues/395),
[#396](https://github.com/sunderee/carbide/issues/396),
[#397](https://github.com/sunderee/carbide/issues/397), and
[#398](https://github.com/sunderee/carbide/issues/398).

## Dialogs

`CarbonModal` and a modal `CarbonDialog` expose one route node with a name and
an optional description. A non-modal `CarbonDialog` exposes a named group
instead and does not scope a route.

| | Name | Description |
|---|---|---|
| `CarbonModal` | `title` | `semanticDescription`, else the body text when `danger` |
| `CarbonDialog` | `semanticLabel`, else the first `CarbonDialogTitle` | `semanticDescription` |

This follows Carbon v11.123.0 (`472442bb88ab`): `Dialog.tsx:235-288` labels the
dialog from its title, `ComposedModal.tsx:656` accepts `aria-describedby`, and
`Modal.tsx:585-588` describes alert dialogs by their body. The body text is
what assistive technology can read there, including control labels but not
excluded content. Pass an empty `semanticDescription` to leave a danger modal
without a description.

`CarbonDialogCloseButton` shows its label in a tooltip on hover and focus. The
tooltip is excluded from semantics, so assistive technology reads the label
once, from the button. Escape hides the tooltip and reaches the dialog in the
same press, because the browser cancels a native `<dialog>` either way.

The description is the node's semantics `hint`. Flutter 3.50.4 maps a hint to
`aria-description` on ordinary nodes, including the non-modal group, but its
route role renders only the name. A small web bridge sets `aria-description` on
the modal element. The gallery's
[native web test](../example/integration_test/dialog_focus_test.dart) checks
both attributes in Chromium.

On the web a modal is `role="region"`, not `role="dialog"`. Flutter 3.50.4 pairs
its dialog role with `aria-modal` and then moves its live region into the dialog
for each announcement. Overlapping announcements leave it there, and closing the
dialog removes it, which silences later announcements. The page behind a modal
is excluded from semantics either way. Spoken TalkBack, VoiceOver and desktop
screen-reader output has not been evaluated.

## Toggletips and AI labels

The `CarbonToggletip` trigger, default or custom, and the `CarbonAILabel`
trigger are disclosure buttons. They report `Semantics.expanded`: false while
the callout is closed and true while it is open. On the web this is
`aria-expanded`. They also expose semantic tap and focus actions, so assistive
technology can open and close the callout. The AI label's revert button opens
nothing, so it has no expanded state.

The trigger is not described by the callout content. This follows
[Carbon v11.123.0](https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/react/src/components/Toggletip/index.tsx#L127-L133),
which stopped adding `aria-describedby`. Carbon also sets `aria-controls`;
Carbide does not. The callout keeps its own nodes, so links and buttons inside
it stay reachable.

## Code snippets

Single- and multi-line snippets expose their code text. Copy and expand
controls remain separate actions. The full multi-line text remains available
when the visual block is collapsed. A copyable inline snippet exposes one
button label combining `copyLabel` and the code; a non-copyable inline snippet
exposes plain text. Use localized `copyLabel`, `showMoreText` and
`showLessText` values where needed.

Snippets do not create landmarks automatically: an inline token inside prose
does not need its own landmark. For an important standalone block, the caller
supplies a useful contextual region name while preserving the code and controls:

```dart
Semantics(
  role: SemanticsRole.region,
  container: true,
  explicitChildNodes: true,
  label: 'Install command',
  child: const CarbonCodeSnippet(code: 'flutter pub add carbide'),
);
```

Do not repeat the code in the region label or exclude the snippet's children;
either can produce duplicated content or hide its actions. A heading may be
more appropriate when the block belongs to an already named section.

## Investigation and platform scope

The #318 policy is backed by
[`static_semantics_test.dart`](../test/components/static_semantics_test.dart)
and the gallery's
[native web test](../example/integration_test/static_semantics_test.dart).
The VM dumps and browser DOM/accessibility tree cover ordinary, disabled,
truncated and excluded tags; flat/nested ordered and unordered lists;
interactive list children; all snippet variants; and code-region composition.

Representative structure, omitting layout nodes:

```text
tag: text "Active"                          (no action)
list                                      (role=list)
  item                                    (role=listItem)
    text "1."
    text "Parent"
    list                                  (role=list)
      item -> text "a.", text "Nested Alpha"
      item -> text "b.", text "Nested Beta"
  item -> text "2.", text "Sibling"
region "Install command"                  (role=region, caller supplied)
  text "flutter pub add carbide"
  button "Copy to clipboard"
```

Browser validation establishes roles, content, nesting and working actions.
TalkBack and VoiceOver spoken output has not been evaluated in this
investigation; device testing was waived for #318. No Safari MCP server was
available. These observations do not claim spoken screen-reader results.

Flutter documents the platform mapping in
[`SemanticsRole`](https://api.flutter.dev/flutter/dart-ui/SemanticsRole.html)
and the composition APIs in
[`Semantics`](https://api.flutter.dev/flutter/widgets/Semantics-class.html).
