// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/structured-list/_structured-list.scss
//   styles/scss/components/structured-list/_mixins.scss
//   react/src/components/StructuredList/StructuredList.tsx
//
// StructuredList: a lightweight table-like list with a header row and body
// rows, plus an optional single-select (radio) variant.

import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../foundations/layout.dart';
import '../../foundations/typography.dart';
import '../../icons/carbon_icon.dart';
import '../../icons/carbon_icons.dart';
import '../../theme/carbon_layer.dart';
import '../../theme/carbon_theme.dart';
import '../../theme/carbon_theme_data.dart';
import '../../utils/focus_ring.dart';

/// A row in a [CarbonStructuredList].
class CarbonStructuredListRow {
  /// Creates a structured-list row.
  const CarbonStructuredListRow({required this.cells});

  /// The cell contents, one per column.
  final List<Widget> cells;
}

/// A lightweight table-like list with a header and body rows.
///
/// When [selectable], rows act as a single-select radio group with a trailing
/// checkmark on the selected row.
///
/// Assistive technology reads the list as a table: the [headers] are its column
/// headers and come first. A selectable row is one cell that holds a radio
/// button, named by the text of the whole row.
///
/// ```dart
/// CarbonStructuredList(
///   headers: const <String>['Name', 'Type'],
///   rows: const <CarbonStructuredListRow>[
///     CarbonStructuredListRow(cells: <Widget>[Text('Load'), Text('Routine')]),
///   ],
/// )
/// ```
///
/// Set [condensed] for shorter rows, and [flush] to line the text up with the
/// ends of the rules:
///
/// ```dart
/// CarbonStructuredList(
///   condensed: true,
///   flush: true,
///   headers: const <String>['Name', 'Type'],
///   rows: const <CarbonStructuredListRow>[
///     CarbonStructuredListRow(cells: <Widget>[Text('Load'), Text('Routine')]),
///   ],
/// )
/// ```
class CarbonStructuredList extends StatefulWidget {
  /// Creates a structured list.
  const CarbonStructuredList({
    required this.headers,
    required this.rows,
    super.key,
    this.selectable = false,
    this.selectedIndex,
    this.onSelected,
    this.condensed = false,
    this.flush = false,
  });

  /// The column headers.
  final List<String> headers;

  /// The body rows.
  final List<CarbonStructuredListRow> rows;

  /// Whether rows are single-selectable.
  final bool selectable;

  /// The selected row (controlled); null lets the widget manage it.
  final int? selectedIndex;

  /// Called with the selected row index.
  final ValueChanged<int>? onSelected;

  /// Whether cells have 8px of padding, which makes the rows shorter.
  ///
  /// The first column keeps its 16px start inset. Works with [selectable] and
  /// with [flush].
  final bool condensed;

  /// Whether the text starts at the edge of the list, in line with the rules.
  ///
  /// Each cell then has no start padding and 16px of end padding. The rules
  /// keep the full width.
  ///
  /// Has no effect when [selectable] is true, as in Carbon.
  final bool flush;

  @override
  State<CarbonStructuredList> createState() => _CarbonStructuredListState();
}

class _CarbonStructuredListState extends State<CarbonStructuredList> {
  int? _selected;

  int? get _current => widget.selectedIndex ?? _selected;

  void _select(int index) {
    widget.onSelected?.call(index);
    if (widget.selectedIndex == null) setState(() => _selected = index);
  }

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final _CellPadding padding = _CellPadding(
      condensed: widget.condensed,
      flush: widget.flush && !widget.selectable,
    );

    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.table,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Header row.
          _SemanticRow(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: theme.borderStrong01)),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: padding.listInset,
                  vertical: CarbonSpacing.spacing03,
                ),
                child: Row(
                  children: <Widget>[
                    for (final (int column, String header)
                        in widget.headers.indexed)
                      Expanded(
                        child: Semantics(
                          container: true,
                          role: SemanticsRole.columnHeader,
                          child: Padding(
                            padding: padding.cell(column),
                            child: Text(
                              header,
                              style: CarbonTypeStyles.label01.copyWith(
                                color: theme.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (widget.selectable)
                      Padding(
                        padding: padding.checkmark,
                        child: const SizedBox(width: 24),
                      ),
                  ],
                ),
              ),
            ),
          ),
          for (int i = 0; i < widget.rows.length; i++)
            _Row(
              row: widget.rows[i],
              padding: padding,
              selectable: widget.selectable,
              selected: i == _current,
              onTap: widget.selectable ? () => _select(i) : null,
            ),
        ],
      ),
    );
  }
}

/// The cell padding of a structured list, from `_structured-list.scss`.
@immutable
class _CellPadding {
  const _CellPadding({required this.condensed, required this.flush});

  final bool condensed;

  /// The resolved flush state: already false for a selectable list.
  final bool flush;

  /// The space on each side of a whole row.
  ///
  /// Only the default treatment uses it; the others pad each cell instead.
  double get listInset => condensed || flush ? 0 : CarbonSpacing.spacing05;

  /// The space above and below the content of a body cell.
  ///
  /// Each cell pads itself, so a blank cell has a height. Flutter drops empty
  /// semantics nodes, which would shift the cells after it to the wrong header.
  double get bodyVertical =>
      condensed ? CarbonSpacing.spacing03 : CarbonSpacing.spacing05;

  /// The horizontal padding of the cell in [column].
  ///
  /// Carbon's flush selectors outrank the condensed ones, so a list with both
  /// takes its horizontal padding from flush.
  EdgeInsetsDirectional cell(int column) {
    if (flush) {
      return const EdgeInsetsDirectional.only(end: CarbonSpacing.spacing05);
    }
    if (!condensed) return EdgeInsetsDirectional.zero;
    return EdgeInsetsDirectional.only(
      start: column == 0 ? CarbonSpacing.spacing05 : CarbonSpacing.spacing03,
      end: CarbonSpacing.spacing03,
    );
  }

  /// The padding of the trailing checkmark column.
  EdgeInsetsDirectional get checkmark =>
      EdgeInsetsDirectional.only(end: condensed ? CarbonSpacing.spacing03 : 0);
}

class _Row extends StatefulWidget {
  const _Row({
    required this.row,
    required this.padding,
    required this.selectable,
    required this.selected,
    required this.onTap,
  });

  final CarbonStructuredListRow row;
  final _CellPadding padding;
  final bool selectable;
  final bool selected;
  final VoidCallback? onTap;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _hovered = false;
  bool _focused = false;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (widget.onTap != null &&
        event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.space)) {
      widget.onTap!();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final CarbonLayerTokens layer = CarbonLayer.of(context);

    final Color background = widget.selected
        ? layer.layerSelected
        : _hovered && widget.selectable
        ? layer.layerHover
        : const Color(0x00000000);

    final EdgeInsets vertical = EdgeInsets.symmetric(
      vertical: widget.padding.bodyVertical,
    );

    final List<Widget> cells = <Widget>[
      for (final (int column, Widget cell) in widget.row.cells.indexed)
        Padding(
          padding: widget.padding.cell(column).add(vertical),
          child: cell,
        ),
    ];

    final Widget content = DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        border: Border(bottom: BorderSide(color: layer.borderSubtle)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: widget.padding.listInset),
        child: DefaultTextStyle.merge(
          style: CarbonTypeStyles.bodyCompact01.copyWith(
            color: theme.textPrimary,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final Widget cell in cells)
                Expanded(
                  child: widget.selectable ? cell : _SemanticCell(child: cell),
                ),
              if (widget.selectable)
                Padding(
                  padding: widget.padding.checkmark.add(vertical),
                  child: SizedBox(
                    width: 24,
                    child: widget.selected
                        ? CarbonIcon(
                            CarbonIcons.checkmarkFilled,
                            color: theme.iconPrimary,
                          )
                        : null,
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (widget.onTap == null) return _SemanticRow(child: content);

    // Merge the row's cell text into a single radio node. The radio needs its
    // own node inside the cell: on the web a role replaces the radio semantics.
    final Widget radio = MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: widget.selected,
        onTap: widget.onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: Focus(
              onKeyEvent: _onKey,
              onFocusChange: (bool f) => setState(() => _focused = f),
              child: CarbonFocusRing(
                visible: _focused,
                inset: true,
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
    return _SemanticRow(child: _SemanticCell(child: radio));
  }
}

/// Exposes [child] as a table row.
///
/// The text direction makes the cells read from the first column, also when
/// the app around the list has the other direction.
class _SemanticRow extends StatelessWidget {
  const _SemanticRow({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    role: SemanticsRole.row,
    textDirection: Directionality.of(context),
    child: child,
  );
}

/// Exposes [child] as a table cell.
///
/// The child keeps its own nodes, so a control in a cell stays a control.
class _SemanticCell extends StatelessWidget {
  const _SemanticCell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    role: SemanticsRole.cell,
    child: child,
  );
}
