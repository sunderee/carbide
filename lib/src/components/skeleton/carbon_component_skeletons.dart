// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   react/src/components/*/*.Skeleton.tsx and DataTableSkeleton
//   styles/scss/components/skeleton-styles/_skeleton-styles.scss
//   styles/scss/components/data-table/skeleton/_data-table-skeleton.scss
//   styles/scss/components/data-table/_data-table.scss
//   styles/scss/components/data-table/action/_data-table-action.scss
//
// Component-specific loading skeletons, composed from CarbonSkeleton. Each
// mimics the footprint of its component (a label + field bar, a selection
// control, or a structural grid of shimmer cells).

import 'dart:ui' show SemanticsRole;

import 'package:flutter/widgets.dart';

import '../../foundations/layout.dart';
import '../../foundations/typography.dart';
import '../../theme/carbon_layer.dart';
import '../../theme/carbon_theme.dart';
import '../../theme/carbon_theme_data.dart';
import '../accordion/accordion_flush_rule.dart';
import '../data_table/carbon_data_table.dart' show CarbonTableSize;
import '../form/carbon_form.dart' show CarbonFieldSize;
import 'carbon_skeleton.dart';
import 'carbon_skeleton_shapes.dart' show CarbonButtonSkeleton;

// A label placeholder bar (label-01 line) used above form fields.
Widget _label() => const CarbonSkeleton(width: 75, height: 14);

// A field-shaped skeleton: a label bar above a full-width field bar. The
// fluid variant is a single 64px field with the label bar inside (each
// upstream Fluid* component ships a matching `.Skeleton`).
class _FieldSkeleton extends StatelessWidget {
  const _FieldSkeleton({
    this.fieldHeight = 40,
    this.hideLabel = false,
    this.fluid = false,
  });

  final double fieldHeight;
  final bool hideLabel;
  final bool fluid;

  @override
  Widget build(BuildContext context) {
    if (fluid) {
      return SizedBox(
        height: 64,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: CarbonLayer.of(context).field,
            border: Border(
              bottom: BorderSide(color: CarbonLayer.of(context).borderSubtle),
            ),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              start: CarbonSpacing.spacing05,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _label(),
                const SizedBox(height: CarbonSpacing.spacing03),
                const CarbonSkeleton(width: 160, height: 14),
              ],
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (!hideLabel) ...<Widget>[
          _label(),
          const SizedBox(height: CarbonSpacing.spacing03),
        ],
        CarbonSkeleton(height: fieldHeight),
      ],
    );
  }
}

/// A loading placeholder for a text or password input.
class CarbonTextInputSkeleton extends StatelessWidget {
  /// Creates a text-input skeleton.
  const CarbonTextInputSkeleton({
    super.key,
    this.hideLabel = false,
    this.size = CarbonFieldSize.md,
    this.fluid = false,
  });

  /// Whether to omit the label bar.
  final bool hideLabel;

  /// The field size, matching the control this stands in for. Ignored when
  /// [fluid].
  final CarbonFieldSize size;

  /// The fluid variant: a single 64px field with the label bar inside.
  final bool fluid;

  @override
  Widget build(BuildContext context) => _FieldSkeleton(
    fieldHeight: size.height,
    hideLabel: hideLabel,
    fluid: fluid,
  );
}

/// A loading placeholder for a text area.
class CarbonTextAreaSkeleton extends StatelessWidget {
  /// Creates a text-area skeleton.
  const CarbonTextAreaSkeleton({super.key, this.hideLabel = false});

  /// Whether to omit the label bar.
  final bool hideLabel;

  @override
  Widget build(BuildContext context) =>
      _FieldSkeleton(fieldHeight: 100, hideLabel: hideLabel);
}

/// A loading placeholder for a number input.
class CarbonNumberInputSkeleton extends StatelessWidget {
  /// Creates a number-input skeleton.
  const CarbonNumberInputSkeleton({
    super.key,
    this.hideLabel = false,
    this.size = CarbonFieldSize.md,
  });

  /// Whether to omit the label bar.
  final bool hideLabel;

  /// The field size, matching the control this stands in for.
  final CarbonFieldSize size;

  @override
  Widget build(BuildContext context) =>
      _FieldSkeleton(fieldHeight: size.height, hideLabel: hideLabel);
}

/// A loading placeholder for a select.
class CarbonSelectSkeleton extends StatelessWidget {
  /// Creates a select skeleton.
  const CarbonSelectSkeleton({
    super.key,
    this.hideLabel = false,
    this.size = CarbonFieldSize.md,
    this.fluid = false,
  });

  /// Whether to omit the label bar.
  final bool hideLabel;

  /// The field size, matching the control this stands in for. Ignored when
  /// [fluid].
  final CarbonFieldSize size;

  /// The fluid variant: a single 64px field with the label bar inside.
  final bool fluid;

  @override
  Widget build(BuildContext context) => _FieldSkeleton(
    fieldHeight: size.height,
    hideLabel: hideLabel,
    fluid: fluid,
  );
}

/// A loading placeholder for a dropdown.
class CarbonDropdownSkeleton extends StatelessWidget {
  /// Creates a dropdown skeleton.
  const CarbonDropdownSkeleton({
    super.key,
    this.hideLabel = false,
    this.fluid = false,
  });

  /// Whether to omit the label bar.
  final bool hideLabel;

  /// The fluid variant: a single 64px field with the label bar inside.
  final bool fluid;

  @override
  Widget build(BuildContext context) =>
      _FieldSkeleton(hideLabel: hideLabel, fluid: fluid);
}

/// A loading placeholder for a date picker.
class CarbonDatePickerSkeleton extends StatelessWidget {
  /// Creates a date-picker skeleton.
  const CarbonDatePickerSkeleton({super.key, this.hideLabel = false});

  /// Whether to omit the label bar.
  final bool hideLabel;

  @override
  Widget build(BuildContext context) => _FieldSkeleton(hideLabel: hideLabel);
}

/// A loading placeholder for a search field (a full-width bar).
class CarbonSearchSkeleton extends StatelessWidget {
  /// Creates a search skeleton.
  const CarbonSearchSkeleton({super.key, this.size = CarbonFieldSize.md});

  /// The field size, matching the control this stands in for.
  final CarbonFieldSize size;

  @override
  Widget build(BuildContext context) => CarbonSkeleton(height: size.height);
}

// A selection control skeleton: a small shape + a label bar.
class _SelectionSkeleton extends StatelessWidget {
  const _SelectionSkeleton({required this.shape});

  final Widget shape;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        shape,
        const SizedBox(width: CarbonSpacing.spacing03),
        const CarbonSkeleton(width: 100, height: 14),
      ],
    );
  }
}

/// A loading placeholder for a checkbox.
class CarbonCheckboxSkeleton extends StatelessWidget {
  /// Creates a checkbox skeleton.
  const CarbonCheckboxSkeleton({super.key});

  @override
  Widget build(BuildContext context) =>
      const _SelectionSkeleton(shape: CarbonSkeleton(width: 16, height: 16));
}

/// A loading placeholder for a radio button.
class CarbonRadioButtonSkeleton extends StatelessWidget {
  /// Creates a radio-button skeleton.
  const CarbonRadioButtonSkeleton({super.key});

  @override
  Widget build(BuildContext context) => _SelectionSkeleton(
    shape: CarbonSkeleton(
      width: 16,
      height: 16,
      borderRadius: BorderRadius.circular(16),
    ),
  );
}

/// A loading placeholder for a toggle.
class CarbonToggleSkeleton extends StatelessWidget {
  /// Creates a toggle skeleton.
  const CarbonToggleSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _label(),
        const SizedBox(height: CarbonSpacing.spacing03),
        CarbonSkeleton(
          width: 48,
          height: 24,
          borderRadius: BorderRadius.circular(24),
        ),
      ],
    );
  }
}

/// A loading placeholder for a slider.
class CarbonSliderSkeleton extends StatelessWidget {
  /// Creates a slider skeleton.
  const CarbonSliderSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _label(),
        const SizedBox(height: CarbonSpacing.spacing05),
        Row(
          children: <Widget>[
            const Expanded(child: CarbonSkeleton(height: 2)),
            const SizedBox(width: CarbonSpacing.spacing03),
            CarbonSkeleton(
              width: 14,
              height: 14,
              borderRadius: BorderRadius.circular(14),
            ),
          ],
        ),
      ],
    );
  }
}

/// A loading placeholder for a file uploader (label + drop button).
class CarbonFileUploaderSkeleton extends StatelessWidget {
  /// Creates a file-uploader skeleton.
  const CarbonFileUploaderSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _label(),
        const SizedBox(height: CarbonSpacing.spacing05),
        const CarbonSkeleton(width: 150, height: 40),
      ],
    );
  }
}

/// A loading placeholder for a tabs bar.
class CarbonTabsSkeleton extends StatelessWidget {
  /// Creates a tabs skeleton.
  const CarbonTabsSkeleton({super.key, this.count = 4});

  /// The number of tab placeholders.
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < count; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: CarbonSpacing.spacing03),
          const CarbonSkeleton(width: 80, height: 40),
        ],
      ],
    );
  }
}

/// A loading placeholder for a breadcrumb trail.
class CarbonBreadcrumbSkeleton extends StatelessWidget {
  /// Creates a breadcrumb skeleton.
  const CarbonBreadcrumbSkeleton({super.key, this.count = 3});

  /// The number of breadcrumb placeholders.
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < count; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: CarbonSpacing.spacing05),
          const CarbonSkeleton(width: 56, height: 14),
        ],
      ],
    );
  }
}

/// A loading placeholder for the pagination bar.
class CarbonPaginationSkeleton extends StatelessWidget {
  /// Creates a pagination skeleton.
  const CarbonPaginationSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const CarbonSkeleton(height: 40);
}

/// A loading placeholder for a progress indicator.
class CarbonProgressIndicatorSkeleton extends StatelessWidget {
  /// Creates a progress-indicator skeleton.
  const CarbonProgressIndicatorSkeleton({super.key, this.count = 4});

  /// The number of step placeholders.
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        for (int i = 0; i < count; i++) ...<Widget>[
          if (i > 0)
            const SizedBox(width: 40, child: CarbonSkeleton(height: 1)),
          CarbonSkeleton(
            width: 16,
            height: 16,
            borderRadius: BorderRadius.circular(16),
          ),
        ],
      ],
    );
  }
}

/// A loading placeholder for an accordion.
class CarbonAccordionSkeleton extends StatelessWidget {
  /// Creates an accordion skeleton.
  const CarbonAccordionSkeleton({
    super.key,
    this.count = 4,
    this.flush = false,
  });

  /// The number of accordion-item placeholders.
  final int count;

  /// Whether to stand in for a `CarbonAccordion` with its `flush` set.
  ///
  /// The placeholders then sit in medium title rows between rules that line up
  /// with them, so nothing moves when a medium flush accordion replaces them.
  final bool flush;

  @override
  Widget build(BuildContext context) {
    return AccordionFlushRule(
      edge: VerticalDirection.up,
      visible: flush && count > 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int i = 0; i < count; i++) _AccordionSkeletonRow(flush: flush),
        ],
      ),
    );
  }
}

class _AccordionSkeletonRow extends StatelessWidget {
  const _AccordionSkeletonRow({required this.flush});

  final bool flush;

  @override
  Widget build(BuildContext context) {
    const Widget bars = Row(
      children: <Widget>[
        Expanded(child: CarbonSkeleton(height: 14)),
        SizedBox(width: CarbonSpacing.spacing05),
        CarbonSkeleton(width: 16, height: 16),
      ],
    );
    if (!flush) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 1),
        child: bars,
      );
    }
    return AccordionFlushRule(
      edge: VerticalDirection.down,
      child: SizedBox(
        height: CarbonFieldSize.md.height,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: CarbonSpacing.spacing05),
          child: bars,
        ),
      ),
    );
  }
}

/// A loading placeholder for a structured list.
class CarbonStructuredListSkeleton extends StatelessWidget {
  /// Creates a structured-list skeleton.
  const CarbonStructuredListSkeleton({
    super.key,
    this.rowCount = 4,
    this.columnCount = 3,
  });

  /// The number of placeholder rows.
  final int rowCount;

  /// The number of placeholder columns.
  final int columnCount;

  @override
  Widget build(BuildContext context) =>
      _SkeletonGrid(rowCount: rowCount, columnCount: columnCount);
}

/// A loading placeholder for a data table.
///
/// By default it stands in for a table with a title, a description and a
/// toolbar: header bars, a toolbar region, a header row and [rowCount] body
/// rows. Turn off the regions the loaded table does not have, and pass its
/// [size] and [zebra], so nothing moves when the data arrives.
///
/// Rows have the same heights, dividers and striping as a `CarbonDataTable`.
/// Bars are 64×16 and shrink in columns too narrow for them. The width must be
/// bounded.
///
/// The bars are hidden from assistive technology. Only the toolbar region's
/// [toolbarLabel] and any [headers] are announced.
///
/// ```dart
/// loading
///     ? const CarbonDataTableSkeleton(
///         showToolbar: false,
///         columnCount: 2,
///         headers: <String>['Name', 'Status'],
///       )
///     : CarbonDataTable(
///         title: 'Routines',
///         description: 'Nightly jobs',
///         columns: columns,
///         rows: rows,
///       )
/// ```
class CarbonDataTableSkeleton extends StatelessWidget {
  /// Creates a data-table skeleton.
  const CarbonDataTableSkeleton({
    super.key,
    this.rowCount = 5,
    this.columnCount = 5,
    this.headers,
    this.showHeader = true,
    this.showToolbar = true,
    this.toolbarLabel = 'data table toolbar',
    this.size = CarbonTableSize.lg,
    this.zebra = false,
  });

  /// The number of body rows.
  final int rowCount;

  /// The number of columns.
  final int columnCount;

  /// Column labels shown in the header row instead of shimmer bars.
  ///
  /// [columnCount] still sets the number of columns: extra labels are ignored
  /// and columns without a label stay blank.
  final List<String>? headers;

  /// Whether to show placeholders for the table's title and description.
  final bool showHeader;

  /// Whether to show a placeholder for the table's toolbar.
  final bool showToolbar;

  /// The accessible name of the toolbar region.
  ///
  /// Supply a localized name in apps that are not in English. An empty name
  /// leaves the region out of the semantics tree.
  final String toolbarLabel;

  /// The row height, matching the table this stands in for.
  final CarbonTableSize size;

  /// Whether even rows are tinted.
  final bool zebra;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: CarbonLayer.of(context).layer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (showHeader) const _TableSkeletonTitle(),
          if (showToolbar) _TableSkeletonToolbar(label: toolbarLabel),
          _TableSkeletonHeaderRow(
            columnCount: columnCount,
            headers: headers,
            size: size,
          ),
          for (int row = 0; row < rowCount; row++)
            _TableSkeletonBodyRow(
              columnCount: columnCount,
              size: size,
              // CSS counts rows from 1, so its even rows are odd indices.
              tinted: zebra && row.isOdd,
              isLast: row == rowCount - 1,
            ),
        ],
      ),
    );
  }
}

/// The title (120×24) and description (160×16) bars above the table.
class _TableSkeletonTitle extends StatelessWidget {
  const _TableSkeletonTitle();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.fromLTRB(
      CarbonSpacing.spacing05,
      CarbonSpacing.spacing05,
      CarbonSpacing.spacing05,
      CarbonSpacing.spacing06,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CarbonSkeleton(width: 120, height: 24),
        SizedBox(height: CarbonSpacing.spacing03),
        CarbonSkeleton(width: 160, height: 16),
      ],
    ),
  );
}

/// The toolbar region with its trailing action placeholder.
///
/// Upstream gives the placeholder the `btn--sm` class, but that class no
/// longer sets a height: the button fills the 48px toolbar at every table
/// size.
class _TableSkeletonToolbar extends StatelessWidget {
  const _TableSkeletonToolbar({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    const Widget action = Align(
      alignment: AlignmentDirectional.centerEnd,
      heightFactor: 1,
      child: CarbonButtonSkeleton(),
    );
    if (label.isEmpty) return action;
    return Semantics(
      container: true,
      role: SemanticsRole.region,
      label: label,
      child: action,
    );
  }
}

/// The header row: column labels, or shimmer bars when there are none.
class _TableSkeletonHeaderRow extends StatelessWidget {
  const _TableSkeletonHeaderRow({
    required this.columnCount,
    required this.headers,
    required this.size,
  });

  final int columnCount;
  final List<String>? headers;
  final CarbonTableSize size;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final List<String>? labels = headers;
    final Widget cells = _TableSkeletonCells(
      columnCount: columnCount,
      minHeight: size.height,
      cellBuilder: (int column) => labels == null
          ? const _TableSkeletonBar()
          : Text(
              column < labels.length ? labels[column] : '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CarbonTypeStyles.headingCompact01.copyWith(
                color: theme.textPrimary,
              ),
            ),
    );
    return ColoredBox(
      color: CarbonLayer.of(context).layerAccent,
      // Upstream swaps the two skeleton colors in header cells, so the bars
      // stand out from the accent fill.
      child: CarbonTheme(
        data: theme.copyWith(
          skeletonBackground: theme.skeletonElement,
          skeletonElement: theme.skeletonBackground,
        ),
        child: cells,
      ),
    );
  }
}

/// A body row of shimmer bars with the table's divider and zebra fill.
class _TableSkeletonBodyRow extends StatelessWidget {
  const _TableSkeletonBodyRow({
    required this.columnCount,
    required this.size,
    required this.tinted,
    required this.isLast,
  });

  final int columnCount;
  final CarbonTableSize size;
  final bool tinted;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final CarbonLayerTokens layer = CarbonLayer.of(context);
    // As in CarbonDataTable, the 1px divider sits below the row height and is
    // transparent on the last row.
    return Container(
      decoration: BoxDecoration(
        color: tinted ? layer.layerAccent : layer.layer,
        border: Border(
          bottom: BorderSide(
            color: isLast ? const Color(0x00000000) : layer.borderSubtle,
          ),
        ),
      ),
      child: _TableSkeletonCells(
        columnCount: columnCount,
        minHeight: size.height,
        cellBuilder: (_) => const _TableSkeletonBar(),
      ),
    );
  }
}

/// Equal-width table cells, at least [minHeight] tall.
class _TableSkeletonCells extends StatelessWidget {
  const _TableSkeletonCells({
    required this.columnCount,
    required this.minHeight,
    required this.cellBuilder,
  });

  final int columnCount;
  final double minHeight;
  final Widget Function(int column) cellBuilder;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: minHeight),
    child: Row(
      children: <Widget>[
        for (int column = 0; column < columnCount; column++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CarbonSpacing.spacing05,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                heightFactor: 1,
                child: cellBuilder(column),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The 64×16 bar that stands in for a cell's content.
class _TableSkeletonBar extends StatelessWidget {
  const _TableSkeletonBar();

  @override
  Widget build(BuildContext context) =>
      const CarbonSkeleton(width: 64, height: 16);
}

/// The grid of full-width shimmer cells of the structured-list skeleton.
class _SkeletonGrid extends StatelessWidget {
  const _SkeletonGrid({required this.rowCount, required this.columnCount});

  final int rowCount;
  final int columnCount;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int r = 0; r < rowCount; r++)
          SizedBox(
            height: 40,
            child: Row(
              children: <Widget>[
                for (int c = 0; c < columnCount; c++) ...<Widget>[
                  if (c > 0) const SizedBox(width: CarbonSpacing.spacing05),
                  const Expanded(child: CarbonSkeleton(height: 14)),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
