// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// WCAG 2.1 contrast gate (#226): walks the (foreground, background) token
// pairings components actually render — per theme — and asserts the ratio
// class: >=4.5:1 for normal text (SC 1.4.3), >=3:1 for meaningful
// non-text/icons (SC 1.4.11). The themes are plain data, so this is an
// exhaustive value sweep, not a widget test.
//
// Component pairings (tag, notification, content switcher, support status,
// AI, danger and ghost buttons) follow Carbon's component SCSS and run on all
// four themes and their high-contrast adaptations.
//
// Known, upstream-inherited exceptions live in [_allowlist] with citations
// into documentation/carbon/packages/themes/tokens. A high-contrast theme
// inherits its base theme's entry only while the adaptation leaves both
// colors of the pair unchanged. Disabled-state tokens (textDisabled,
// iconDisabled, textOnColorDisabled) are swept only in the high-contrast
// adaptation: WCAG exempts inactive controls, but our adaptation explicitly
// promises readable labels and visible inactive boundaries.

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/a11y.dart';

/// Reads one color token from a theme.
typedef _Token = Color Function(CarbonThemeData);

/// One token pairing under test.
typedef _Pair = ({String name, _Token fg, _Token bg, double floor});

const double _text = 4.5;
const double _nonText = 3.0;

/// [layer] composited over [surface], as a translucent fill renders.
_Token _over(_Token layer, _Token surface) =>
    (CarbonThemeData t) => Color.alphaBlend(layer(t), surface(t));

final List<_Pair> _pairs = <_Pair>[
  // Body text on every surface step.
  for (final (String surface, Color Function(CarbonThemeData) bg)
      in _surfaces) ...<_Pair>[
    (
      name: 'textPrimary on $surface',
      fg: (CarbonThemeData t) => t.textPrimary,
      bg: bg,
      floor: _text,
    ),
    (
      name: 'textSecondary on $surface',
      fg: (CarbonThemeData t) => t.textSecondary,
      bg: bg,
      floor: _text,
    ),
    (
      name: 'textHelper on $surface',
      fg: (CarbonThemeData t) => t.textHelper,
      bg: bg,
      floor: _text,
    ),
    (
      name: 'iconPrimary on $surface',
      fg: (CarbonThemeData t) => t.iconPrimary,
      bg: bg,
      floor: _nonText,
    ),
    (
      name: 'iconSecondary on $surface',
      fg: (CarbonThemeData t) => t.iconSecondary,
      bg: bg,
      floor: _nonText,
    ),
  ],
  // Placeholder text (fields render it on the field layer).
  (
    name: 'textPlaceholder on layer01',
    fg: (CarbonThemeData t) => t.textPlaceholder,
    bg: (CarbonThemeData t) => t.layer01,
    floor: _text,
  ),
  // Validation text.
  (
    name: 'textError on background',
    fg: (CarbonThemeData t) => t.textError,
    bg: (CarbonThemeData t) => t.background,
    floor: _text,
  ),
  (
    name: 'textError on layer01',
    fg: (CarbonThemeData t) => t.textError,
    bg: (CarbonThemeData t) => t.layer01,
    floor: _text,
  ),
  // Button fills.
  (
    name: 'textOnColor on buttonPrimary',
    fg: (CarbonThemeData t) => t.textOnColor,
    bg: (CarbonThemeData t) => t.buttonPrimary,
    floor: _text,
  ),
  (
    name: 'textOnColor on buttonSecondary',
    fg: (CarbonThemeData t) => t.textOnColor,
    bg: (CarbonThemeData t) => t.buttonSecondary,
    floor: _text,
  ),
  (
    name: 'textOnColor on buttonDangerPrimary',
    fg: (CarbonThemeData t) => t.textOnColor,
    bg: (CarbonThemeData t) => t.buttonDangerPrimary,
    floor: _text,
  ),
  (
    name: 'buttonTertiary on background',
    fg: (CarbonThemeData t) => t.buttonTertiary,
    bg: (CarbonThemeData t) => t.background,
    floor: _text,
  ),
  (
    name: 'iconOnColor on buttonPrimary',
    fg: (CarbonThemeData t) => t.iconOnColor,
    bg: (CarbonThemeData t) => t.buttonPrimary,
    floor: _nonText,
  ),
  // Links.
  (
    name: 'linkPrimary on background',
    fg: (CarbonThemeData t) => t.linkPrimary,
    bg: (CarbonThemeData t) => t.background,
    floor: _text,
  ),
  (
    name: 'linkPrimary on layer01',
    fg: (CarbonThemeData t) => t.linkPrimary,
    bg: (CarbonThemeData t) => t.layer01,
    floor: _text,
  ),
  (
    name: 'linkPrimaryHover on background',
    fg: (CarbonThemeData t) => t.linkPrimaryHover,
    bg: (CarbonThemeData t) => t.background,
    floor: _text,
  ),
  (
    name: 'linkSecondary on background',
    fg: (CarbonThemeData t) => t.linkSecondary,
    bg: (CarbonThemeData t) => t.background,
    floor: _text,
  ),
  // Inverse surfaces (tooltips, toasts).
  (
    name: 'textInverse on backgroundInverse',
    fg: (CarbonThemeData t) => t.textInverse,
    bg: (CarbonThemeData t) => t.backgroundInverse,
    floor: _text,
  ),
  (
    name: 'linkInverse on backgroundInverse',
    fg: (CarbonThemeData t) => t.linkInverse,
    bg: (CarbonThemeData t) => t.backgroundInverse,
    floor: _text,
  ),
  // The focus ring must be discernible against the canvas (SC 1.4.11).
  (
    name: 'focus on background',
    fg: (CarbonThemeData t) => t.focus,
    bg: (CarbonThemeData t) => t.background,
    floor: _nonText,
  ),
  // Interactive accent used for selected/active affordances.
  (
    name: 'iconInteractive on background',
    fg: (CarbonThemeData t) => t.iconInteractive,
    bg: (CarbonThemeData t) => t.background,
    floor: _nonText,
  ),
  ..._componentPairs,
];

/// Component token pairings, as Carbon's component SCSS renders them
/// (`packages/styles/scss/components`). Translucent fills are composited
/// over the surface they sit on. Gradient stops, shadows, overlays and
/// skeleton fills are decorative and carry no WCAG floor.
final List<_Pair> _componentPairs = <_Pair>[
  // tag/_mixins.scss tag-theme: text on the fill and the hover fill.
  for (final (String hue, _Token fill, _Token ink, _Token hover)
      in _tagHues) ...<_Pair>[
    (
      name: 'tagColor$hue on tagBackground$hue',
      fg: ink,
      bg: fill,
      floor: _text,
    ),
    (name: 'tagColor$hue on tagHover$hue', fg: ink, bg: hover, floor: _text),
  ],
  // notification/_inline-notification.scss and _actionable-notification.scss.
  for (final (String kind, _Token fill, _Token status, _Token inverse)
      in _notificationKinds) ...<_Pair>[
    (
      name: 'textPrimary on notificationBackground$kind',
      fg: (CarbonThemeData t) => t.textPrimary,
      bg: fill,
      floor: _text,
    ),
    (
      name: 'linkPrimary on notificationBackground$kind',
      fg: (CarbonThemeData t) => t.linkPrimary,
      bg: fill,
      floor: _text,
    ),
    (
      name: 'iconPrimary on notificationBackground$kind',
      fg: (CarbonThemeData t) => t.iconPrimary,
      bg: fill,
      floor: _nonText,
    ),
    (
      name: 'support$kind on notificationBackground$kind',
      fg: status,
      bg: fill,
      floor: _nonText,
    ),
    (
      name: 'support${kind}Inverse on backgroundInverse',
      fg: inverse,
      bg: (CarbonThemeData t) => t.backgroundInverse,
      floor: _nonText,
    ),
  ],
  (
    name: 'linkPrimary on notificationActionHover',
    fg: (CarbonThemeData t) => t.linkPrimary,
    bg: (CarbonThemeData t) => t.notificationActionHover,
    floor: _text,
  ),
  (
    name: 'linkInverse on backgroundInverseHover',
    fg: (CarbonThemeData t) => t.linkInverse,
    bg: (CarbonThemeData t) => t.backgroundInverseHover,
    floor: _text,
  ),
  (
    name: 'notificationActionTertiaryInverse on backgroundInverse',
    fg: (CarbonThemeData t) => t.notificationActionTertiaryInverse,
    bg: (CarbonThemeData t) => t.backgroundInverse,
    floor: _text,
  ),
  for (final (String state, _Token fill) in <(String, _Token)>[
    ('', (CarbonThemeData t) => t.notificationActionTertiaryInverse),
    ('Hover', (CarbonThemeData t) => t.notificationActionTertiaryInverseHover),
    (
      'Active',
      (CarbonThemeData t) => t.notificationActionTertiaryInverseActive,
    ),
  ])
    (
      name:
          'notificationActionTertiaryInverseText on '
          'notificationActionTertiaryInverse$state',
      fg: (CarbonThemeData t) => t.notificationActionTertiaryInverseText,
      bg: fill,
      floor: _text,
    ),
  // content-switcher/_content-switcher.scss low-contrast variant: the track
  // fill sits on the page; hover and selected fills sit on the track. A
  // border-inverse outline marks selection, so the fills carry no floor.
  (
    name: 'textSecondary on contentSwitcherBackground',
    fg: (CarbonThemeData t) => t.textSecondary,
    bg: _switcherTrack,
    floor: _text,
  ),
  (
    name: 'iconSecondary on contentSwitcherBackground',
    fg: (CarbonThemeData t) => t.iconSecondary,
    bg: _switcherTrack,
    floor: _nonText,
  ),
  (
    name: 'focus on contentSwitcherBackground',
    fg: (CarbonThemeData t) => t.focus,
    bg: _switcherTrack,
    floor: _nonText,
  ),
  (
    name: 'textPrimary on contentSwitcherBackgroundHover',
    fg: (CarbonThemeData t) => t.textPrimary,
    bg: _over(
      (CarbonThemeData t) => t.contentSwitcherBackgroundHover,
      _switcherTrack,
    ),
    floor: _text,
  ),
  (
    name: 'textPrimary on contentSwitcherSelected',
    fg: (CarbonThemeData t) => t.textPrimary,
    bg: _over((CarbonThemeData t) => t.contentSwitcherSelected, _switcherTrack),
    floor: _text,
  ),
  // Status icons: field validation, inline loading and notifications. No
  // Carbon or Carbide component renders the support-caution tokens.
  for (final (String surface, _Token bg) in _surfaces)
    for (final (String status, _Token fg) in _supportStatuses)
      (name: 'support$status on $surface', fg: fg, bg: bg, floor: _nonText),
  // shape-indicator/_shape-indicator.scss: the outline of the medium, low and
  // cautious shapes separates their pale fills from the surface.
  for (final (String surface, _Token bg) in _surfaces) ...<_Pair>[
    (
      name: 'statusOrangeOutline on $surface',
      fg: (CarbonThemeData t) => t.statusOrangeOutline!,
      bg: bg,
      floor: _nonText,
    ),
    (
      name: 'statusYellowOutline on $surface',
      fg: (CarbonThemeData t) => t.statusYellowOutline!,
      bg: bg,
      floor: _nonText,
    ),
  ],
  // AI label callout (slug/_slug.scss) and AI field aura
  // (utilities/_ai-gradient.scss).
  (
    name: 'textPrimary on aiPopoverBackground',
    fg: (CarbonThemeData t) => t.textPrimary,
    bg: (CarbonThemeData t) => t.aiPopoverBackground,
    floor: _text,
  ),
  (
    name: 'textSecondary on aiPopoverBackground',
    fg: (CarbonThemeData t) => t.textSecondary,
    bg: (CarbonThemeData t) => t.aiPopoverBackground,
    floor: _text,
  ),
  (
    name: 'textPrimary on aiAuraHoverBackground',
    fg: (CarbonThemeData t) => t.textPrimary,
    bg: (CarbonThemeData t) => t.aiAuraHoverBackground,
    floor: _text,
  ),
  (
    name: 'textPrimary on aiAuraStart over field01',
    fg: (CarbonThemeData t) => t.textPrimary,
    bg: _over(
      (CarbonThemeData t) => t.aiAuraStart,
      (CarbonThemeData t) => t.field01,
    ),
    floor: _text,
  ),
  (
    name: 'aiBorderStrong on aiAuraStartSm over field01',
    fg: (CarbonThemeData t) => t.aiBorderStrong,
    bg: _over(
      (CarbonThemeData t) => t.aiAuraStartSm,
      (CarbonThemeData t) => t.field01,
    ),
    floor: _nonText,
  ),
  // button/_button.scss danger tertiary and danger ghost: the label on the
  // page, then text-on-color over the hover fill.
  (
    name: 'buttonDangerSecondary on background',
    fg: (CarbonThemeData t) => t.buttonDangerSecondary,
    bg: (CarbonThemeData t) => t.background,
    floor: _text,
  ),
  (
    name: 'buttonDangerSecondary on layer01',
    fg: (CarbonThemeData t) => t.buttonDangerSecondary,
    bg: (CarbonThemeData t) => t.layer01,
    floor: _text,
  ),
  (
    name: 'textOnColor on buttonDangerHover',
    fg: (CarbonThemeData t) => t.textOnColor,
    bg: (CarbonThemeData t) => t.buttonDangerHover,
    floor: _text,
  ),
  // button/_button.scss ghost hover: link-primary-hover label and
  // icon-primary icon over the translucent background-hover fill.
  for (final (String surface, _Token bg) in _surfaces.take(2)) ...<_Pair>[
    (
      name: 'linkPrimaryHover on backgroundHover over $surface',
      fg: (CarbonThemeData t) => t.linkPrimaryHover,
      bg: _over((CarbonThemeData t) => t.backgroundHover, bg),
      floor: _text,
    ),
    (
      name: 'iconPrimary on backgroundHover over $surface',
      fg: (CarbonThemeData t) => t.iconPrimary,
      bg: _over((CarbonThemeData t) => t.backgroundHover, bg),
      floor: _nonText,
    ),
    // search/_search.scss expandable magnifier: the icon-primary icon over
    // the translucent background-selected pressed fill.
    (
      name: 'iconPrimary on backgroundSelected over $surface',
      fg: (CarbonThemeData t) => t.iconPrimary,
      bg: _over((CarbonThemeData t) => t.backgroundSelected, bg),
      floor: _nonText,
    ),
  ],
];

final _Token _switcherTrack = _over(
  (CarbonThemeData t) => t.contentSwitcherBackground,
  (CarbonThemeData t) => t.background,
);

final List<(String, _Token, _Token, _Token)> _tagHues =
    <(String, _Token, _Token, _Token)>[
      (
        'Red',
        (t) => t.tagBackgroundRed,
        (t) => t.tagColorRed,
        (t) => t.tagHoverRed,
      ),
      (
        'Magenta',
        (t) => t.tagBackgroundMagenta,
        (t) => t.tagColorMagenta,
        (t) => t.tagHoverMagenta,
      ),
      (
        'Purple',
        (t) => t.tagBackgroundPurple,
        (t) => t.tagColorPurple,
        (t) => t.tagHoverPurple,
      ),
      (
        'Blue',
        (t) => t.tagBackgroundBlue,
        (t) => t.tagColorBlue,
        (t) => t.tagHoverBlue,
      ),
      (
        'Cyan',
        (t) => t.tagBackgroundCyan,
        (t) => t.tagColorCyan,
        (t) => t.tagHoverCyan,
      ),
      (
        'Teal',
        (t) => t.tagBackgroundTeal,
        (t) => t.tagColorTeal,
        (t) => t.tagHoverTeal,
      ),
      (
        'Green',
        (t) => t.tagBackgroundGreen,
        (t) => t.tagColorGreen,
        (t) => t.tagHoverGreen,
      ),
      (
        'Gray',
        (t) => t.tagBackgroundGray,
        (t) => t.tagColorGray,
        (t) => t.tagHoverGray,
      ),
      (
        'CoolGray',
        (t) => t.tagBackgroundCoolGray,
        (t) => t.tagColorCoolGray,
        (t) => t.tagHoverCoolGray,
      ),
      (
        'WarmGray',
        (t) => t.tagBackgroundWarmGray,
        (t) => t.tagColorWarmGray,
        (t) => t.tagHoverWarmGray,
      ),
    ];

final List<(String, _Token, _Token, _Token)> _notificationKinds =
    <(String, _Token, _Token, _Token)>[
      (
        'Error',
        (t) => t.notificationBackgroundError,
        (t) => t.supportError,
        (t) => t.supportErrorInverse,
      ),
      (
        'Success',
        (t) => t.notificationBackgroundSuccess,
        (t) => t.supportSuccess,
        (t) => t.supportSuccessInverse,
      ),
      (
        'Info',
        (t) => t.notificationBackgroundInfo,
        (t) => t.supportInfo,
        (t) => t.supportInfoInverse,
      ),
      (
        'Warning',
        (t) => t.notificationBackgroundWarning,
        (t) => t.supportWarning,
        (t) => t.supportWarningInverse,
      ),
    ];

final List<(String, _Token)> _supportStatuses = <(String, _Token)>[
  ('Error', (t) => t.supportError),
  ('Success', (t) => t.supportSuccess),
  ('Warning', (t) => t.supportWarning),
  ('Info', (t) => t.supportInfo),
];

final List<(String, Color Function(CarbonThemeData))> _surfaces =
    <(String, Color Function(CarbonThemeData))>[
      ('background', (CarbonThemeData t) => t.background),
      ('layer01', (CarbonThemeData t) => t.layer01),
      ('layer02', (CarbonThemeData t) => t.layer02),
      ('layer03', (CarbonThemeData t) => t.layer03),
    ];

final List<(String, Color Function(CarbonThemeData))> _neutralSurfaces = [
  ..._surfaces,
  ('field01', (t) => t.field01),
  ('field02', (t) => t.field02),
  ('field03', (t) => t.field03),
  ('fieldHover01', (t) => t.fieldHover01),
  ('fieldHover02', (t) => t.fieldHover02),
  ('fieldHover03', (t) => t.fieldHover03),
  ('layerHover01', (t) => t.layerHover01),
  ('layerHover02', (t) => t.layerHover02),
  ('layerHover03', (t) => t.layerHover03),
  ('layerSelected01', (t) => t.layerSelected01),
  ('layerSelected02', (t) => t.layerSelected02),
  ('layerSelected03', (t) => t.layerSelected03),
  ('layerSelectedHover01', (t) => t.layerSelectedHover01),
  ('layerSelectedHover02', (t) => t.layerSelectedHover02),
  ('layerSelectedHover03', (t) => t.layerSelectedHover03),
];

final List<_Pair> _highContrastPairs = [
  for (final (surface, bg) in _neutralSurfaces) ...[
    (
      name: 'boundary on $surface',
      fg: (t) => t.borderSubtle00,
      bg: bg,
      floor: _nonText,
    ),
    (name: 'focus on $surface', fg: (t) => t.focus, bg: bg, floor: _nonText),
  ],
  for (final (surface, bg) in [
    ..._surfaces,
    ('field01', (CarbonThemeData t) => t.field01),
    ('field02', (CarbonThemeData t) => t.field02),
    ('field03', (CarbonThemeData t) => t.field03),
    ('buttonDisabled', (CarbonThemeData t) => t.buttonDisabled),
  ]) ...[
    (
      name: 'disabled text on $surface',
      fg: (t) => t.textDisabled,
      bg: bg,
      floor: _text,
    ),
    (
      name: 'disabled icon on $surface',
      fg: (t) => t.iconDisabled,
      bg: bg,
      floor: _nonText,
    ),
  ],
  for (final (surface, bg) in _surfaces)
    (
      name: 'disabled selected-tile boundary on $surface',
      fg: (t) => t.layerSelectedDisabled,
      bg: bg,
      floor: _nonText,
    ),
  (
    name: 'disabled button label',
    fg: (t) => t.textOnColorDisabled,
    bg: (t) => t.buttonDisabled,
    floor: _text,
  ),
  (
    name: 'disabled button icon',
    fg: (t) => t.iconOnColorDisabled,
    bg: (t) => t.buttonDisabled,
    floor: _nonText,
  ),
  (
    name: 'inverse boundary',
    fg: (t) => t.borderInverse,
    bg: (t) => t.backgroundInverse,
    floor: _nonText,
  ),
  // content-switcher/_content-switcher.scss, slug/_slug.scss and
  // tag/_tag.scss draw border-inverse outlines on normal surfaces.
  for (final (surface, bg) in _surfaces.take(2))
    (
      name: 'borderInverse on $surface',
      fg: (t) => t.borderInverse,
      bg: bg,
      floor: _nonText,
    ),
  (
    name: 'inverse focus',
    fg: (t) => t.focusInverse,
    bg: (t) => t.backgroundInverse,
    floor: _nonText,
  ),
  // AI table rows (data-table/_data-table.scss `ai-table-gradient`), at the
  // strongest point of each aura.
  (
    name: 'textSecondary on aiAuraStartSm over layer01',
    fg: (CarbonThemeData t) => t.textSecondary,
    bg: _over(
      (CarbonThemeData t) => t.aiAuraStartSm,
      (CarbonThemeData t) => t.layer01,
    ),
    floor: _text,
  ),
  (
    name: 'textPrimary on aiAuraStartSm over layerSelected01',
    fg: (CarbonThemeData t) => t.textPrimary,
    bg: _over(
      (CarbonThemeData t) => t.aiAuraStartSm,
      (CarbonThemeData t) => t.layerSelected01,
    ),
    floor: _text,
  ),
  (
    name: 'textPrimary on aiAuraHoverStart over aiAuraHoverBackground',
    fg: (CarbonThemeData t) => t.textPrimary,
    bg: _over(
      (CarbonThemeData t) => t.aiAuraHoverStart,
      (CarbonThemeData t) => t.aiAuraHoverBackground,
    ),
    floor: _text,
  ),
  (
    name: 'dual focus strokes',
    fg: (t) => t.focusInset,
    bg: (t) => t.focus,
    floor: _nonText,
  ),
];

/// Upstream-inherited pairs that do not meet the floor, keyed
/// `'<theme>: <pair name>'`, each citing the upstream token choice.
///
/// Populate only with pairs whose values match upstream exactly: each entry
/// cites the Carbon v11.123.0 DTCG token files
/// (`documentation/carbon/packages/themes/tokens/themes/<theme>/`) that
/// produce the same ratio. High-contrast themes inherit an entry while their colors
/// for the pair are unchanged; see [_allowlistKey].
final Map<String, String> _allowlist = <String, String>{
  // Placeholder text is 40%-alpha text-primary in every theme: sub-AA by
  // construction.
  for (final (String theme, String ink) in _placeholderInks)
    '$theme: textPlaceholder on layer01':
        '${_tokens(theme)} text-placeholder = {$ink} at alpha 0.4',
  // Carbon's third layer step in the dark themes is a constrained surface
  // for secondary inks and status colors.
  'g90: textSecondary on layer03':
      '${_tokens('g90')} text-secondary = {gray.30} over layer-03 = {gray.60}',
  'g90: textHelper on layer03':
      '${_tokens('g90')} text-helper = {gray.30} over layer-03 = {gray.60}',
  'g90: iconSecondary on layer03':
      '${_tokens('g90')} icon-secondary = {gray.30} over layer-03 = {gray.60}',
  'g100: textHelper on layer03':
      '${_tokens('g100')} text-helper = {gray.40} over layer-03 = {gray.70}',
  for (final (String theme, String status, String ink, String layer)
      in _darkStatusOnLayers)
    '$theme: support$status on $layer':
        '${_tokens(theme)} support-${status.toLowerCase()} = {$ink} over '
        '${_layerTokens[layer]} = ${_darkLayers[theme]![layer]}',
  // The dark themes' status outlines equal their fills.
  for (final (String status, String ink) in <(String, String)>[
    ('Orange', 'orange.40'),
    ('Yellow', 'yellow.30'),
  ])
    'g90: status${status}Outline on layer03':
        '${_tokens('g90', 'status')} status-${status.toLowerCase()}-outline = '
        '{$ink} over layer-03 = {gray.60}',
  // Warning icons pair yellow-30 with a black-100 inner glyph
  // (text-input/_text-input.scss, notification/_inline-notification.scss,
  // notification/_toast-notification.scss); the yellow-to-surface edge is
  // sub-AA by design.
  for (final theme in <String>['white', 'g10']) ...<String, String>{
    for (final surface in <String>[
      'background',
      'layer01',
      'layer02',
      'layer03',
    ])
      '$theme: supportWarning on $surface':
          '${_tokens(theme)} support-warning = {yellow.30} over '
          '${_layerTokens[surface]} = ${_lightLayers[theme]![surface]}',
    '$theme: supportWarning on notificationBackgroundWarning':
        '${_tokens(theme)} support-warning = {yellow.30} over '
        '${_tokens(theme, 'notification')} notification-background-warning '
        '= {yellow.10}',
    // utilities/_ai-gradient.scss: the AI field's bottom border over its aura.
    '$theme: aiBorderStrong on aiAuraStartSm over field01':
        '${_tokens(theme)} ai-border-strong = {blue.50} over '
        'ai-aura-start-sm = {blue.50} at alpha 0.16 over field-01 = '
        '${_lightLayers[theme]!['layer01']}',
  },
  for (final theme in <String>['g90', 'g100'])
    '$theme: supportWarningInverse on backgroundInverse':
        '${_tokens(theme)} support-warning-inverse = {yellow.30} over '
        'background-inverse = {gray.10}',
  // High-contrast actionable notifications: the ghost action's hover fill.
  for (final (String theme, String ink, String hover) in _inverseHoverLinks)
    '$theme: linkInverse on backgroundInverseHover':
        '${_tokens(theme)} link-inverse = {$ink} over '
        'background-inverse-hover = {$hover}',
  'g90: linkPrimary on notificationActionHover':
      '${_tokens('g90')} link-primary = {blue.40} over '
      '${_tokens('g90', 'notification')} notification-action-hover = '
      '{gray.80Hover}',
  // Dark tags: 20-step ink over the 70-step hover fill.
  for (final theme in <String>['g90', 'g100'])
    for (final hue in <String>['Blue', 'Cyan', 'Green', 'Magenta'])
      '$theme: tagColor$hue on tagHover$hue':
          '${_tokens(theme, 'tag')} tag-color-${hue.toLowerCase()} = '
          '{${hue.toLowerCase()}.20} over tag-hover-${hue.toLowerCase()} = '
          '{${hue.toLowerCase()}.70Hover}',
};

String _tokens(String theme, [String file = 'theme']) =>
    'themes/tokens/themes/$theme/$file.tokens.json';

const List<(String, String)> _placeholderInks = <(String, String)>[
  ('white', 'gray.100'),
  ('g10', 'gray.100'),
  ('g90', 'gray.10'),
  ('g100', 'gray.10'),
];

const Map<String, String> _layerTokens = <String, String>{
  'background': 'background',
  'layer01': 'layer-01',
  'layer02': 'layer-02',
  'layer03': 'layer-03',
};

const Map<String, Map<String, String>> _lightLayers =
    <String, Map<String, String>>{
      'white': <String, String>{
        'background': '{white}',
        'layer01': '{gray.10}',
        'layer02': '{white}',
        'layer03': '{gray.10}',
      },
      'g10': <String, String>{
        'background': '{gray.10}',
        'layer01': '{white}',
        'layer02': '{gray.10}',
        'layer03': '{white}',
      },
    };

const Map<String, Map<String, String>> _darkLayers =
    <String, Map<String, String>>{
      'g90': <String, String>{'layer02': '{gray.70}', 'layer03': '{gray.60}'},
      'g100': <String, String>{'layer03': '{gray.70}'},
    };

const List<(String, String, String, String)> _darkStatusOnLayers =
    <(String, String, String, String)>[
      ('g90', 'Error', 'red.40', 'layer03'),
      ('g90', 'Info', 'blue.50', 'layer02'),
      ('g90', 'Info', 'blue.50', 'layer03'),
      ('g90', 'Success', 'green.40', 'layer03'),
      ('g90', 'Warning', 'yellow.30', 'layer03'),
      ('g100', 'Error', 'red.50', 'layer03'),
      ('g100', 'Info', 'blue.50', 'layer03'),
    ];

const List<(String, String, String)> _inverseHoverLinks =
    <(String, String, String)>[
      ('white', 'blue.40', 'gray.80Hover'),
      ('g10', 'blue.40', 'gray.80Hover'),
      ('g90', 'blue.60', 'gray.10Hover'),
      ('g100', 'blue.60', 'gray.10Hover'),
    ];

const String _highContrast = ' high contrast';

/// The [_allowlist] key that covers [pair] in [theme], if any.
///
/// A high-contrast theme falls back to its base theme's entry only when the
/// adaptation leaves both colors unchanged, so the exception is still the
/// upstream one.
String? _allowlistKey(
  String theme,
  _Pair pair,
  Map<String, CarbonThemeData> themes,
) {
  final String key = '$theme: ${pair.name}';
  if (_allowlist.containsKey(key) || !theme.endsWith(_highContrast)) {
    return _allowlist.containsKey(key) ? key : null;
  }
  final String base = theme.substring(0, theme.length - _highContrast.length);
  final CarbonThemeData upstream = themes[base]!;
  final CarbonThemeData adapted = themes[theme]!;
  final bool unchanged =
      pair.fg(upstream) == pair.fg(adapted) &&
      pair.bg(upstream) == pair.bg(adapted);
  final String inherited = '$base: ${pair.name}';
  return unchanged && _allowlist.containsKey(inherited) ? inherited : null;
}

void main() {
  final Map<String, CarbonThemeData> themes = <String, CarbonThemeData>{
    'white': CarbonThemeData.white,
    'g10': CarbonThemeData.gray10,
    'g90': CarbonThemeData.gray90,
    'g100': CarbonThemeData.gray100,
  };
  themes.addAll({
    for (final entry in themes.entries)
      '${entry.key} high contrast': CarbonThemeData.highContrast(entry.value),
  });

  group('WCAG 2.1 token-pair contrast sweep', () {
    for (final MapEntry<String, CarbonThemeData> theme in themes.entries) {
      test(theme.key, () {
        final List<String> failures = <String>[];
        for (final _Pair pair in [
          ..._pairs,
          if (theme.key.endsWith('high contrast')) ..._highContrastPairs,
        ]) {
          final String key = '${theme.key}: ${pair.name}';
          final String? allowed = _allowlistKey(theme.key, pair, themes);
          final double ratio = wcagContrastRatio(
            pair.fg(theme.value),
            pair.bg(theme.value),
          );
          final bool passes = ratio >= pair.floor;
          if (passes) {
            expect(
              allowed,
              isNull,
              reason:
                  '$key now passes (${ratio.toStringAsFixed(2)}:1) — '
                  'remove its stale allowlist entry $allowed.',
            );
          } else if (allowed == null) {
            failures.add(
              '$key = ${ratio.toStringAsFixed(2)}:1 '
              '(needs ${pair.floor}:1)',
            );
          }
        }
        expect(
          failures,
          isEmpty,
          reason:
              'Token pairs below their WCAG floor and not allowlisted:\n'
              '${failures.join('\n')}',
        );
      });
    }
  });

  test('allowlist entries cite Carbon tokens and name swept base pairs', () {
    final Set<String> pairs = {for (final _Pair pair in _pairs) pair.name};
    for (final MapEntry<String, String> entry in _allowlist.entries) {
      final [String theme, String pair] = entry.key.split(': ');
      expect(
        <String>{'white', 'g10', 'g90', 'g100'},
        contains(theme),
        reason: '${entry.key} must name a base theme',
      );
      expect(pairs, contains(pair), reason: '${entry.key} is not swept');
      expect(
        entry.value,
        startsWith('themes/tokens/themes/$theme/'),
        reason: '${entry.key} must cite its theme tokens',
      );
    }
  });

  for (final entry in themes.entries.where(
    (e) => e.key.endsWith('high contrast'),
  )) {
    test('${entry.key} filled controls retain a contrasting focus stroke', () {
      final theme = entry.value;
      for (final fill in [
        theme.buttonPrimary,
        theme.buttonSecondary,
        theme.buttonDangerPrimary,
      ]) {
        expect(
          [
            wcagContrastRatio(theme.focus, fill),
            wcagContrastRatio(theme.background, fill),
          ].any((ratio) => ratio >= _nonText),
          isTrue,
          reason: 'The button focus or inner background stroke must contrast with the fill.',
        );
      }
    });
  }
}
