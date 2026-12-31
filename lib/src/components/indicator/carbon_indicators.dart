// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/{badge,icon,shape}-indicator/
//   react/src/components/{BadgeIndicator,IconIndicator,ShapeIndicator}
//   themes/src/component-tokens/status/tokens.ts
//
// The indicator family: a notification badge, an icon status indicator, and a
// shape status indicator (colour-blind-safe). Icon/Shape convey status by
// shape *and* an always-present label, not colour alone.

import 'package:flutter/widgets.dart';

import '../../foundations/colors.dart';
import '../../foundations/layout.dart';
import '../../foundations/typography.dart';
import '../../icons/carbon_icon.dart';
import '../../icons/carbon_icon_data.dart';
import '../../icons/carbon_icon_painter.dart';
import '../../icons/carbon_icons.dart';
import '../../theme/carbon_theme.dart';
import '../../theme/carbon_theme_data.dart';

/// Carbon's generated status tokens, including consumer theme overrides.
enum _Status {
  red,
  orange,
  yellow,
  purple,
  green,
  blue,
  gray;

  Color resolve(CarbonThemeData theme) {
    return switch (this) {
      _Status.red => theme.statusRed,
      _Status.orange => theme.statusOrange,
      _Status.yellow => theme.statusYellow,
      _Status.purple => theme.statusPurple,
      _Status.green => theme.statusGreen,
      _Status.blue => theme.statusBlue,
      _Status.gray => theme.statusGray,
    };
  }

  /// The outline color, or the fill color when there is no outline token.
  Color resolveOutline(CarbonThemeData theme) {
    final Color? outline = switch (this) {
      _Status.orange => theme.statusOrangeOutline,
      _Status.yellow => theme.statusYellowOutline,
      _ => null,
    };
    return outline ?? resolve(theme);
  }
}

/// A small notification badge: a dot, or a count (capped at `999+`).
class CarbonBadgeIndicator extends StatelessWidget {
  /// Creates a badge indicator. With no [count] it renders a dot.
  const CarbonBadgeIndicator({super.key, this.count});

  /// The number to show; when null, a dot is shown instead.
  final int? count;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    if (count == null) {
      // A bare dot (min-size $spacing-03).
      return Semantics(
        label: 'New',
        child: Container(
          width: CarbonSpacing.spacing03,
          height: CarbonSpacing.spacing03,
          decoration: BoxDecoration(
            color: theme.supportError,
            shape: BoxShape.circle,
          ),
        ),
      );
    }
    final String display = count! > 999 ? '999+' : '$count';
    return Semantics(
      label: display,
      child: Container(
        constraints: const BoxConstraints(
          minHeight: CarbonSpacing.spacing03,
          minWidth: CarbonSpacing.spacing05,
          maxHeight: CarbonSpacing.spacing05,
        ),
        padding: const EdgeInsets.fromLTRB(
          CarbonSpacing.spacing02,
          0,
          CarbonSpacing.spacing02,
          CarbonSpacing.spacing01,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.supportError,
          borderRadius: BorderRadius.circular(100),
        ),
        child: ExcludeSemantics(
          child: Text(
            display,
            style: CarbonTypeStyles.label01.copyWith(color: theme.textOnColor),
          ),
        ),
      ),
    );
  }
}

/// The exclamation mark of `warning--alt-inverted--filled` (32px artwork).
///
/// The generated icons leave out this `fill: none` path. Carbon v11.123.0
/// (`472442bb88ab`) `_icon-indicator.scss:45-59` fills it with `$black`.
const CarbonIconArtwork _cautionMajorMark = CarbonIconArtwork(
  size: 32,
  viewBoxWidth: 32,
  viewBoxHeight: 32,
  shapes: <CarbonIconShape>[
    CarbonIconShape(
      d:
          'M16,20a1.5,1.5,0,1,1,1.5-1.5A1.5,1.5,0,0,1,16,20Z'
          'm-1.125-5h2.25V6h-2.25Z',
    ),
  ],
);

/// The exclamation mark of `warning--alt--filled` (32px artwork).
///
/// Filled like [_cautionMajorMark].
const CarbonIconArtwork _cautionMinorMark = CarbonIconArtwork(
  size: 32,
  viewBoxWidth: 32,
  viewBoxHeight: 32,
  shapes: <CarbonIconShape>[
    CarbonIconShape(
      d:
          'M16,26a1.5,1.5,0,1,1,1.5-1.5A1.5,1.5,0,0,1,16,26Z'
          'm-1.125-5h2.25V12h-2.25Z',
    ),
  ],
);

/// The kind of a [CarbonIconIndicator]: an icon and a status colour.
enum CarbonIconIndicatorKind {
  /// A failure.
  failed(CarbonIcons.errorFilled, _Status.red),

  /// A major caution.
  cautionMajor(
    CarbonIcons.warningAltInvertedFilled,
    _Status.orange,
    mark: _cautionMajorMark,
  ),

  /// A minor caution.
  cautionMinor(
    CarbonIcons.warningAltFilled,
    _Status.yellow,
    mark: _cautionMinorMark,
  ),

  /// An undefined state.
  undefined(CarbonIcons.undefinedFilled, _Status.purple),

  /// Succeeded.
  succeeded(CarbonIcons.checkmarkFilled, _Status.green),

  /// Normal / acknowledged.
  normal(CarbonIcons.checkmarkOutline, _Status.blue),

  /// In progress.
  inProgress(CarbonIcons.inProgress, _Status.blue),

  /// Incomplete.
  incomplete(CarbonIcons.incomplete, _Status.blue),

  /// Not started.
  notStarted(CarbonIcons.circleDash, _Status.gray),

  /// Pending.
  pending(CarbonIcons.pendingFilled, _Status.gray),

  /// Unknown.
  unknown(CarbonIcons.unknownFilled, _Status.gray),

  /// Informative.
  informative(CarbonIcons.warningSquareFilled, _Status.blue);

  const CarbonIconIndicatorKind(this.icon, this._status, {this._mark});

  /// The icon shown for this kind.
  final CarbonIconData icon;

  /// The status colour group for this kind.
  final _Status _status;

  /// The part of the icon that stays black whatever the status color, if any.
  final CarbonIconArtwork? _mark;
}

/// A status indicator: a coloured status icon followed by a [label].
class CarbonIconIndicator extends StatelessWidget {
  /// Creates an icon indicator.
  const CarbonIconIndicator({
    required this.kind,
    required this.label,
    super.key,
    this.size = 16,
  }) : assert(size == 16 || size == 20, 'size must be 16 or 20');

  /// The status kind.
  final CarbonIconIndicatorKind kind;

  /// The status text (always present, so status does not rely on colour).
  final String label;

  /// The icon size: 16 (default) or 20.
  final double size;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _StatusIcon(kind, size: size),
        const SizedBox(width: CarbonSpacing.spacing03),
        Text(
          label,
          style:
              (size == 20
                      ? CarbonTypeStyles.bodyCompact02
                      : CarbonTypeStyles.bodyCompact01)
                  .copyWith(color: theme.textPrimary),
        ),
      ],
    );
  }
}

/// The icon of a [CarbonIconIndicator], with its black mark where it has one.
///
/// The mark goes on top, as in the notification icons. Under the icon, the
/// surface would show through its antialiased edges and wash out the 16px mark.
class _StatusIcon extends StatelessWidget {
  const _StatusIcon(this.kind, {required this.size});

  final CarbonIconIndicatorKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final Widget icon = CarbonIcon(
      kind.icon,
      size: size,
      color: kind._status.resolve(CarbonTheme.of(context)),
    );
    final CarbonIconArtwork? mark = kind._mark;
    if (mark == null) {
      return icon;
    }
    return CustomPaint(
      foregroundPainter: CarbonIconPainter(
        artwork: mark,
        color: CarbonColors.black,
      ),
      child: icon,
    );
  }
}

/// The kind of a [CarbonShapeIndicator]: a colour-blind-safe shape + status.
enum CarbonShapeIndicatorKind {
  /// Failed.
  failed(CarbonIcons.critical, _Status.red),

  /// Critical severity.
  critical(CarbonIcons.criticalSeverity, _Status.red),

  /// High severity.
  high(CarbonIcons.caution, _Status.red),

  /// Medium severity.
  medium(CarbonIcons.diamondFill, _Status.orange, outlineIndex: 0),

  /// Low severity.
  low(CarbonIcons.lowSeverity, _Status.yellow, outlineIndex: 1),

  /// Cautious.
  cautious(CarbonIcons.caution, _Status.yellow, outlineIndex: 0),

  /// Undefined.
  undefined(CarbonIcons.diamondFill, _Status.purple),

  /// Stable.
  stable(CarbonIcons.circleFill, _Status.green),

  /// Informative.
  informative(CarbonIcons.lowSeverity, _Status.blue),

  /// Incomplete.
  incomplete(CarbonIcons.incomplete, _Status.blue),

  /// Draft.
  draft(CarbonIcons.circleStroke, _Status.gray);

  const CarbonShapeIndicatorKind(
    this.shape,
    this._status, {
    this._outlineIndex,
  });

  /// The shape icon shown for this kind.
  final CarbonIconData shape;

  /// The status colour group for this kind.
  final _Status _status;

  /// The shape path that takes the status outline color, if any.
  ///
  /// Zero-based, from the `path:first-of-type` and `path:nth-of-type(2)` rules
  /// in Carbon v11.123.0 (`472442bb88ab`) `_shape-indicator.scss:53-75`.
  final int? _outlineIndex;
}

/// A colour-blind-safe status indicator: a distinct shape followed by [label].
class CarbonShapeIndicator extends StatelessWidget {
  /// Creates a shape indicator.
  const CarbonShapeIndicator({
    required this.kind,
    required this.label,
    super.key,
    this.textSize = 12,
  }) : assert(textSize == 12 || textSize == 14, 'textSize must be 12 or 14');

  /// The status kind.
  final CarbonShapeIndicatorKind kind;

  /// The status text (always present alongside the shape).
  final String label;

  /// The label text size: 12 (default) or 14.
  final double textSize;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        _StatusShape(kind),
        const SizedBox(width: CarbonSpacing.spacing03),
        Text(
          label,
          style:
              (textSize == 14
                      ? CarbonTypeStyles.bodyCompact01
                      : CarbonTypeStyles.helperText01)
                  .copyWith(color: theme.textPrimary),
        ),
      ],
    );
  }
}

/// The 16px shape of a [CarbonShapeIndicator], outlined where Carbon does so.
///
/// Decorative: the indicator's label carries the status.
class _StatusShape extends StatelessWidget {
  const _StatusShape(this.kind);

  static const double _size = 16;

  final CarbonShapeIndicatorKind kind;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final Color color = kind._status.resolve(theme);
    final int? outlineIndex = kind._outlineIndex;
    if (outlineIndex == null) {
      return CarbonIcon(kind.shape, size: _size, color: color);
    }
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: _size,
        child: CustomPaint(
          painter: OutlinedIconPainter(
            artwork: kind.shape.artworkFor(_size),
            color: color,
            outlineIndex: outlineIndex,
            outlineColor: kind._status.resolveOutline(theme),
          ),
        ),
      ),
    );
  }
}
