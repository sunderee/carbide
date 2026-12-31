// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// CarbonDataTableSkeleton against Carbon v11.123.0 (#470):
//   react/src/components/DataTableSkeleton/DataTableSkeleton.tsx
//   styles/scss/components/data-table/skeleton/_data-table-skeleton.scss

import 'dart:ui' show SemanticsRole;

import 'package:carbide/carbide.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';

Widget _host(
  Widget child, {
  double width = 600,
  TextDirection textDirection = TextDirection.ltr,
  MediaQueryData media = const MediaQueryData(),
}) => MediaQuery(
  data: media,
  child: Directionality(
    textDirection: textDirection,
    child: CarbonTheme(
      data: CarbonThemeData.white,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

Finder _bars(double width, double height) => find.byWidgetPredicate(
  (Widget widget) =>
      widget is CarbonSkeleton &&
      widget.width == width &&
      widget.height == height,
);

final Finder _titleBar = _bars(120, 24);
final Finder _descriptionBar = _bars(160, 16);
final Finder _toolbarBar = _bars(150, 48);
final Finder _cellBars = _bars(64, 16);

Iterable<String> _announced(WidgetTester tester) => tester.semantics
    .simulatedAccessibilityTraversal()
    .map((SemanticsNode node) => node.label)
    .where((String label) => label.isNotEmpty);

/// The fill and rect of every bordered row under [table].
List<(Color?, Rect)> _rows(WidgetTester tester, Type table) => <(Color?, Rect)>[
  for (final Element element
      in find
          .descendant(
            of: find.byType(table),
            matching: find.byType(DecoratedBox),
          )
          .evaluate())
    if ((element.widget as DecoratedBox).decoration case BoxDecoration(
      :final Color? color,
      border: Border(),
    ))
      (color, tester.getRect(find.byWidget(element.widget))),
];

void main() {
  group('structure', () {
    testWidgets('defaults match upstream', (WidgetTester tester) async {
      await tester.pumpWidget(_host(const CarbonDataTableSkeleton()));

      expect(tester.getRect(_titleBar), const Rect.fromLTWH(16, 16, 120, 24));
      expect(
        tester.getRect(_descriptionBar),
        const Rect.fromLTWH(16, 48, 160, 16),
      );
      // The toolbar follows the 24px header padding, at the inline end.
      expect(
        tester.getRect(_toolbarBar),
        const Rect.fromLTWH(450, 88, 150, 48),
      );
      // One header row and five body rows of five columns.
      expect(_cellBars, findsNWidgets(30));
      // Header cells are centred in 48px, in 120px columns.
      expect(
        tester.getRect(_cellBars.first),
        const Rect.fromLTWH(16, 152, 64, 16),
      );
      expect(
        tester.getRect(_cellBars.at(1)),
        const Rect.fromLTWH(136, 152, 64, 16),
      );
      // Title block 88 + toolbar 48 + header 48 + 5 rows of 48 + 1.
      expect(
        tester.getSize(find.byType(CarbonDataTableSkeleton)),
        const Size(600, 429),
      );
    });

    testWidgets('showHeader: false hides the title bars', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(const CarbonDataTableSkeleton(showHeader: false)),
      );
      expect(_titleBar, findsNothing);
      expect(_descriptionBar, findsNothing);
      expect(tester.getTopLeft(_toolbarBar).dy, 0);
    });

    testWidgets('showToolbar: false hides the toolbar and its label', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(const CarbonDataTableSkeleton(showToolbar: false)),
      );
      expect(_toolbarBar, findsNothing);
      expect(_titleBar, findsOneWidget);
      expect(_announced(tester), isEmpty);
      handle.dispose();
    });

    testWidgets('rowCount and columnCount set the grid', (
      WidgetTester tester,
    ) async {
      for (final (int rows, int columns) in <(int, int)>[
        (2, 3),
        (1, 6),
        (0, 2),
      ]) {
        await tester.pumpWidget(
          _host(CarbonDataTableSkeleton(rowCount: rows, columnCount: columns)),
        );
        expect(_cellBars, findsNWidgets((rows + 1) * columns));
      }
    });

    testWidgets('bars shrink in narrow columns', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(const CarbonDataTableSkeleton(), width: 320),
      );
      expect(tester.takeException(), isNull);
      // 320 / 5 columns, less 16px padding on each side.
      expect(tester.getSize(_cellBars.first), const Size(32, 16));
    });

    testWidgets('mirrors in RTL', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          const CarbonDataTableSkeleton(),
          textDirection: TextDirection.rtl,
        ),
      );
      expect(tester.getTopRight(_titleBar).dx, 584);
      expect(tester.getTopLeft(_toolbarBar).dx, 0);
      expect(tester.getTopRight(_cellBars.first).dx, 584);
    });
  });

  group('header labels', () {
    testWidgets('replace the bars; columnCount still wins', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          const CarbonDataTableSkeleton(
            rowCount: 2,
            columnCount: 2,
            headers: <String>['Name', 'Status', 'Ignored'],
          ),
        ),
      );
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Status'), findsOneWidget);
      expect(find.text('Ignored'), findsNothing);
      expect(_cellBars, findsNWidgets(4));
      expect(_announced(tester), <String>[
        'data table toolbar',
        'Name',
        'Status',
      ]);

      await tester.pumpWidget(
        _host(
          const CarbonDataTableSkeleton(
            columnCount: 3,
            headers: <String>['Name'],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Name'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('grow the row under text scaling', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          const CarbonDataTableSkeleton(
            headers: <String>['Name'],
            size: CarbonTableSize.xs,
            showHeader: false,
            showToolbar: false,
            rowCount: 0,
          ),
          media: const MediaQueryData(textScaler: TextScaler.linear(2)),
        ),
      );
      final double text = tester.getSize(find.text('Name')).height;
      expect(text, greaterThan(24));
      expect(tester.getSize(find.byType(CarbonDataTableSkeleton)).height, text);
    });
  });

  group('matches CarbonDataTable', () {
    for (final CarbonTableSize size in CarbonTableSize.values) {
      testWidgets('rows at ${size.name}', (WidgetTester tester) async {
        for (final bool zebra in <bool>[false, true]) {
          await tester.pumpWidget(
            _host(
              CarbonDataTable(
                size: size,
                zebra: zebra,
                columns: const <CarbonTableColumn>[
                  CarbonTableColumn(title: 'Name'),
                ],
                rows: const <CarbonTableRow>[
                  CarbonTableRow(cells: <Widget>[Text('A')]),
                  CarbonTableRow(cells: <Widget>[Text('B')]),
                  CarbonTableRow(cells: <Widget>[Text('C')]),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();
          final List<(Color?, Rect)> table = _rows(tester, CarbonDataTable);
          final Size tableSize = tester.getSize(find.byType(CarbonDataTable));

          await tester.pumpWidget(
            _host(
              CarbonDataTableSkeleton(
                size: size,
                zebra: zebra,
                rowCount: 3,
                showHeader: false,
                showToolbar: false,
              ),
            ),
          );
          final List<(Color?, Rect)> skeleton = _rows(
            tester,
            CarbonDataTableSkeleton,
          );

          expect(table, hasLength(3));
          expect(skeleton, table, reason: 'zebra: $zebra');
          expect(
            tester.getSize(find.byType(CarbonDataTableSkeleton)),
            tableSize,
          );
          // The size token, plus the 1px divider the table draws below it.
          expect(skeleton.first.$2.height, size.height + 1);
          expect(
            skeleton[1].$1,
            zebra
                ? CarbonThemeData.white.layerAccent01
                : CarbonThemeData.white.layer01,
          );
        }
      });
    }
  });

  group('semantics', () {
    for (final String? label in <String?>[null, "Barre d'outils du tableau"]) {
      testWidgets('toolbar region is named: ${label ?? 'default'}', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _host(
            label == null
                ? const CarbonDataTableSkeleton()
                : CarbonDataTableSkeleton(toolbarLabel: label),
          ),
        );
        final String expected = label ?? 'data table toolbar';
        // The shimmer bars stay hidden: the region is all that is announced.
        expect(_announced(tester), <String>[expected]);
        final SemanticsNode region = tester.semantics.find(
          find.bySemanticsLabel(expected),
        );
        expect(region.getSemanticsData().role, SemanticsRole.region);
        expect(region.rect.size, const Size(600, 48));
        await expectA11y(tester);
        handle.dispose();
      });
    }

    testWidgets('an empty label drops the region', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(const CarbonDataTableSkeleton(toolbarLabel: '')),
      );
      expect(tester.takeException(), isNull);
      expect(_toolbarBar, findsOneWidget);
      expect(_announced(tester), isEmpty);
      handle.dispose();
    });
  });

  testWidgets('reduced motion leaves every bar static', (
    WidgetTester tester,
  ) async {
    Color fill(Finder bar) => tester
        .widget<ColoredBox>(
          find.descendant(of: bar, matching: find.byType(ColoredBox)),
        )
        .color;

    await tester.pumpWidget(_host(const CarbonDataTableSkeleton()));
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpWidget(
      _host(
        const CarbonDataTableSkeleton(),
        media: const MediaQueryData(disableAnimations: true),
      ),
    );
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    // Header cells swap the two skeleton colors.
    expect(fill(_cellBars.first), CarbonThemeData.white.skeletonBackground);
    expect(fill(_cellBars.last), CarbonThemeData.white.skeletonElement);
    expect(fill(_titleBar), CarbonThemeData.white.skeletonElement);
    await expectA11y(tester);
  });

  group('goldens', () {
    testWidgets('default', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'data_table_skeleton',
        size: const Size(632, 461),
        // Mid-wipe, so both skeleton colors show.
        pumpBeforeSnapshot: const Duration(milliseconds: 300),
        builder: (_) => const Padding(
          padding: EdgeInsets.all(16),
          child: CarbonDataTableSkeleton(),
        ),
      );
    });

    testWidgets('zebra with header labels', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'data_table_skeleton_zebra',
        size: const Size(432, 200),
        containsText: true,
        pumpBeforeSnapshot: const Duration(milliseconds: 300),
        builder: (_) => const Padding(
          padding: EdgeInsets.all(16),
          child: CarbonDataTableSkeleton(
            rowCount: 4,
            columnCount: 3,
            headers: <String>['Name', 'Protocol', 'Status'],
            showHeader: false,
            showToolbar: false,
            size: CarbonTableSize.sm,
            zebra: true,
          ),
        ),
      );
    });
  });
}
