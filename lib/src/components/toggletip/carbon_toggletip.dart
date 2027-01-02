// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/toggletip/_toggletip.scss
//   react/src/components/Toggletip/index.tsx
//
// The trigger is a disclosure button: it reports aria-expanded and is not
// described by the content (react/src/components/Toggletip/index.tsx:127-133
// and docs/migration/v12.md:221-229 @ v11.123.0, 472442bb88ab).
//
// Toggletip is a click-triggered popover (vs Tooltip's hover) holding
// interactive content, built on the Popover primitive (#90).

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../foundations/layout.dart';
import '../../foundations/typography.dart';
import '../../icons/carbon_icon.dart';
import '../../icons/carbon_icons.dart';
import '../../theme/carbon_theme.dart';
import '../../theme/carbon_theme_data.dart';
import '../../utils/control_semantics.dart';
import '../../utils/control_state.dart';
import '../../utils/focus_ring.dart';
import '../button/carbon_button.dart';
import '../popover/carbon_popover.dart';

/// A click-triggered popover holding interactive content.
///
/// Clicking (or Enter/Space on) the trigger toggles a [CarbonPopover] with the
/// [content] and an optional [actions] row. Escape closes it and returns focus
/// to the trigger. Assistive technology hears whether the trigger is expanded;
/// the [content] is not repeated as the trigger's description.
///
/// The surface is inverse: dark on light themes and light on dark themes. Text
/// without a color of its own uses `text-inverse`, and links and focus rings use
/// their inverse tokens. Give other colored content an inverse color, such as
/// [CarbonThemeData.textInverse].
///
/// The popover shows and hides instantly — Carbon defines no toggletip
/// motion, so reduced motion needs no special handling.
///
/// ```dart
/// CarbonToggletip(
///   content: const Text('Additional context about this field.'),
///   actions: <Widget>[
///     CarbonLink(label: 'Learn more', onPressed: _open),
///     CarbonButton(
///       label: 'Apply',
///       size: CarbonButtonSize.sm,
///       onPressed: _apply,
///     ),
///   ],
/// )
/// ```
class CarbonToggletip extends StatefulWidget {
  /// Creates a toggletip.
  const CarbonToggletip({
    required this.content,
    super.key,
    this.actions,
    this.button,
    this.align = CarbonPopoverAlignment.bottom,
    this.autoAlign = false,
    this.defaultOpen = false,
    this.buttonLabel = 'Show information',
  });

  /// The popover body.
  final Widget content;

  /// An optional row of action widgets, shown beneath [content].
  ///
  /// Each action takes its intrinsic width, so a [CarbonButton] of any kind
  /// hugs its label. Actions that do not fit side by side continue on the next
  /// line. To divide the row yourself, pass [Flexible], [Expanded] or [Spacer]
  /// actions; the row then stays on one line.
  final List<Widget>? actions;

  /// The trigger; defaults to an information icon button.
  final Widget? button;

  /// Where the popover opens relative to the trigger.
  final CarbonPopoverAlignment align;

  /// Whether the popover flips to stay in view.
  final bool autoAlign;

  /// Whether the popover starts open.
  final bool defaultOpen;

  /// The accessible label for the trigger, default or custom.
  final String buttonLabel;

  @override
  State<CarbonToggletip> createState() => _CarbonToggletipState();
}

class _CarbonToggletipState extends State<CarbonToggletip> {
  late bool _open = widget.defaultOpen;
  final FocusNode _triggerFocus = FocusNode();
  // Shares a TapRegion group with the popover so tapping the trigger while
  // open is not mistaken for an outside tap (which would close-then-reopen).
  final Object _group = UniqueKey();

  @override
  void dispose() {
    _triggerFocus.dispose();
    super.dispose();
  }

  void _toggle() => setState(() => _open = !_open);

  void _close() {
    setState(() => _open = false);
    _triggerFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return CarbonPopover(
      open: _open,
      align: widget.align,
      autoAlign: widget.autoAlign,
      // Toggletip/index.tsx: highContrast, dropShadow={false}.
      highContrast: true,
      dropShadow: false,
      // _toggletip.scss: popover-offset 13px.
      offset: 13,
      onRequestClose: _close,
      tapRegionGroupId: _group,
      content: _ToggletipContent(
        content: widget.content,
        actions: widget.actions,
      ),
      child: TapRegion(
        groupId: _group,
        child: _ToggletipButton(
          focusNode: _triggerFocus,
          open: _open,
          label: widget.buttonLabel,
          onTap: _toggle,
          custom: widget.button,
        ),
      ),
    );
  }
}

/// The toggletip trigger: an info icon (or custom widget) that toggles on tap
/// or Enter/Space.
class _ToggletipButton extends StatefulWidget {
  const _ToggletipButton({
    required this.focusNode,
    required this.open,
    required this.label,
    required this.onTap,
    required this.custom,
  });

  final FocusNode focusNode;
  final bool open;
  final String label;
  final VoidCallback onTap;
  final Widget? custom;

  @override
  State<_ToggletipButton> createState() => _ToggletipButtonState();
}

class _ToggletipButtonState extends State<_ToggletipButton> {
  bool _hovered = false;
  bool _focused = false;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.space)) {
      widget.onTap();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final Widget child =
        widget.custom ??
        CarbonIcon(
          CarbonIcons.information,
          // icon-secondary at rest, icon-primary on hover/open.
          color: _hovered || widget.open
              ? theme.iconPrimary
              : theme.iconSecondary,
        );

    return CarbonControlSemantics(
      state: CarbonControlState.interactive,
      button: true,
      label: widget.label,
      readOnlyHint: '',
      expanded: widget.open,
      focusNode: widget.focusNode,
      onActivate: widget.onTap,
      builder: (FocusNode focus) => ExcludeSemantics(
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: Focus(
              focusNode: focus,
              onKeyEvent: _onKey,
              onFocusChange: (bool f) => setState(() => _focused = f),
              child: CarbonFocusRing(
                visible: _focused,
                child: Padding(
                  padding: const EdgeInsets.all(CarbonSpacing.spacing02),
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

/// The toggletip popover body: padded content with an optional actions row.
class _ToggletipContent extends StatelessWidget {
  const _ToggletipContent({required this.content, required this.actions});

  final Widget content;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final Widget body = DefaultTextStyle.merge(
      style: CarbonTypeStyles.body01.copyWith(
        color: CarbonTheme.of(context).textInverse,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          content,
          if (actions != null && actions!.isNotEmpty) ...<Widget>[
            const SizedBox(height: CarbonSpacing.spacing05),
            _ToggletipActions(actions: actions!),
          ],
        ],
      ),
    );
    return CarbonTheme(
      data: _inverse(
        // The unadapted tokens: [CarbonTheme.of] applies high contrast again
        // below, for the brightness of the inverse surface.
        context.dependOnInheritedWidgetOfExactType<CarbonTheme>()!.data,
      ),
      child: ConstrainedBox(
        // max-inline-size: 18rem.
        constraints: const BoxConstraints(maxWidth: 288),
        child: Padding(
          // padding: $spacing-05.
          padding: const EdgeInsets.all(CarbonSpacing.spacing05),
          child: body,
        ),
      ),
    );
  }

  /// The link and focus tokens `_toggletip.scss` redefines for its content.
  static CarbonThemeData _inverse(CarbonThemeData theme) {
    return theme.copyWith(
      brightness: theme.brightness == Brightness.dark
          ? Brightness.light
          : Brightness.dark,
      linkPrimary: theme.linkInverse,
      linkPrimaryHover: theme.linkInverseHover,
      linkVisited: theme.linkInverseVisited,
      focus: theme.focusInverse,
    );
  }
}

/// The actions beneath the content: space-between with a spacing-05 gap.
class _ToggletipActions extends StatelessWidget {
  const _ToggletipActions({required this.actions});

  final List<Widget> actions;

  static bool _isFlex(Widget action) => action is Flexible || action is Spacer;

  @override
  Widget build(BuildContext context) {
    // Carbon buttons are `inline-size: max-content` (button/_mixins.scss), but
    // a CarbonButton fills the width it is offered, up to 320px.
    final List<Widget> sized = <Widget>[
      for (final Widget action in actions)
        _isFlex(action) ? action : IntrinsicWidth(child: action),
    ];
    // Flex children are only valid directly inside a Row.
    if (actions.any(_isFlex)) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: CarbonSpacing.spacing05,
        children: sized,
      );
    }
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: CarbonSpacing.spacing05,
        runSpacing: CarbonSpacing.spacing05,
        children: sized,
      ),
    );
  }
}
