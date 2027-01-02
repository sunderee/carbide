// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/dialog/_dialog.scss
//   react/src/components/Dialog/Dialog.tsx (preview__Dialog)
//   react/src/components/ComposedModal/ComposedModal.tsx
// Name and description, at v11.123.0 (472442bb88ab): Dialog.tsx:235-288 takes
// aria-label, else its title, plus aria-describedby;
// ComposedModal.tsx:192,302,634,656 accepts aria-describedby.
// Close tooltip: Dialog.tsx DialogCloseButton is an IconButton with the label
// "Close" and align="left". Body: Dialog.tsx DialogBody renders a Layer, and
// `--dialog-scroll-content` masks its end.
//
// Carbon's composable Dialog (the designated successor to ComposedModal;
// still a preview upstream — Carbide ports it under stable names, the same
// posture as the Icon/Shape indicators). A centered 48rem surface on the
// layer with a 1px border-subtle-01 border, entering with the upstream
// opacity + translateY(-24px) transition (moderate-02 × entrance-expressive
// per the `[open]` / `presence-dialog__enter` rules, skipped under reduced
// motion). Modal dialogs add the overlay backdrop and
// a focus trap; non-modal dialogs float without blocking the page (the
// native <dialog> show()/showModal() split). Escape requests close; unlike
// CarbonModal there is no outside-tap dismissal — the native dialog element
// does not close on backdrop clicks.

import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../utils/modal_background_lock.dart';
import '../../utils/overlay_semantics_anchor.dart';
import '../../foundations/layout.dart';
import '../../foundations/motion.dart';
import '../../foundations/typography.dart';
import '../../icons/carbon_icon.dart';
import '../../icons/carbon_icons.dart';
import '../../theme/carbon_layer.dart';
import '../../theme/carbon_theme.dart';
import '../../theme/carbon_theme_data.dart';
import '../../utils/dialog_fade.dart';
import '../../utils/dialog_semantics.dart';
import '../../utils/equal_height_row.dart';
import '../../utils/interaction.dart';
import '../../utils/native_control_focus.dart';
import '../../utils/overlay_focus_repair.dart';
import '../../utils/tooltip_dismissal.dart';
import '../popover/carbon_popover.dart';
import '../tooltip/carbon_tooltip.dart';

/// A composable Carbon dialog.
///
/// Modal dialogs contain keyboard traversal and restore focus to the opener
/// on close if it is still attached and focusable. Initial focus follows a
/// descendant's `autofocus` request, otherwise the first available control
/// (normally Close). For a destructive dialog, set `autofocus: true` on the
/// non-destructive action, such as Cancel. Passive and confirmation dialogs
/// normally start at Close. A non-modal dialog leaves existing focus unchanged
/// on opening and closing, and permits traversal to the page behind it.
///
/// The modal backdrop is excluded from semantics and does not dismiss on tap.
/// The named close control and Escape provide keyboard-accessible dismissal;
/// Escape only requests close while focus is inside the dialog.
///
/// The dialog is named by [semanticLabel], or else by its first
/// [CarbonDialogTitle]. Give a dialog without a title a [semanticLabel]. Use
/// [semanticDescription] for the text a user needs to answer the dialog, such
/// as the consequence of a confirmation. A modal dialog is exposed as a named
/// route; a non-modal one as a named group that does not scope a route.
///
/// Opening plays the upstream entrance transition — opacity +
/// translateY(−24px) at `moderate-02` × `entrance, expressive`. Under
/// reduced motion (`MediaQueryData.disableAnimations`) the dialog and its
/// backdrop appear instantly.
///
/// Compose the slots inside [children]:
///
/// Closing uses the expressive exit curve for the same moderate-02 duration.
/// The surface remains mounted, with focus and semantics intact, until exit
/// completes. Tooltips, popovers, menus and nested dialogs or modals opened from
/// inside the dialog fade out with it. Modal focus restores only after removal;
/// reopening cancels exit.
/// Reduced motion removes the surface immediately. Modal mode also blocks page
/// wheel/touch gestures and pointer interaction while present.
///
/// ```dart
/// CarbonDialog(
///   open: _open,
///   onRequestClose: () => setState(() => _open = false),
///   children: <Widget>[
///     CarbonDialogHeader(
///       controls: CarbonDialogControls(
///         children: <Widget>[
///           CarbonDialogCloseButton(
///             onPressed: () => setState(() => _open = false),
///           ),
///         ],
///       ),
///       children: const <Widget>[
///         CarbonDialogSubtitle('Optional label'),
///         CarbonDialogTitle('Dialog title'),
///       ],
///     ),
///     const CarbonDialogBody(child: Text('Body content.')),
///     CarbonDialogFooter(children: <Widget>[...]),
///   ],
/// )
/// ```
class CarbonDialog extends StatefulWidget {
  /// Creates a dialog.
  const CarbonDialog({
    required this.open,
    required this.children,
    super.key,
    this.modal = true,
    this.onRequestClose,
    this.semanticLabel,
    this.semanticDescription,
  });

  /// Whether the dialog is shown.
  final bool open;

  /// The slot children (header, body, footer). A [CarbonDialogBody] child
  /// receives the flexible middle row so long content scrolls within the
  /// dialog's max height.
  final List<Widget> children;

  /// Whether the dialog blocks the page behind an overlay backdrop and
  /// traps focus (`showModal()`), or floats without blocking (`show()`).
  final bool modal;

  /// Called when dismissal is requested (Escape or the close button's
  /// default handler — the upstream `onRequestClose`).
  final VoidCallback? onRequestClose;

  /// The accessible name (upstream `aria-label`).
  ///
  /// When null or blank, the first [CarbonDialogTitle] names the dialog.
  final String? semanticLabel;

  /// The accessible description (upstream `aria-describedby`).
  ///
  /// Exposed as the semantics hint, and as `aria-description` on the web.
  final String? semanticDescription;

  @override
  State<CarbonDialog> createState() => _CarbonDialogState();
}

class _CarbonDialogState extends State<CarbonDialog> {
  final OverlayPortalController _overlay = OverlayPortalController();
  final FocusScopeNode _scope = FocusScopeNode(debugLabel: 'CarbonDialog');
  final FocusNode _region = FocusNode(debugLabel: 'CarbonDialog region');
  FocusNode? _restoreFocus;
  bool Function()? _restoreNativeFocus;
  final OverlayFocusRepair _focusRepair = OverlayFocusRepair();
  bool _entered = false;
  Timer? _exitTimer;

  @override
  void initState() {
    super.initState();
    if (widget.open) {
      _restoreFocus = FocusManager.instance.primaryFocus;
      _restoreNativeFocus = widget.modal ? null : captureNativeControlFocus();
      _overlay.show();
      _entered = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _focusOnOpen());
    }
  }

  @override
  void didUpdateWidget(CarbonDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open != oldWidget.open) {
      _sync();
    } else if (widget.open && widget.modal != oldWidget.modal) {
      _focusRepair.cancel();
      if (widget.modal) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.open && widget.modal) _focusOnOpen();
        });
      }
    }
  }

  @override
  void dispose() {
    _exitTimer?.cancel();
    _restoreNativeFocus = null;
    _focusRepair.dispose();
    _region.dispose();
    _scope.dispose();
    super.dispose();
  }

  void _sync() {
    void apply() {
      if (!mounted) return;
      if (widget.open) {
        _exitTimer?.cancel();
        _exitTimer = null;
        if (_overlay.isShowing) {
          setState(() => _entered = true);
          return;
        }
        _focusRepair.cancel();
        _restoreFocus = FocusManager.instance.primaryFocus;
        _restoreNativeFocus = widget.modal ? null : captureNativeControlFocus();
        _overlay.show();
        // Mount hidden first so the entrance transition plays.
        setState(() => _entered = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.open) {
            setState(() => _entered = true);
            _focusOnOpen();
          }
        });
      } else if (_overlay.isShowing) {
        setState(() => _entered = false);
        final Duration duration = carbonDuration(
          context,
          CarbonDuration.moderate02,
        );
        if (duration == Duration.zero) {
          _finishClose();
        } else {
          _exitTimer?.cancel();
          _exitTimer = Timer(duration, _finishClose);
        }
      }
    }

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  void _finishClose() {
    _exitTimer?.cancel();
    _exitTimer = null;
    if (!mounted || widget.open || !_overlay.isShowing) return;

    final FocusNode? pageFocus = FocusManager.instance.primaryFocus;
    final bool preservePage =
        !widget.modal &&
        pageFocus != null &&
        !pageFocus.ancestors.contains(_region);
    final bool Function()? pageNativeFocus = preservePage
        ? captureNativeControlFocus()
        : null;
    _overlay.hide();
    setState(() {});

    final FocusNode? launcher = _restoreFocus;
    _restoreFocus = null;
    _restoreNativeFocus = null;
    if (widget.modal &&
        launcher?.context != null &&
        launcher!.parent != null &&
        launcher.canRequestFocus) {
      launcher.requestFocus();
    } else if (preservePage) {
      _focusRepair.schedule(
        pageFocus,
        pageNativeFocus,
        isCurrent: () => mounted && !widget.open && !widget.modal,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.open &&
        _overlay.isShowing &&
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _finishClose());
    }
  }

  void _focusOnOpen() {
    if (!widget.modal) {
      _focusRepair.schedule(
        _restoreFocus,
        _restoreNativeFocus,
        isCurrent: () => mounted && widget.open && !widget.modal,
      );
      return;
    }
    // Honor a caller's autofocus choice before selecting the first control.
    scheduleMicrotask(() {
      if (!mounted ||
          !widget.open ||
          !widget.modal ||
          _scope.context == null ||
          (_scope.hasFocus && _scope.focusedChild != null)) {
        return;
      }
      if (_scope.focusedChild != null) {
        _scope.requestFocus();
      } else if (!_scope.nextFocus()) {
        _scope.requestFocus();
      }
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (widget.open &&
        widget.onRequestClose != null &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      widget.onRequestClose?.call();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// max-inline-size steps down as the viewport grows: 84% from md, 60%
  /// from lg, 48% from xlg (of the available width), capped at 48rem.
  static double _maxWidth(double available) {
    final double fraction = available >= CarbonBreakpoint.xlg.width
        ? 0.48
        : available >= CarbonBreakpoint.lg.width
        ? 0.60
        : available >= CarbonBreakpoint.md.width
        ? 0.84
        : 1.0;
    final double byViewport = available * fraction;
    return byViewport < 768 ? byViewport : 768;
  }

  Widget _buildOverlay(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final CarbonLayerTokens layer = CarbonLayer.of(context);
    final Duration duration = carbonDuration(
      context,
      CarbonDuration.moderate02,
    );

    final Widget surface = LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // max-block-size: 90vh from md, 84vh from lg.
        final double maxHeight =
            constraints.maxHeight *
            (constraints.maxWidth >= CarbonBreakpoint.lg.width ? 0.84 : 0.90);
        return Center(
          child: AnimatedSlide(
            duration: duration,
            // `_dialog.scss`: moderate-02, expressive entrance/exit.
            curve: _entered
                ? CarbonEasing.entranceExpressive
                : CarbonEasing.exitExpressive,
            // transform: translateY(-$spacing-06) while hidden.
            offset: _entered ? Offset.zero : const Offset(0, -0.05),
            child: CarbonDialogFade(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: _maxWidth(constraints.maxWidth),
                  maxHeight: maxHeight,
                ),
                child: CarbonDialogSemantics(
                  modal: widget.modal,
                  label: widget.semanticLabel,
                  description: widget.semanticDescription,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: layer.layer,
                      border: Border.all(color: theme.borderSubtle01),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (final Widget child in widget.children)
                          if (child is CarbonDialogBody)
                            Flexible(child: child)
                          else
                            child,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    if (!widget.modal) {
      return Positioned.fill(
        child: Focus(
          focusNode: _region,
          onKeyEvent: _onKey,
          canRequestFocus: false,
          includeSemantics: false,
          child: Stack(
            children: <Widget>[
              // Non-modal: the page stays interactive; only the dialog
              // surface hit-tests.
              const Positioned.fill(
                child: IgnorePointer(
                  child: ColoredBox(color: Color(0x00000000)),
                ),
              ),
              surface,
            ],
          ),
        ),
      );
    }

    return Positioned.fill(
      // Escape cancels a modal dialog (the native cancel event); the key
      // handler must sit ABOVE the focus scope to see bubbled keys.
      child: CarbonModalBackgroundLock(
        child: Focus(
          focusNode: _region,
          onKeyEvent: _onKey,
          canRequestFocus: false,
          child: FocusScope(
            node: _scope,
            autofocus: true,
            child: Stack(
              children: <Widget>[
                // ::backdrop — the overlay scrim; no outside-tap dismissal
                // (the native dialog element does not close on backdrop
                // clicks).
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: CarbonDialogFade(
                      child: ColoredBox(color: theme.overlay),
                    ),
                  ),
                ),
                surface,
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _overlay,
      overlayChildBuilder: (BuildContext context) => CarbonDialogFadeScope(
        entered: _entered,
        child: _buildOverlay(context),
      ),
      child: _overlay.isShowing
          ? CarbonOverlaySemanticsAnchor(modal: widget.modal)
          : const SizedBox.shrink(),
    );
  }
}

/// The dialog header band: `padding-block-start $spacing-05`,
/// `padding-inline $spacing-05 $spacing-09`, min height `$spacing-09`,
/// 8px bottom margin, with [controls] pinned to the top end.
class CarbonDialogHeader extends StatelessWidget {
  /// Creates a dialog header.
  const CarbonDialogHeader({required this.children, super.key, this.controls});

  /// The header content (typically [CarbonDialogSubtitle] then
  /// [CarbonDialogTitle]).
  final List<Widget> children;

  /// The action cluster pinned to the top end (a [CarbonDialogControls]).
  final Widget? controls;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.only(
            top: CarbonSpacing.spacing05,
            start: CarbonSpacing.spacing05,
            end: CarbonSpacing.spacing09,
            bottom: CarbonSpacing.spacing03,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: CarbonSpacing.spacing09 - CarbonSpacing.spacing05,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: children,
            ),
          ),
        ),
        if (controls != null)
          PositionedDirectional(top: 0, end: 0, child: controls!),
      ],
    );
  }
}

/// The header's top-end action cluster (`--dialog__header-controls`).
class CarbonDialogControls extends StatelessWidget {
  /// Creates the header controls.
  const CarbonDialogControls({required this.children, super.key});

  /// The control buttons (typically ending with [CarbonDialogCloseButton]).
  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: children);
}

/// The 48px dialog close button (`--dialog__close`): transparent at rest,
/// `layer-hover` on hover, a 2px `focus` border when focused.
///
/// Hovering or focusing it shows [label] in a tooltip on its left, or on its
/// right where the left has no room. A modal dialog normally focuses this
/// button when it opens, so the tooltip is then visible from the start. Escape
/// hides the tooltip and requests close in one press; activating the button
/// also hides the tooltip. Assistive technology reads the label once, from the button.
class CarbonDialogCloseButton extends StatefulWidget {
  /// Creates a dialog close button.
  const CarbonDialogCloseButton({
    super.key,
    this.onPressed,
    this.label = 'Close',
  });

  /// The close action.
  final VoidCallback? onPressed;

  /// The accessible label and the tooltip text.
  final String label;

  @override
  State<CarbonDialogCloseButton> createState() =>
      _CarbonDialogCloseButtonState();
}

class _CarbonDialogCloseButtonState extends State<CarbonDialogCloseButton> {
  final OverlayFocusRepair _focusRepair = OverlayFocusRepair();
  bool _tooltipOpen = false;

  @override
  void dispose() {
    _focusRepair.dispose();
    super.dispose();
  }

  /// Keeps native focus where it is while the tooltip enters or leaves.
  ///
  /// On the web, inserting or removing the overlay can move the native element
  /// of the focused control, which drops its focus. That control can be on the
  /// page behind a non-modal dialog. Capture it after this frame, when a focus
  /// change that toggled the tooltip has reached the browser.
  void _tooltipChanged(bool open) {
    _tooltipOpen = open;
    _focusRepair.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _tooltipOpen != open) return;
      _focusRepair.schedule(
        FocusManager.instance.primaryFocus,
        captureNativeControlFocus(),
        isCurrent: () => mounted && _tooltipOpen == open,
      );
    });
  }

  void _activate(BuildContext context) {
    const TooltipDismissNotification().dispatch(context);
    widget.onPressed?.call();
  }

  /// Forwards Escape to the dialog before the open tooltip consumes it.
  ///
  /// The browser cancels a native dialog on Escape whether or not a tooltip is
  /// open. Ignoring the event here lets the tooltip hide as well.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (_tooltipOpen) {
      context.findAncestorStateOfType<_CarbonDialogState>()?._onKey(
        node,
        event,
      );
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return CarbonTooltip.icon(
      label: widget.label,
      align: CarbonPopoverAlignment.left,
      leaveDelayMs: 100,
      autoAlign: true,
      excludeFromSemantics: true,
      onOpenChanged: _tooltipChanged,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _onKey,
        child: Semantics(
          button: true,
          label: widget.label,
          // The builder's context is below the tooltip, where its dismissal
          // starts.
          child: Builder(
            builder: (BuildContext context) => CarbonInteraction(
              enabled: widget.onPressed != null,
              onPressed: () => _activate(context),
              builder: (BuildContext context, Set<WidgetState> states) =>
                  _CloseButtonChrome(states: states),
            ),
          ),
        ),
      ),
    );
  }
}

/// The painted close button for the current interaction [states].
class _CloseButtonChrome extends StatelessWidget {
  const _CloseButtonChrome({required this.states});

  final Set<WidgetState> states;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final CarbonLayerTokens layer = CarbonLayer.of(context);
    // `_dialog.scss`: background-color $duration-fast-02
    // motion(standard, productive); instant under reduced motion.
    return AnimatedContainer(
      duration: carbonDuration(context, CarbonDuration.fast02),
      curve: CarbonEasing.standardProductive,
      width: 48,
      height: 48,
      color: states.contains(WidgetState.hovered)
          ? layer.layerHover
          : const Color(0x00000000),
      foregroundDecoration: states.contains(WidgetState.focused)
          ? BoxDecoration(border: Border.all(color: theme.focus, width: 2))
          : null,
      child: Center(
        child: ExcludeSemantics(
          child: CarbonIcon(
            CarbonIcons.close,
            size: 20,
            color: theme.iconPrimary,
          ),
        ),
      ),
    );
  }
}

/// The dialog title (`heading-03`), kept clear of the header controls.
///
/// Names the enclosing [CarbonDialog] unless it sets
/// [CarbonDialog.semanticLabel].
class CarbonDialogTitle extends StatelessWidget {
  /// Creates a dialog title.
  const CarbonDialogTitle(this.text, {super.key});

  /// The title text.
  final String text;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    return Padding(
      // padding-inline-end: calc(20% - $spacing-09), approximated with the
      // fixed spacing so the title never runs under the controls.
      padding: const EdgeInsetsDirectional.only(end: CarbonSpacing.spacing09),
      child: CarbonDialogNameSource(
        name: text,
        child: Text(
          text,
          style: CarbonTypeStyles.heading03.copyWith(color: theme.textPrimary),
        ),
      ),
    );
  }
}

/// The dialog's overline label (`--dialog-header__label`, `label-01`).
class CarbonDialogSubtitle extends StatelessWidget {
  /// Creates a dialog subtitle.
  const CarbonDialogSubtitle(this.text, {super.key});

  /// The subtitle text.
  final String text;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: CarbonSpacing.spacing02),
      child: Text(
        text,
        style: CarbonTypeStyles.label01.copyWith(color: theme.textSecondary),
      ),
    );
  }
}

/// The scrollable dialog content (`--dialog-content` +
/// `--dialog-scroll-content`): `padding-block $spacing-03 $spacing-09`,
/// `padding-inline $spacing-05`.
///
/// The [child] sits one [CarbonLayer] above the dialog surface, so fields in it
/// stay distinguishable from that surface.
///
/// Content that overflows a body taller than 356px fades out above the footer
/// and leaves its last 48px clear. Shorter bodies have no fade, as in Carbon.
/// Overflowing content also ends with 24px of extra space, which keeps its last
/// line readable when scrolled to the end.
class CarbonDialogBody extends StatelessWidget {
  /// Creates the dialog body.
  const CarbonDialogBody({required this.child, super.key});

  /// The body content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) =>
          _BodyScrollFade(
            color: CarbonLayer.of(context).layer,
            child: SingleChildScrollView(
              child: _BodyScrollExtent(
                viewportHeight: constraints.maxHeight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CarbonSpacing.spacing05,
                    CarbonSpacing.spacing03,
                    CarbonSpacing.spacing05,
                    CarbonSpacing.spacing09,
                  ),
                  child: CarbonLayer(
                    child: DefaultTextStyle.merge(
                      style: CarbonTypeStyles.body01.copyWith(
                        color: theme.textPrimary,
                      ),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ),
    );
  }
}

/// Paints the `--dialog-scroll-content` mask over a scrolling body.
///
/// The CSS mask reveals the surface behind the body, so painting the surface
/// [color] gives the same result without an offscreen layer.
class _BodyScrollFade extends SingleChildRenderObjectWidget {
  const _BodyScrollFade({required this.color, required Widget super.child});

  final Color color;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBodyScrollFade(color, Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderBodyScrollFade renderObject,
  ) => renderObject.update(color, Directionality.of(context));
}

class _RenderBodyScrollFade extends RenderProxyBox {
  _RenderBodyScrollFade(this._color, this._textDirection);

  /// `--dialog-scroll-content--no-fade` applies up to this content height.
  static const double _maxUnfadedHeight = 300;
  static const double _padding =
      CarbonSpacing.spacing03 + CarbonSpacing.spacing09;

  Color _color;
  TextDirection _textDirection;
  bool _overflows = false;

  void update(Color color, TextDirection textDirection) {
    if (color == _color && textDirection == _textDirection) return;
    _color = color;
    _textDirection = textDirection;
    markNeedsPaint();
  }

  /// Whether the content is taller than the body, set during layout.
  set overflows(bool value) {
    if (value == _overflows) return;
    _overflows = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_overflows || size.height - _padding <= _maxUnfadedHeight) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    // `border-block-end: $spacing-01 solid transparent`: nothing scrolls
    // through the last 2px, so the border of the surface stays visible.
    final double bottom = size.height - CarbonSpacing.spacing01;
    layer = context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTRB(0, 0, size.width, bottom),
      super.paint,
      oldLayer: layer as ClipRectLayer?,
    );
    // The mask reveals 2px at the start and the scrollbar gutter at the end.
    final bool rtl = _textDirection == TextDirection.rtl;
    final Rect band = Rect.fromLTRB(
      rtl ? CarbonSpacing.spacing05 : CarbonSpacing.spacing01,
      size.height - CarbonSpacing.spacing11,
      size.width - (rtl ? CarbonSpacing.spacing01 : CarbonSpacing.spacing05),
      bottom,
    ).shift(offset);
    context.canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[_color.withValues(alpha: 0), _color],
          stops: const <double>[
            0,
            (CarbonSpacing.spacing11 - CarbonSpacing.spacing09) /
                (CarbonSpacing.spacing11 - CarbonSpacing.spacing01),
          ],
        ).createShader(band),
    );
  }
}

/// Adds the `--dialog-scroll-content > *:last-child` margin to content taller
/// than [viewportHeight], and tells the enclosing [_BodyScrollFade] about it.
class _BodyScrollExtent extends SingleChildRenderObjectWidget {
  const _BodyScrollExtent({
    required this.viewportHeight,
    required Widget super.child,
  });

  final double viewportHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBodyScrollExtent(viewportHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderBodyScrollExtent renderObject,
  ) => renderObject.viewportHeight = viewportHeight;
}

class _RenderBodyScrollExtent extends RenderProxyBox {
  _RenderBodyScrollExtent(this._viewportHeight);

  double _viewportHeight;
  set viewportHeight(double value) {
    if (value == _viewportHeight) return;
    _viewportHeight = value;
    markNeedsLayout();
  }

  bool _overflows(Size content) => content.height > _viewportHeight;

  Size _extend(Size content) => _overflows(content)
      ? Size(content.width, content.height + CarbonSpacing.spacing06)
      : content;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_extend(child!.getDryLayout(constraints)));

  @override
  void performLayout() {
    child!.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(_extend(child!.size));
    RenderObject? ancestor = parent;
    while (ancestor != null && ancestor is! _RenderBodyScrollFade) {
      ancestor = ancestor.parent;
    }
    (ancestor as _RenderBodyScrollFade?)?.overflows = _overflows(child!.size);
  }
}

/// The dialog footer (`--dialog-footer`): an end-aligned button row at
/// least 64px tall, where each button takes up to half the width.
///
/// The row grows with the text scale, and every button fills its height.
class CarbonDialogFooter extends StatelessWidget {
  /// Creates the dialog footer.
  const CarbonDialogFooter({required this.children, super.key});

  /// The footer buttons, start to end.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CarbonSpacing.spacing10),
      child: EqualHeightRow(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          for (final Widget child in children)
            Flexible(
              child: SizedBox(width: double.infinity, child: child),
            ),
        ],
      ),
    );
  }
}
