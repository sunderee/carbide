// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/popover/_popover.scss
//   react/src/components/Popover
//
// Carbon's Popover is a floating surface anchored to a trigger. With no
// Material we build it on OverlayPortal + CompositedTransformTarget/Follower,
// the same anchoring pattern proven in Select (#70).
//
// RTL policy (#221): the primary alignment words are PHYSICAL sides —
// `left*`/`right*` name the screen side the surface floats on in every
// direction, matching upstream's physical `align="left-end"` prop values.
// Only the `Start`/`End` cross-axis suffixes are LOGICAL: they resolve
// against the ambient Directionality (surface anchors and caret inset
// mirror together). Callers who want a direction-relative side pick
// left/right themselves from Directionality.of(context).

import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../theme/carbon_layer.dart';
import '../../utils/anchored_overlay.dart';
import '../../utils/native_control_focus.dart';
import '../../utils/overlay_focus_repair.dart';
import '../../theme/carbon_theme.dart';
import '../../theme/carbon_theme_data.dart';

/// Where a [CarbonPopover] sits relative to its trigger.
///
/// The primary word (top/bottom/left/right) is the side of the trigger the
/// surface floats on; the `Start`/`End` suffix shifts it along the cross axis
/// so its near edge lines up with the trigger's start or end edge. The plain
/// values centre the surface on the trigger.
enum CarbonPopoverAlignment {
  /// Above the trigger, centred.
  top,

  /// Above the trigger, left/start edges aligned.
  topStart,

  /// Above the trigger, right/end edges aligned.
  topEnd,

  /// Below the trigger, centred.
  bottom,

  /// Below the trigger, left/start edges aligned.
  bottomStart,

  /// Below the trigger, right/end edges aligned.
  bottomEnd,

  /// Left of the trigger, centred.
  left,

  /// Left of the trigger, top edges aligned.
  leftStart,

  /// Left of the trigger, bottom edges aligned.
  leftEnd,

  /// Right of the trigger, centred.
  right,

  /// Right of the trigger, top edges aligned.
  rightStart,

  /// Right of the trigger, bottom edges aligned.
  rightEnd,
}

extension on CarbonPopoverAlignment {
  /// Whether the surface floats above/below (vertical) or beside (horizontal).
  bool get isVertical =>
      this == CarbonPopoverAlignment.top ||
      this == CarbonPopoverAlignment.topStart ||
      this == CarbonPopoverAlignment.topEnd ||
      this == CarbonPopoverAlignment.bottom ||
      this == CarbonPopoverAlignment.bottomStart ||
      this == CarbonPopoverAlignment.bottomEnd;

  /// The opposite primary side, used by [CarbonPopover.autoAlign] when the
  /// preferred side would overflow the viewport.
  CarbonPopoverAlignment get flipped => switch (this) {
    CarbonPopoverAlignment.top => CarbonPopoverAlignment.bottom,
    CarbonPopoverAlignment.topStart => CarbonPopoverAlignment.bottomStart,
    CarbonPopoverAlignment.topEnd => CarbonPopoverAlignment.bottomEnd,
    CarbonPopoverAlignment.bottom => CarbonPopoverAlignment.top,
    CarbonPopoverAlignment.bottomStart => CarbonPopoverAlignment.topStart,
    CarbonPopoverAlignment.bottomEnd => CarbonPopoverAlignment.topEnd,
    CarbonPopoverAlignment.left => CarbonPopoverAlignment.right,
    CarbonPopoverAlignment.leftStart => CarbonPopoverAlignment.rightStart,
    CarbonPopoverAlignment.leftEnd => CarbonPopoverAlignment.rightEnd,
    CarbonPopoverAlignment.right => CarbonPopoverAlignment.left,
    CarbonPopoverAlignment.rightStart => CarbonPopoverAlignment.leftStart,
    CarbonPopoverAlignment.rightEnd => CarbonPopoverAlignment.leftEnd,
  };
}

/// A floating surface anchored to a trigger.
///
/// [CarbonPopover] is the shared positioning primitive several Tier C overlays
/// build on (for example Toggletip). It is fully controlled: pass [open] and
/// respond to [onRequestClose], which fires on an outside tap or the Escape
/// key.
///
/// The surface shows and hides instantly — Carbon defines no popover motion
/// (`_popover.scss` has no transition), so reduced motion needs no special
/// handling.
///
/// ```dart
/// CarbonPopover(
///   open: _open,
///   align: CarbonPopoverAlignment.bottom,
///   onRequestClose: () => setState(() => _open = false),
///   content: const Padding(
///     padding: EdgeInsets.all(16),
///     child: Text('Helpful detail'),
///   ),
///   child: CarbonButton(
///     label: 'Details',
///     onPressed: () => setState(() => _open = !_open),
///   ),
/// )
/// ```
class CarbonPopover extends StatefulWidget {
  /// Creates a popover anchored to [child].
  const CarbonPopover({
    required this.open,
    required this.content,
    required this.child,
    this.align = CarbonPopoverAlignment.bottom,
    this.caret = true,
    this.offset,
    this.caretSize = const Size(12, 6),
    this.dropShadow = true,
    this.border = false,
    this.highContrast = false,
    this.autoAlign = false,
    this.onRequestClose,
    this.tapRegionGroupId,
    this.surfaceColor,
    this.surfaceBorderColor,
    this.portalController,
    super.key,
  });

  /// Whether the floating [content] is shown.
  final bool open;

  /// The floating surface contents.
  final Widget content;

  /// The trigger the surface is anchored to.
  final Widget child;

  /// Which side of the trigger the surface floats on.
  final CarbonPopoverAlignment align;

  /// Whether to draw the caret (arrow) pointing at the trigger.
  ///
  /// A caret also introduces a gap between the trigger and the surface; see
  /// [offset].
  final bool caret;

  /// The gap between the trigger and the surface, in logical pixels.
  ///
  /// Carbon's `--cds-popover-offset`. Defaults to 10 with a [caret] and to 0
  /// without one.
  final double? offset;

  /// The caret's width along the surface edge, and its height towards the
  /// trigger.
  ///
  /// Carbon's `--cds-popover-caret-width` and `--cds-popover-caret-height`. The
  /// same values apply on every side.
  final Size caretSize;

  /// Whether to cast the drop shadow.
  final bool dropShadow;

  /// Whether to outline the surface (and caret) with a 1px subtle border.
  final bool border;

  /// Whether to use the inverse high-contrast palette.
  ///
  /// This Carbon surface variant is independent of the operating system's
  /// increased-contrast preference. [CarbonTheme] adapts its tokens separately.
  final bool highContrast;

  /// Whether to flip to the opposite side when the preferred side would
  /// overflow the viewport.
  final bool autoAlign;

  /// Called when the user requests dismissal (outside tap or Escape).
  final VoidCallback? onRequestClose;

  /// An optional `TapRegion` group the surface joins, so taps on a trigger in
  /// the same group are not treated as outside taps.
  final Object? tapRegionGroupId;

  /// Overrides the surface (and caret) fill. Defaults to the contextual `layer`
  /// token, or `backgroundInverse` when [highContrast]. Used for themed
  /// callouts such as the AI Label popover.
  final Color? surfaceColor;

  /// Overrides the surface (and caret) border, forcing the border on. Defaults
  /// to the contextual `borderSubtle` token when [border] is set.
  final Color? surfaceBorderColor;

  /// An optional caller-owned portal controller for coordinated transitions.
  ///
  /// Ordinary controlled use only needs [open]. Owners that move keyed content
  /// between inline and popup layouts can call `show` or `hide` outside build
  /// while updating [open], so reparenting occurs in the same frame. A
  /// controller must belong to only one mounted popover at a time.
  final OverlayPortalController? portalController;

  @override
  State<CarbonPopover> createState() => _CarbonPopoverState();
}

class _CarbonPopoverState extends State<CarbonPopover> {
  final OverlayPortalController _internalOverlay = OverlayPortalController();
  OverlayPortalController get _overlay =>
      widget.portalController ?? _internalOverlay;
  final LayerLink _link = LayerLink();
  final GlobalKey _triggerKey = GlobalKey();
  static int _nextIdentifier = 0;
  final String _triggerIdentifier =
      'carbide-popover-trigger-${_nextIdentifier++}';
  final OverlayFocusRepair _focusRepair = OverlayFocusRepair();

  // The resolved alignment after any autoAlign flip.
  late CarbonPopoverAlignment _resolved = widget.align;
  Offset? _caretTarget;

  @override
  void initState() {
    super.initState();
    // Safe in initState: the child OverlayPortal is not mounted yet, so the
    // controller only records the intent rather than mutating live state.
    if (widget.open && !_overlay.isShowing) _overlay.show();
  }

  @override
  void didUpdateWidget(CarbonPopover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.align != oldWidget.align) _resolved = widget.align;
    if (widget.open != oldWidget.open ||
        widget.portalController != oldWidget.portalController) {
      _focusRepair.cancel();
      final FocusNode? focused = FocusManager.instance.primaryFocus;
      if (kIsWeb && _insideTrigger(focused)) {
        final bool expectedOpen = widget.open;
        _focusRepair.schedule(
          focused,
          () => restoreNativeControlFocus(_triggerIdentifier),
          isCurrent: () => mounted && widget.open == expectedOpen,
        );
      }
      if (widget.open) _resolved = widget.align;
      _syncOverlay();
    }
  }

  bool _insideTrigger(FocusNode? node) {
    final BuildContext? target = node?.context;
    final BuildContext? trigger = _triggerKey.currentContext;
    if (target == null || trigger == null) return false;
    bool found = identical(target, trigger);
    target.visitAncestorElements((Element element) {
      if (identical(element, trigger)) found = true;
      return !found;
    });
    return found;
  }

  @override
  void dispose() {
    _focusRepair.dispose();
    super.dispose();
  }

  /// Brings the overlay in line with [CarbonPopover.open].
  ///
  /// `OverlayPortalController.show`/`hide` must not run during the build phase,
  /// so when called mid-build (from `didUpdateWidget`) the work is deferred to
  /// the next post-frame callback.
  void _syncOverlay() {
    void apply() {
      if (!mounted || widget.open == _overlay.isShowing) return;
      if (widget.open) {
        _overlay.show();
      } else {
        _overlay.hide();
      }
    }

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  // _popover.scss: a caret sets the offset to 10px.
  double get _gap => widget.offset ?? (widget.caret ? 10 : 0);

  static CarbonOverlaySide _sideFor(CarbonPopoverAlignment align) =>
      switch (align) {
        CarbonPopoverAlignment.top ||
        CarbonPopoverAlignment.topStart ||
        CarbonPopoverAlignment.topEnd => CarbonOverlaySide.top,
        CarbonPopoverAlignment.bottom ||
        CarbonPopoverAlignment.bottomStart ||
        CarbonPopoverAlignment.bottomEnd => CarbonOverlaySide.bottom,
        CarbonPopoverAlignment.left ||
        CarbonPopoverAlignment.leftStart ||
        CarbonPopoverAlignment.leftEnd => CarbonOverlaySide.left,
        _ => CarbonOverlaySide.right,
      };

  static CarbonOverlayAlignment _alignmentFor(CarbonPopoverAlignment align) =>
      switch (align) {
        CarbonPopoverAlignment.topStart ||
        CarbonPopoverAlignment.bottomStart ||
        CarbonPopoverAlignment.leftStart ||
        CarbonPopoverAlignment.rightStart => CarbonOverlayAlignment.start,
        CarbonPopoverAlignment.topEnd ||
        CarbonPopoverAlignment.bottomEnd ||
        CarbonPopoverAlignment.leftEnd ||
        CarbonPopoverAlignment.rightEnd => CarbonOverlayAlignment.end,
        _ => CarbonOverlayAlignment.center,
      };

  void _placed(CarbonOverlaySide side, Offset target) {
    final CarbonPopoverAlignment resolved = side == _sideFor(widget.align)
        ? widget.align
        : widget.align.flipped;
    if (_resolved == resolved && _caretTarget == target) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.open) return;
      if (_resolved == resolved && _caretTarget == target) return;
      setState(() {
        _resolved = resolved;
        _caretTarget = target;
      });
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        _overlay.isShowing) {
      widget.onRequestClose?.call();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onKeyEvent: _onKey,
      canRequestFocus: false,
      child: CompositedTransformTarget(
        link: _link,
        child: OverlayPortal(
          controller: _overlay,
          overlayChildBuilder: _buildSurface,
          child: Semantics(
            identifier: _triggerIdentifier,
            child: KeyedSubtree(key: _triggerKey, child: widget.child),
          ),
        ),
      ),
    );
  }

  Widget _buildSurface(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final CarbonLayerTokens layer = CarbonLayer.of(context);
    final TextDirection dir = Directionality.of(context);

    final Color background =
        widget.surfaceColor ??
        (widget.highContrast ? theme.backgroundInverse : layer.layer);
    final Color textColor = widget.highContrast
        ? theme.textInverse
        : theme.textPrimary;
    final bool hasBorder = widget.border || widget.surfaceBorderColor != null;

    Widget surface = DefaultTextStyle.merge(
      style: TextStyle(color: textColor),
      child: _Surface(
        align: _resolved,
        caretTarget: widget.autoAlign ? _caretTarget : null,
        caret: widget.caret,
        caretSize: widget.caretSize,
        border: hasBorder,
        dropShadow: widget.dropShadow,
        background: background,
        borderColor: widget.surfaceBorderColor ?? layer.borderSubtle,
        readTriggerSize: _readTriggerSize,
        textDirection: dir,
        child: widget.content,
      ),
    );

    surface = TapRegion(
      groupId: widget.tapRegionGroupId,
      onTapOutside: (_) {
        if (_overlay.isShowing) widget.onRequestClose?.call();
      },
      child: surface,
    );

    // A feedback-only surface can exclude every text descendant. Keep a
    // boundary at the painted surface so its empty native semantics region
    // cannot expand to the entire Overlay and intercept unrelated controls.
    surface = Semantics(
      container: true,
      explicitChildNodes: true,
      child: surface,
    );

    return CarbonAnchoredOverlay(
      link: _link,
      side: _sideFor(widget.align),
      alignment: _alignmentFor(widget.align),
      gap: _gap,
      automatic: widget.autoAlign,
      clamp: widget.autoAlign,
      onPlacement: widget.autoAlign ? _placed : null,
      child: surface,
    );
  }

  /// Measures the trigger, or returns null before its first layout.
  ///
  /// The overlay is built before the trigger is laid out but laid out after
  /// it, so only a layout callback reads the size of the current frame.
  Size? _readTriggerSize() {
    final RenderBox? box =
        _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    return box != null && box.hasSize ? box.size : null;
  }
}

/// The popover content box with its optional caret and chrome.
class _Surface extends StatelessWidget {
  const _Surface({
    required this.align,
    required this.caretTarget,
    required this.caret,
    required this.caretSize,
    required this.border,
    required this.dropShadow,
    required this.background,
    required this.borderColor,
    required this.readTriggerSize,
    required this.textDirection,
    required this.child,
  });

  final CarbonPopoverAlignment align;
  final Offset? caretTarget;
  final bool caret;
  final Size caretSize;
  final bool border;
  final bool dropShadow;
  final Color background;
  final Color borderColor;
  final ValueGetter<Size?> readTriggerSize;
  final TextDirection textDirection;
  final Widget child;

  double get _caretMain => caretSize.height;
  double get _caretCross => caretSize.width;

  @override
  Widget build(BuildContext context) {
    final Widget box = DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        // _popover.scss: $popover-border-radius 2px.
        borderRadius: BorderRadius.circular(2),
        border: border ? Border.all(color: borderColor) : null,
        boxShadow: dropShadow
            // _popover.scss: drop-shadow(0 $spacing-01 $spacing-01
            // rgba(0, 0, 0, 0.2)); spacing-01 = 2px.
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x33000000),
                  offset: Offset(0, 2),
                  blurRadius: 2,
                ),
              ]
            : null,
      ),
      // _popover.scss: max-inline-size 23rem (368px).
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 368),
        child: child,
      ),
    );

    if (!caret) return box;

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        box,
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                if (caretTarget case final Offset target)
                  _targetedCaret(target, constraints.biggest)
                else
                  _alignedCaret(
                    context,
                    readTriggerSize(),
                    constraints.biggest,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Places the caret at [target], the trigger centre reported by autoAlign.
  Widget _targetedCaret(Offset target, Size size) {
    final bool vertical = align.isVertical;
    final double extent = vertical ? size.width : size.height;
    final double center = (vertical ? target.dx : target.dy).clamp(
      _caretCross / 2,
      extent < _caretCross ? _caretCross / 2 : extent - _caretCross / 2,
    );
    final _CaretDirection direction = _caretDirection;
    return Positioned(
      left: vertical
          ? center - _caretCross / 2
          : direction == _CaretDirection.left
          ? -_caretMain
          : null,
      right: direction == _CaretDirection.right ? -_caretMain : null,
      top: !vertical
          ? center - _caretCross / 2
          : direction == _CaretDirection.up
          ? -_caretMain
          : null,
      bottom: direction == _CaretDirection.down ? -_caretMain : null,
      child: CustomPaint(
        size: vertical
            ? Size(_caretCross, _caretMain)
            : Size(_caretMain, _caretCross),
        painter: _CaretPainter(
          direction: direction,
          color: background,
          borderColor: border ? borderColor : null,
        ),
      ),
    );
  }

  /// Places the caret from the alignment and the sizes of trigger and surface.
  Widget _alignedCaret(
    BuildContext context,
    Size? triggerSize,
    Size surfaceSize,
  ) {
    final _CaretDirection direction = _caretDirection;
    final bool vertical = align.isVertical;
    final Widget paint = CustomPaint(
      size: vertical
          ? Size(_caretCross, _caretMain)
          : Size(_caretMain, _caretCross),
      painter: _CaretPainter(
        direction: direction,
        color: background,
        borderColor: border ? borderColor : null,
      ),
    );

    // The cross-axis inset that lines the caret up with the trigger centre on
    // the Start/End variants; null centres it.
    final double? inset = _edgeInset(triggerSize, surfaceSize);

    // Main-axis placement: pull the caret just outside the box on its side.
    final double? top = switch (direction) {
      _CaretDirection.up => -_caretMain,
      _CaretDirection.down => null,
      _ when _isStart => inset,
      _ => null,
    };
    final double? bottom = switch (direction) {
      _CaretDirection.down => -_caretMain,
      _CaretDirection.up => null,
      _ when _isEnd => inset,
      _ => null,
    };
    // The horizontal cross axis is logical: Start insets from the left in
    // LTR and from the right in RTL, mirroring the surface anchors.
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    final double? left = switch (direction) {
      _CaretDirection.left => -_caretMain,
      _CaretDirection.right => null,
      _ when (rtl ? _isEnd : _isStart) => inset,
      _ => null,
    };
    final double? right = switch (direction) {
      _CaretDirection.right => -_caretMain,
      _CaretDirection.left => null,
      _ when (rtl ? _isStart : _isEnd) => inset,
      _ => null,
    };

    // Centre across the cross axis when no inset applies by stretching the
    // Positioned along that axis and aligning the fixed-size caret.
    if (inset == null) {
      return vertical
          ? Positioned(
              top: top,
              bottom: bottom,
              left: 0,
              right: 0,
              child: Align(child: paint),
            )
          : Positioned(
              left: left,
              right: right,
              top: 0,
              bottom: 0,
              child: Align(child: paint),
            );
    }
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: paint,
    );
  }

  bool get _isStart =>
      align == CarbonPopoverAlignment.bottomStart ||
      align == CarbonPopoverAlignment.topStart ||
      align == CarbonPopoverAlignment.leftStart ||
      align == CarbonPopoverAlignment.rightStart;

  bool get _isEnd =>
      align == CarbonPopoverAlignment.bottomEnd ||
      align == CarbonPopoverAlignment.topEnd ||
      align == CarbonPopoverAlignment.leftEnd ||
      align == CarbonPopoverAlignment.rightEnd;

  /// The distance from the aligned edge to the caret so it points at the
  /// trigger centre, or null when centred / not measurable.
  ///
  /// A surface shorter than half the trigger cannot reach that centre, so the
  /// caret then stops at the end of the surface instead of floating beside it.
  double? _edgeInset(Size? triggerSize, Size surfaceSize) {
    if (triggerSize == null || (!_isStart && !_isEnd)) return null;
    final bool vertical = align.isVertical;
    final double extent = vertical ? triggerSize.width : triggerSize.height;
    final double room =
        (vertical ? surfaceSize.width : surfaceSize.height) - _caretCross;
    return math.min((extent - _caretCross) / 2, math.max(0, room));
  }

  _CaretDirection get _caretDirection => switch (align) {
    CarbonPopoverAlignment.bottom ||
    CarbonPopoverAlignment.bottomStart ||
    CarbonPopoverAlignment.bottomEnd => _CaretDirection.up,
    CarbonPopoverAlignment.top ||
    CarbonPopoverAlignment.topStart ||
    CarbonPopoverAlignment.topEnd => _CaretDirection.down,
    CarbonPopoverAlignment.right ||
    CarbonPopoverAlignment.rightStart ||
    CarbonPopoverAlignment.rightEnd => _CaretDirection.left,
    CarbonPopoverAlignment.left ||
    CarbonPopoverAlignment.leftStart ||
    CarbonPopoverAlignment.leftEnd => _CaretDirection.right,
  };
}

/// The direction a caret's apex points.
enum _CaretDirection { up, down, left, right }

/// Paints a filled triangle pointing in [direction], optionally backed by a
/// 1px border triangle.
class _CaretPainter extends CustomPainter {
  const _CaretPainter({
    required this.direction,
    required this.color,
    this.borderColor,
  });

  final _CaretDirection direction;
  final Color color;
  final Color? borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = _trianglePath(size);
    if (borderColor != null) {
      // Inflate the apex by 1px to read as a hairline border behind the fill.
      canvas.save();
      final Offset c = Offset(size.width / 2, size.height / 2);
      canvas.translate(c.dx, c.dy);
      canvas.scale(
        (size.width + 2) / size.width,
        (size.height + 2) / size.height,
      );
      canvas.translate(-c.dx, -c.dy);
      canvas.drawPath(path, Paint()..color = borderColor!);
      canvas.restore();
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  Path _trianglePath(Size size) {
    final double w = size.width;
    final double h = size.height;
    return switch (direction) {
      _CaretDirection.up =>
        Path()
          ..moveTo(0, h)
          ..lineTo(w, h)
          ..lineTo(w / 2, 0)
          ..close(),
      _CaretDirection.down =>
        Path()
          ..moveTo(0, 0)
          ..lineTo(w, 0)
          ..lineTo(w / 2, h)
          ..close(),
      _CaretDirection.left =>
        Path()
          ..moveTo(w, 0)
          ..lineTo(w, h)
          ..lineTo(0, h / 2)
          ..close(),
      _CaretDirection.right =>
        Path()
          ..moveTo(0, 0)
          ..lineTo(0, h)
          ..lineTo(w, h / 2)
          ..close(),
    };
  }

  @override
  bool shouldRepaint(_CaretPainter old) =>
      old.direction != direction ||
      old.color != color ||
      old.borderColor != borderColor;
}
