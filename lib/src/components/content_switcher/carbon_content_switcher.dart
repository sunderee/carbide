// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/content-switcher/_content-switcher.scss
//   themes/tokens/themes/{white,g10,g90,g100}/content-switcher.tokens.json
//   react/src/components/{ContentSwitcher,Switch}
//
// ContentSwitcher: a horizontal segmented single-select. (Carbon's Switch here
// is the segment, not the M5 Toggle.)

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../foundations/layout.dart';
import '../../foundations/motion.dart';
import '../../foundations/typography.dart';
import '../../icons/carbon_icon.dart';
import '../../icons/carbon_icon_data.dart';
import '../../theme/carbon_layer.dart';
import '../../theme/carbon_theme.dart';
import '../../theme/carbon_theme_data.dart';
import '../../utils/focus_ring.dart';
import '../../utils/control_semantics.dart';
import '../../utils/control_state.dart';
import '../../utils/surface_outline.dart';
import '../form/carbon_form.dart' show CarbonFieldSize;

/// A single segment of a [CarbonContentSwitcher].
class CarbonSwitch {
  /// Creates a content-switcher segment.
  const CarbonSwitch({
    this.text,
    this.icon,
    this.semanticLabel,
    this.disabled = false,
  }) : assert(text != null || icon != null, 'a switch needs text or an icon'),
       assert(
         text != null || semanticLabel != null,
         'an icon-only switch needs a semanticLabel',
       );

  /// The segment label.
  final String? text;

  /// An optional icon (icon-only when [text] is null).
  final CarbonIconData? icon;

  /// The accessible name, overriding [text] when supplied.
  ///
  /// Required for icon-only segments. The icon remains decorative inside the
  /// named segment, so assistive technology announces the name once.
  final String? semanticLabel;

  /// Whether the segment is disabled.
  final bool disabled;
}

/// A horizontal segmented control that selects one of several [switches].
///
/// When the platform requests reduced motion, the selection transition
/// completes instantly.
///
/// Bounded text segments share the available width equally. When that would
/// leave less than one glyph plus an ellipsis, the group scrolls horizontally
/// with equal minimum widths, retaining scaled labels and complete names.
/// Keyboard and accessibility focus reveal the selected segment. Icon-only
/// and unbounded compositions retain their intrinsic sizing.
///
/// ```dart
/// CarbonContentSwitcher(
///   switches: const <CarbonSwitch>[
///     CarbonSwitch(text: 'All'),
///     CarbonSwitch(text: 'Archived'),
///   ],
///   selectedIndex: _index,
///   onChanged: (int i) => setState(() => _index = i),
/// )
/// ```
///
/// Set [lowContrast] for Carbon's quieter treatment, which marks the selection
/// with an outline and semibold text instead of an inverse fill.
class CarbonContentSwitcher extends StatefulWidget {
  /// Creates a content switcher.
  const CarbonContentSwitcher({
    required this.switches,
    super.key,
    this.selectedIndex,
    this.onChanged,
    this.size = CarbonFieldSize.md,
    this.lowContrast = false,
  }) : assert(
         size != CarbonFieldSize.xs,
         'Carbon defines no xs content switcher; use sm, md or lg',
       );

  /// The segments.
  final List<CarbonSwitch> switches;

  /// The selected index (controlled); null lets the widget manage it.
  final int? selectedIndex;

  /// Called when the selection changes.
  final ValueChanged<int>? onChanged;

  /// The minimum control height at the default text scale.
  ///
  /// Text-bearing groups grow by the extra scaled line height, preserving
  /// their density padding. Icon-only groups keep this height.
  final CarbonFieldSize size;

  /// Whether to use Carbon's low-contrast treatment.
  ///
  /// Place it on the theme's `background` or on the surface of the enclosing
  /// [CarbonLayer], which picks the matching `borderStrong` step. The dark
  /// themes' container, hover and selected fills are translucent (0, 12% and
  /// 24% alpha), so they take their contrast from whatever is behind them. Do
  /// not place it on an inverse, brand-colored or image surface, or on the
  /// Gray 90 theme's third layer, where its labels fall below 4.5:1.
  ///
  /// ```dart
  /// CarbonContentSwitcher(
  ///   lowContrast: true,
  ///   switches: const <CarbonSwitch>[
  ///     CarbonSwitch(text: 'Day'),
  ///     CarbonSwitch(text: 'Week'),
  ///   ],
  /// )
  /// ```
  final bool lowContrast;

  @override
  State<CarbonContentSwitcher> createState() => _CarbonContentSwitcherState();
}

class _CarbonContentSwitcherState extends State<CarbonContentSwitcher> {
  late int _selected = widget.selectedIndex ?? 0;
  late List<FocusNode> _nodes = _makeNodes();

  // Low-contrast segments restyle their neighbors, so the hovered index is
  // shared. A notifier repaints them without rebuilding the segments, which
  // would scroll the focused one back into view.
  final ValueNotifier<int?> _hovered = ValueNotifier<int?>(null);

  List<FocusNode> _makeNodes() =>
      List<FocusNode>.generate(widget.switches.length, (_) => FocusNode());

  int get _current => widget.selectedIndex ?? _selected;

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
  }

  void _fontsChanged() {
    if (mounted) setState(() {});
  }

  double _textWidth(String text, TextScaler scaler) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: widget.lowContrast
            ? CarbonTypeStyles.headingCompact01
            : CarbonTypeStyles.bodyCompact01,
      ),
      textScaler: scaler,
      textDirection: Directionality.of(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    )..layout();
    final double width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  void didUpdateWidget(CarbonContentSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.switches.length != oldWidget.switches.length) {
      for (final FocusNode node in _nodes) {
        node.dispose();
      }
      _nodes = _makeNodes();
      if ((_hovered.value ?? 0) >= widget.switches.length) {
        _hovered.value = null;
      }
      if (_selected >= widget.switches.length) _selected = 0;
    }
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    for (final FocusNode node in _nodes) {
      node.dispose();
    }
    _hovered.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (index < 0 ||
        index >= widget.switches.length ||
        widget.switches[index].disabled) {
      return;
    }
    widget.onChanged?.call(index);
    if (widget.selectedIndex == null) setState(() => _selected = index);
    _nodes[index].requestFocus();
  }

  void _move(int delta) {
    final int n = widget.switches.length;
    int next = _current;
    for (int i = 0; i < n; i++) {
      next = (next + delta + n) % n;
      if (!widget.switches[next].disabled) {
        _select(next);
        return;
      }
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    // Horizontal arrows follow the visual direction (mirrored under RTL,
    // like slider and menu); vertical arrows stay logical.
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    final LogicalKeyboardKey nextKey = rtl
        ? LogicalKeyboardKey.arrowLeft
        : LogicalKeyboardKey.arrowRight;
    final LogicalKeyboardKey previousKey = rtl
        ? LogicalKeyboardKey.arrowRight
        : LogicalKeyboardKey.arrowLeft;
    if (event.logicalKey == nextKey ||
        event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _move(1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == previousKey ||
        event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _move(-1);
      return KeyEventResult.handled;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.home:
        _select(widget.switches.indexWhere((CarbonSwitch s) => !s.disabled));
        return KeyEventResult.handled;
      case LogicalKeyboardKey.end:
        _select(
          widget.switches.lastIndexWhere((CarbonSwitch s) => !s.disabled),
        );
        return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// The group outline and, for the low-contrast variant, its track.
  BoxDecoration _groupDecoration(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final bool anyDisabled = widget.switches.any((segment) => segment.disabled);
    return BoxDecoration(
      borderRadius: BorderRadius.circular(4),
      color: widget.lowContrast ? theme.contentSwitcherBackground : null,
      border: Border.all(
        color: !widget.lowContrast
            ? surfaceOutlineColor(theme)
            : anyDisabled
            ? theme.borderDisabled
            : CarbonLayer.of(context).borderStrong,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool hasText = widget.switches.any((segment) => segment.text != null);
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double glyphSpace = math.max(
      scaler.scale(32),
      _textWidth('M…', scaler),
    );
    final bool textWithIcon = widget.switches.any(
      (segment) => segment.text != null && segment.icon != null,
    );
    final double minimumWidth = 32 + glyphSpace + (textWithIcon ? 24 : 0) + 1;
    final double height =
        widget.size.height +
        (hasText
            ? math.max(0, scaler.scale(14) - 14) *
                  CarbonTypeStyles.bodyCompact01.height!
            : 0);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: SizedBox(
        height: height,
        child: DecoratedBox(
          // The group outline (_content-switcher.scss: 1px border-inverse,
          // or border-strong for low contrast; 4px radius).
          decoration: _groupDecoration(context),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final bool expand = constraints.hasBoundedWidth && hasText;
                final List<Widget> segments = <Widget>[
                  for (int i = 0; i < widget.switches.length; i++)
                    _SwitchSegment(
                      data: widget.switches[i],
                      size: widget.size,
                      selected: i == _current,
                      isFirst: i == 0,
                      focusNode: _nodes[i],
                      lowContrast: !widget.lowContrast
                          ? null
                          : _LowContrastGroup(
                              switches: widget.switches,
                              index: i,
                              selectedIndex: _current,
                              iconOnly: !hasText,
                              hovered: _hovered,
                              nodes: _nodes,
                            ),
                      revealSelected:
                          expand &&
                          minimumWidth * widget.switches.length >
                              constraints.maxWidth,
                      hasFocusedSegment: () =>
                          _nodes.any((node) => node.hasPrimaryFocus),
                      onKey: _onKey,
                      onTap: () => _select(i),
                    ),
                ];
                if (expand) {
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: math.max(
                        constraints.maxWidth,
                        minimumWidth * segments.length,
                      ),
                      child: Row(
                        children: <Widget>[
                          for (final Widget segment in segments)
                            Expanded(child: segment),
                        ],
                      ),
                    ),
                  );
                }
                return Row(mainAxisSize: MainAxisSize.min, children: segments);
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _SwitchSegment extends StatefulWidget {
  const _SwitchSegment({
    required this.data,
    required this.size,
    required this.selected,
    required this.isFirst,
    required this.focusNode,
    required this.lowContrast,
    required this.revealSelected,
    required this.hasFocusedSegment,
    required this.onKey,
    required this.onTap,
  });

  final CarbonSwitch data;
  final CarbonFieldSize size;
  final bool selected;
  final bool isFirst;
  final FocusNode focusNode;

  /// The surrounding group when it uses the low-contrast treatment.
  final _LowContrastGroup? lowContrast;
  final bool revealSelected;
  final bool Function() hasFocusedSegment;
  final KeyEventResult Function(FocusNode, KeyEvent) onKey;
  final VoidCallback onTap;

  @override
  State<_SwitchSegment> createState() => _SwitchSegmentState();
}

class _SwitchSegmentState extends State<_SwitchSegment> {
  bool _hovered = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _revealSelection();
  }

  void _revealSelection() {
    if (!widget.revealSelected || !widget.selected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !widget.revealSelected ||
          !widget.selected ||
          widget.hasFocusedSegment()) {
        return;
      }
      // Selection changes scroll this group only; an editor or another
      // component keeps its focus and the containing page keeps its position.
      final ScrollableState? scroll = Scrollable.maybeOf(
        context,
        axis: Axis.horizontal,
      );
      final RenderObject? target = context.findRenderObject();
      if (scroll != null && target != null) {
        scroll.position.ensureVisible(target);
      }
    });
  }

  @override
  void didUpdateWidget(_SwitchSegment oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode.hasPrimaryFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.focusNode.hasPrimaryFocus) {
          Scrollable.ensureVisible(context);
        }
      });
    } else {
      _revealSelection();
    }
  }

  void _setHovered(bool hovered) {
    setState(() => _hovered = hovered);
    widget.lowContrast?.setHovered(hovered);
  }

  ({Color text, Color icon}) _foreground(CarbonThemeData theme) {
    final bool hover = _hovered && !widget.selected;
    final Color text = widget.data.disabled
        ? theme.textDisabled
        : widget.selected
        ? theme.textInverse
        : hover
        ? theme.textPrimary
        : theme.textSecondary;
    return (text: text, icon: text);
  }

  ({Color text, Color icon}) _lowContrastForeground(CarbonThemeData theme) {
    if (widget.data.disabled) {
      return (text: theme.textDisabled, icon: theme.iconDisabled);
    }
    final bool emphasized = widget.selected || _hovered;
    // Focus emphasizes the icon beside a label, but not an icon-only segment.
    final bool emphasizedIcon =
        emphasized || (_focused && widget.data.text != null);
    return (
      text: emphasized ? theme.textPrimary : theme.textSecondary,
      icon: emphasizedIcon ? theme.iconPrimary : theme.iconSecondary,
    );
  }

  Widget _surface(BuildContext context, Widget content) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final _LowContrastGroup? group = widget.lowContrast;
    if (group != null) {
      return _LowContrastSurface(group: group, child: content);
    }
    final bool hover = !widget.data.disabled && _hovered && !widget.selected;
    return CarbonFocusRing(
      visible: _focused,
      inset: true,
      child: Container(
        // A 1px border-inverse divider between segments.
        decoration: BoxDecoration(
          color: widget.selected
              ? theme.layerSelectedInverse
              : hover
              ? CarbonLayer.of(context).layerHover
              : const Color(0x00000000),
          border: widget.isFirst
              ? null
              : BorderDirectional(
                  start: BorderSide(color: surfaceOutlineColor(theme)),
                ),
        ),
        child: content,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final bool lowContrast = widget.lowContrast != null;
    final bool enabled = !widget.data.disabled;
    final (:Color text, :Color icon) = lowContrast
        ? _lowContrastForeground(theme)
        : _foreground(theme);
    final TextStyle textStyle =
        (lowContrast && widget.selected
                ? CarbonTypeStyles.headingCompact01
                : CarbonTypeStyles.bodyCompact01)
            .copyWith(color: text);

    final Widget label = widget.data.icon != null && widget.data.text == null
        ? CarbonIcon(widget.data.icon!, color: icon)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (widget.data.icon != null) ...<Widget>[
                CarbonIcon(widget.data.icon!, color: icon),
                const SizedBox(width: CarbonSpacing.spacing03),
              ],
              Flexible(
                child: Text(
                  widget.data.text!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textStyle,
                ),
              ),
            ],
          );

    return CarbonControlSemantics(
      state: enabled
          ? CarbonControlState.interactive
          : CarbonControlState.disabled,
      readOnlyHint: CarbonControlState.defaultReadOnlyHint,
      focusNode: widget.focusNode,
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: widget.selected,
      label: (widget.data.semanticLabel ?? widget.data.text)!,
      onActivate: enabled ? widget.onTap : null,
      builder: (FocusNode node) => ExcludeSemantics(
        child: MouseRegion(
          cursor: enabled
              ? SystemMouseCursors.click
              : SystemMouseCursors.forbidden,
          onEnter: (_) => _setHovered(true),
          onExit: (_) => _setHovered(false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? widget.onTap : null,
            child: Focus(
              focusNode: node,
              includeSemantics: false,
              canRequestFocus: enabled,
              onKeyEvent: widget.onKey,
              onFocusChange: (bool f) {
                setState(() => _focused = f);
                if (f) Scrollable.ensureVisible(context);
              },
              child: _surface(
                context,
                // `_content-switcher.scss` cites no transition tokens;
                // fast-01 × standard-productive is Carbide's choice for
                // this micro-interaction.
                AnimatedDefaultTextStyle(
                  duration: carbonDuration(context, CarbonDuration.fast01),
                  curve: CarbonEasing.standardProductive,
                  style: textStyle,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CarbonSpacing.spacing05,
                    ),
                    child: Center(child: label),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One segment's view of its low-contrast group.
///
/// Carbon's `--low-contrast` rules style a segment from its own state and the
/// state of the segments beside it.
@immutable
class _LowContrastGroup {
  const _LowContrastGroup({
    required this.switches,
    required this.index,
    required this.selectedIndex,
    required this.iconOnly,
    required this.hovered,
    required this.nodes,
  });

  final List<CarbonSwitch> switches;
  final int index;
  final int selectedIndex;
  final bool iconOnly;
  final ValueNotifier<int?> hovered;
  final List<FocusNode> nodes;

  /// Notifies when a hover or focus change can restyle this segment.
  Listenable get changes => Listenable.merge(<Listenable>[hovered, ...nodes]);

  bool get isFirst => index == 0;
  bool get isLast => index == switches.length - 1;
  bool get isSelected => index == selectedIndex;
  bool get isDisabled => switches[index].disabled;
  bool get isFocused => nodes[index].hasFocus;
  bool get showsHover => _showsHover(index);

  /// Whether a segment beside this one shows the hover fill.
  bool get besideHover => _showsHover(index - 1) || _showsHover(index + 1);

  bool _showsHover(int i) =>
      i >= 0 &&
      i < switches.length &&
      hovered.value == i &&
      i != selectedIndex &&
      !switches[i].disabled;

  /// Whether the 16px divider at this segment's start edge is visible.
  bool get showsDivider {
    if (isFirst || isSelected || isFocused || showsHover) return false;
    final int previous = index - 1;
    final bool previousDisabled = switches[previous].disabled;
    if (nodes[previous].hasFocus) return false;
    if (hovered.value == previous && !previousDisabled) return false;
    if (previous != selectedIndex) return true;
    // In a text group Carbon's disabled divider outranks the rule that hides
    // the one after an enabled selection. Icon-only groups hide both.
    return !iconOnly && isDisabled && !previousDisabled;
  }

  void setHovered(bool value) {
    if (value) {
      hovered.value = index;
    } else if (hovered.value == index) {
      hovered.value = null;
    }
  }
}

class _LowContrastSurface extends StatelessWidget {
  const _LowContrastSurface({required this.group, required this.child});

  final _LowContrastGroup group;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final Color borderStrong = CarbonLayer.of(context).borderStrong;
    return ListenableBuilder(
      listenable: group.changes,
      builder: (BuildContext context, Widget? child) {
        final bool selected = group.isSelected;
        final bool focused = group.isFocused;
        final bool hover = group.showsHover;
        final Color edge = group.isDisabled
            ? theme.borderDisabled
            : borderStrong;
        return CustomPaint(
          painter: _LowContrastSegmentPainter(
            textDirection: Directionality.of(context),
            // The group outline alone closes a disabled end; its translucent
            // border must not be drawn twice.
            isFirst: group.isFirst,
            isLast: group.isLast,
            closesEnds: !group.isDisabled,
            fill: selected
                ? theme.contentSwitcherSelected
                : hover
                ? theme.contentSwitcherBackgroundHover
                : null,
            edge: !selected && (!focused || hover) ? edge : null,
            outline: !selected
                ? null
                : group.isDisabled
                ? theme.borderDisabled
                : surfaceOutlineColor(theme),
            focus: focused ? theme.focus : null,
            divider: group.showsDivider ? edge : null,
            cornerFill:
                group.besideHover && (focused || selected && !group.isDisabled)
                ? theme.contentSwitcherBackgroundHover
                : null,
            cornerEdge: borderStrong,
          ),
          child: child,
        );
      },
      child: child,
    );
  }
}

/// Paints one low-contrast segment behind its label; null colors are skipped.
///
/// This follows Carbon's CSS except where that CSS misdraws. The group ends
/// mirror in RTL (upstream's `inset 1px` shadows are physical), and an adjacent
/// or focused hover fill is composited once, so translucent tokens keep their
/// specified alpha.
class _LowContrastSegmentPainter extends CustomPainter {
  const _LowContrastSegmentPainter({
    required this.textDirection,
    required this.isFirst,
    required this.isLast,
    required this.closesEnds,
    required this.fill,
    required this.edge,
    required this.outline,
    required this.focus,
    required this.divider,
    required this.cornerFill,
    required this.cornerEdge,
  });

  final TextDirection textDirection;
  final bool isFirst;
  final bool isLast;

  /// Whether [edge] continues down the rounded ends of the group.
  final bool closesEnds;

  /// The hover fill, or the selected fill when [outline] is set.
  final Color? fill;

  /// The 1px group edge along an unselected segment.
  final Color? edge;

  /// The 1px outline of the selected segment.
  final Color? outline;

  /// The 2px focus ring, which replaces [outline].
  final Color? focus;

  /// The 1×16px rule at the start edge.
  final Color? divider;

  /// Extends an adjacent hover fill, and its [cornerEdge], behind the rounded
  /// corners of a selected or focused segment.
  final Color? cornerFill;
  final Color cornerEdge;

  static const Radius _radius = Radius.circular(4);
  static const double _dividerHeight = 16;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    final RRect rounded = RRect.fromRectAndRadius(bounds, _radius);
    if (cornerFill case final Color color) {
      _paintCorners(canvas, bounds, rounded, color);
    }
    if (fill case final Color color) {
      final Paint paint = Paint()..color = color;
      outline == null
          ? canvas.drawRect(bounds, paint)
          : canvas.drawRRect(rounded, paint);
    }
    if (edge case final Color color) _paintEdge(canvas, bounds, color);
    if (focus ?? outline case final Color color) {
      final double width = focus == null ? 1 : 2;
      canvas.drawDRRect(
        rounded,
        rounded.deflate(width),
        Paint()..color = color,
      );
    }
    if (divider case final Color color) {
      final double left = textDirection == TextDirection.ltr
          ? 0
          : size.width - 1;
      canvas.drawRect(
        Rect.fromLTWH(
          left,
          (size.height - _dividerHeight) / 2,
          1,
          _dividerHeight,
        ),
        Paint()..color = color,
      );
    }
  }

  void _paintCorners(Canvas canvas, Rect bounds, RRect rounded, Color color) {
    canvas
      ..save()
      ..clipPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect(bounds),
          Path()..addRRect(rounded),
        ),
      )
      ..drawRect(bounds, Paint()..color = color)
      ..drawRect(
        bounds.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = cornerEdge
          ..strokeWidth = 1,
      )
      ..restore();
  }

  /// Draws the top and bottom edges, plus the rounded ends of the group.
  void _paintEdge(Canvas canvas, Rect bounds, Color color) {
    final bool ltr = textDirection == TextDirection.ltr;
    final bool endsLeft = ltr ? isFirst : isLast;
    final bool endsRight = ltr ? isLast : isFirst;
    RRect rounded(Rect rect, Radius radius) => RRect.fromRectAndCorners(
      rect,
      topLeft: endsLeft ? radius : Radius.zero,
      bottomLeft: endsLeft ? radius : Radius.zero,
      topRight: endsRight ? radius : Radius.zero,
      bottomRight: endsRight ? radius : Radius.zero,
    );
    final RRect outer = rounded(bounds, _radius);
    final RRect inner = rounded(
      Rect.fromLTRB(
        bounds.left + (endsLeft && closesEnds ? 1 : 0),
        bounds.top + 1,
        bounds.right - (endsRight && closesEnds ? 1 : 0),
        bounds.bottom - 1,
      ),
      const Radius.circular(3),
    );
    canvas.drawDRRect(outer, inner, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LowContrastSegmentPainter oldDelegate) =>
      textDirection != oldDelegate.textDirection ||
      isFirst != oldDelegate.isFirst ||
      isLast != oldDelegate.isLast ||
      closesEnds != oldDelegate.closesEnds ||
      fill != oldDelegate.fill ||
      edge != oldDelegate.edge ||
      outline != oldDelegate.outline ||
      focus != oldDelegate.focus ||
      divider != oldDelegate.divider ||
      cornerFill != oldDelegate.cornerFill ||
      cornerEdge != oldDelegate.cornerEdge;
}
