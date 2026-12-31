// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/tile/_tile.scss (radio-tile / is-selected rules)
//   react/src/components/{RadioTile,TileGroup}
//
// Focus reveals the tile, as RadioTile.tsx @ v11.123.0 does: the input's
// onFocus (:215) scrolls the visible tile into view with `block` and `inline`
// set to 'nearest' (:188-193, Carbon PR 23214), with no feature flag. The web
// component's radio-tile.ts does the same (:68-71, Carbon PR 24392). Flutter
// reveals a node only during focus traversal, so arrow-key roving, wrap-around
// and autofocus would otherwise leave the focused tile off-screen.
//
// TileGroup.tsx gives every tile's native radio input the same `name`, so the
// browser makes the group one tab stop. CarbonTileGroup reproduces that with
// FocusNode.skipTraversal.
//
// Completes the deferral from the tile family (#46): single-select tiles. In
// the default (v11) treatment a RadioTile shows the CheckmarkFilled indicator
// — the same chrome as CarbonSelectableTile, but with radio single-selection.

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../foundations/layout.dart';
import '../../foundations/motion.dart';
import '../../foundations/typography.dart';
import '../../icons/carbon_icon.dart';
import '../../icons/carbon_icons.dart';
import '../../theme/carbon_layer.dart';
import '../../theme/carbon_theme.dart';
import '../../theme/carbon_theme_data.dart';
import '../../utils/focus_ring.dart';
import '../../utils/interaction.dart';
import '../../utils/scroll_into_view.dart';
import '../form/carbon_form.dart';
import 'carbon_tile.dart';

/// A single-select tile with radio semantics.
///
/// Mirrors [CarbonSelectableTile]'s chrome — contextual `layer` fill,
/// `layerSelectedInverse` selection border, the 16px indicator at the
/// top-right — but uses the `CheckmarkFilled` indicator and single-select
/// (radio) behaviour. Normally built by [CarbonTileGroup]; use directly only
/// for a standalone tile. When the platform requests reduced motion, the
/// indicator fade and AI-decorator slide complete instantly.
///
/// Whenever the tile gains focus — by Tab, a tap, arrow keys in a
/// [CarbonTileGroup], [autofocus] or [FocusNode.requestFocus] — every
/// enclosing [Scrollable] jumps by the least distance that shows the whole
/// tile. Nothing scrolls when the tile is already fully visible.
///
/// ```dart
/// SizedBox(
///   height: 200,
///   child: SingleChildScrollView(
///     child: CarbonRadioTile(
///       selected: true,
///       autofocus: true,
///       onSelected: () {},
///       child: const Text('Revealed when focused'),
///     ),
///   ),
/// )
/// ```
class CarbonRadioTile extends StatelessWidget {
  /// Creates a radio tile.
  const CarbonRadioTile({
    super.key,
    required this.child,
    required this.selected,
    this.onSelected,
    this.focusNode,
    this.autofocus = false,
    this.aiLabel,
  });

  /// The tile content.
  final Widget child;

  /// An optional AI presence decorator (a `CarbonAILabel`), anchored to
  /// the tile's top end per upstream's `decorator` prop. At rest it sits
  /// in the corner (`$spacing-05`); when [selected] it slides inward to
  /// `$spacing-08`, making room for the checkmark indicator, at `fast-02`
  /// × standard-productive (`_tile.scss` `--tile--radio` AI selectors).
  final Widget? aiLabel;

  /// Whether this tile is the selected one in its group.
  final bool selected;

  /// Called when this tile is chosen; null disables it.
  final VoidCallback? onSelected;

  /// An optional focus node.
  final FocusNode? focusNode;

  /// Whether to request focus when first built.
  final bool autofocus;

  /// End padding reserving the indicator container (matches SelectableTile).
  static const double endPadding = 48;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final CarbonLayerTokens layer = CarbonLayer.of(context);
    final bool enabled = onSelected != null;
    final Duration fast02 = carbonDuration(context, CarbonDuration.fast02);

    return RevealOnFocus(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        enabled: enabled,
        child: CarbonInteraction(
          enabled: enabled,
          onPressed: onSelected,
          focusNode: focusNode,
          autofocus: autofocus,
          focusOnTap: true,
          builder: (BuildContext context, Set<WidgetState> states) {
            final bool hovered = states.contains(WidgetState.hovered);
            final bool focused = states.contains(WidgetState.focused);

            final Color border = selected
                ? (enabled
                      ? theme.layerSelectedInverse
                      : theme.layerSelectedDisabled)
                : const Color(0x00000000);
            final bool indicatorVisible =
                selected || ((hovered || focused) && enabled);

            return CarbonFocusRing(
              visible: focused,
              // Background/border per `_tile.scss`: $duration-moderate-01
              // motion(standard, productive).
              child: AnimatedContainer(
                duration: carbonDuration(context, CarbonDuration.moderate01),
                curve: CarbonEasing.standardProductive,
                constraints: const BoxConstraints(
                  minHeight: CarbonTileSpec.minHeight,
                  minWidth: CarbonTileSpec.minWidth,
                ),
                decoration: BoxDecoration(
                  color: hovered && enabled ? layer.layerHover : layer.layer,
                  border: Border.all(color: border),
                ),
                padding: const EdgeInsetsDirectional.only(
                  start: CarbonTileSpec.padding,
                  top: CarbonTileSpec.padding,
                  bottom: CarbonTileSpec.padding,
                  end: endPadding,
                ),
                child: Stack(
                  // The indicator and AI decorator sit in the reserved end
                  // padding, outside the Stack's content box, so they must
                  // not be clipped.
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    DefaultTextStyle(
                      style: CarbonTypeStyles.bodyCompact01.copyWith(
                        color: enabled ? theme.textPrimary : theme.textDisabled,
                      ),
                      child: child,
                    ),
                    PositionedDirectional(
                      top: 0,
                      end: CarbonTileSpec.padding - endPadding,
                      // Indicator fade per `_tile.scss`: opacity
                      // $duration-fast-02 motion(standard, productive).
                      child: AnimatedOpacity(
                        duration: fast02,
                        curve: CarbonEasing.standardProductive,
                        opacity: indicatorVisible ? 1 : 0,
                        child: CarbonIcon(
                          CarbonIcons.checkmarkFilled,
                          color: selected
                              ? theme.iconPrimary
                              : theme.iconSecondary,
                        ),
                      ),
                    ),
                    // AI decorator slide per `_tile.scss` `--tile--radio` AI
                    // selectors: inset-inline-end $duration-fast-02
                    // motion(standard, productive).
                    if (aiLabel != null)
                      AnimatedPositionedDirectional(
                        duration: fast02,
                        curve: CarbonEasing.standardProductive,
                        top: 0,
                        end:
                            (selected
                                ? CarbonSpacing.spacing08
                                : CarbonSpacing.spacing05) -
                            endPadding,
                        child: aiLabel!,
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A single-select group of [CarbonRadioTile]s (`<fieldset>` + `<legend>`).
///
/// Selection is driven by [value] / [onChanged]; tiles stack vertically with
/// `spacing-03` gaps, and arrow keys (up/down) rove selection with wrap.
///
/// The group is a single tab stop, like a native radio group: Tab enters on
/// the selected tile, or on the first one when nothing is selected, and the
/// next Tab leaves.
class CarbonTileGroup<T> extends StatefulWidget {
  /// Creates a tile group.
  const CarbonTileGroup({
    super.key,
    required this.legend,
    required this.options,
    required this.value,
    this.onChanged,
  });

  /// The group legend.
  final String legend;

  /// The options as (value, tile content) pairs.
  final List<(T value, Widget content)> options;

  /// The selected value.
  final T? value;

  /// Called with the chosen value; null disables the group.
  final ValueChanged<T>? onChanged;

  @override
  State<CarbonTileGroup<T>> createState() => _CarbonTileGroupState<T>();
}

class _CarbonTileGroupState<T> extends State<CarbonTileGroup<T>> {
  late List<FocusNode> _nodes;

  @override
  void initState() {
    super.initState();
    _nodes = List<FocusNode>.generate(
      widget.options.length,
      (_) => FocusNode(),
    );
  }

  @override
  void didUpdateWidget(CarbonTileGroup<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.options.length != widget.options.length) {
      for (final FocusNode node in _nodes) {
        node.dispose();
      }
      _nodes = List<FocusNode>.generate(
        widget.options.length,
        (_) => FocusNode(),
      );
    }
  }

  @override
  void dispose() {
    for (final FocusNode node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  /// The index of the only tile in the Tab order.
  ///
  /// The focused tile comes first: it can differ from the selected one, when
  /// the owner rejects a change or another tile is tapped, and Tab must then
  /// leave the group instead of stopping on the selection.
  int get _tabStop {
    final int focused = _nodes.indexWhere((FocusNode node) => node.hasFocus);
    if (focused >= 0) return focused;
    final int selected = widget.options.indexWhere(
      ((T, Widget) option) => option.$1 == widget.value,
    );
    return math.max(selected, 0);
  }

  /// Leaves only the tile at [_tabStop] in the Tab order.
  ///
  /// This sets the nodes' own flags because toggling
  /// [Focus.descendantsAreTraversable] around a tile does not undo itself: the
  /// tile's [Focus] copies the inherited value into its node when it rebuilds.
  void _updateTabStop() {
    final int tabStop = _tabStop;
    for (int i = 0; i < _nodes.length; i++) {
      _nodes[i].skipTraversal = i != tabStop;
    }
  }

  /// Rebuilds because [_tabStop] depends on which tile has focus.
  ///
  /// The nodes can't change here: the focus manager is still iterating over
  /// the changed nodes while it notifies them.
  void _onFocusChange(bool focused) {
    if (mounted) setState(() {});
  }

  void _move(int from, int delta) {
    final int count = widget.options.length;
    final int next = (from + delta + count) % count;
    widget.onChanged?.call(widget.options[next].$1);
    _nodes[next].requestFocus();
  }

  KeyEventResult _onKey(int index, KeyEvent event) {
    if (event is! KeyDownEvent || widget.onChanged == null) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _move(index, 1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _move(index, -1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onChanged != null;
    _updateTabStop();
    return CarbonFormGroup(
      legend: widget.legend,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int i = 0; i < widget.options.length; i++)
            Padding(
              padding: EdgeInsets.only(
                top: i == 0 ? 0 : CarbonSpacing.spacing02,
              ),
              child: Focus(
                canRequestFocus: false,
                skipTraversal: true,
                includeSemantics: false,
                onFocusChange: _onFocusChange,
                onKeyEvent: (FocusNode _, KeyEvent event) => _onKey(i, event),
                child: CarbonRadioTile(
                  selected: widget.value == widget.options[i].$1,
                  focusNode: _nodes[i],
                  onSelected: enabled
                      ? () => widget.onChanged!(widget.options[i].$1)
                      : null,
                  child: widget.options[i].$2,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
