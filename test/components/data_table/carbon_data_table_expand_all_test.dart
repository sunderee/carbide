// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';

const String _expandAll = 'Expand all rows';
const String _collapseAll = 'Collapse all rows';

const List<CarbonTableColumn> _columns = <CarbonTableColumn>[
  CarbonTableColumn(title: 'Name'),
  CarbonTableColumn(title: 'Status'),
];

/// Three records; the last has nothing to expand.
const List<CarbonTableRow> _rows = <CarbonTableRow>[
  CarbonTableRow(
    id: 'a',
    label: 'Alpha',
    cells: <Widget>[Text('Alpha'), Text('Ready')],
    expandedContent: Text('Alpha details'),
  ),
  CarbonTableRow(
    id: 'b',
    label: 'Beta',
    cells: <Widget>[Text('Beta'), Text('Stopped')],
    expandedContent: Text('Beta details'),
  ),
  CarbonTableRow(
    id: 'c',
    label: 'Gamma',
    cells: <Widget>[Text('Gamma'), Text('Ready')],
  ),
];

enum _Mode { ids, legacy, sticky, legacySticky, virtualized, virtualizedSticky }

/// A controlled table that records every expansion callback.
class _Table extends StatefulWidget {
  const _Table({
    this.mode = _Mode.ids,
    this.initial = const <Object>{},
    this.rows = _rows,
    this.selection = CarbonTableSelection.none,
    this.size = CarbonTableSize.lg,
  });

  final _Mode mode;
  final Set<Object> initial;
  final List<CarbonTableRow> rows;
  final CarbonTableSelection selection;
  final CarbonTableSize size;

  @override
  State<_Table> createState() => _TableState();
}

class _TableState extends State<_Table> {
  late Set<Object> expanded = widget.initial;
  final List<Set<Object>> calls = <Set<Object>>[];

  void _changed(Set<Object> next) => setState(() {
    calls.add(next);
    expanded = next;
  });

  @override
  Widget build(BuildContext context) => switch (widget.mode) {
    _Mode.legacy || _Mode.legacySticky => CarbonDataTable(
      columns: _columns,
      rows: widget.rows,
      size: widget.size,
      expandable: true,
      showExpandAll: true,
      stickyHeader: widget.mode == _Mode.legacySticky,
      expandedRows: expanded.cast<int>(),
      onExpandedChanged: _changed,
    ),
    _ => CarbonDataTable(
      columns: _columns,
      rows: widget.rows,
      size: widget.size,
      expandable: true,
      showExpandAll: true,
      selection: widget.selection,
      onSelectedRowIdsChanged: widget.selection == CarbonTableSelection.none
          ? null
          : (_) {},
      virtualized:
          widget.mode == _Mode.virtualized ||
          widget.mode == _Mode.virtualizedSticky,
      stickyHeader:
          widget.mode == _Mode.sticky || widget.mode == _Mode.virtualizedSticky,
      expandedRowIds: expanded,
      onExpansionChanged: _changed,
    ),
  };
}

Widget _host(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  double scale = 1,
}) => Directionality(
  textDirection: direction,
  child: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: CarbonTheme(
      data: CarbonThemeData.white,
      child: Center(child: SizedBox(width: 520, child: child)),
    ),
  ),
);

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label));
  await tester.pumpAndSettle();
}

_TableState _state(WidgetTester tester) => tester.state(find.byType(_Table));

void main() {
  group('visibility', () {
    for (final (bool expandable, bool showExpandAll) in <(bool, bool)>[
      (true, false),
      (false, true),
    ]) {
      testWidgets(
        'no toggle with expandable=$expandable showExpandAll=$showExpandAll',
        (WidgetTester tester) async {
          await tester.pumpWidget(
            _host(
              CarbonDataTable(
                columns: _columns,
                rows: _rows,
                expandable: expandable,
                showExpandAll: showExpandAll,
                expandedRowIds: const <Object>{},
                onExpansionChanged: (_) {},
              ),
            ),
          );
          expect(find.bySemanticsLabel(_expandAll), findsNothing);
          expect(find.bySemanticsLabel(_collapseAll), findsNothing);
        },
      );
    }

    test('is off by default', () {
      const CarbonDataTable table = CarbonDataTable(
        columns: _columns,
        rows: _rows,
        expandable: true,
      );
      expect(table.showExpandAll, isFalse);
    });
  });

  group('state follows the rows', () {
    for (final _Mode mode in _Mode.values) {
      final bool legacy = mode == _Mode.legacy || mode == _Mode.legacySticky;
      final Object a = legacy ? 0 : 'a';
      final Object b = legacy ? 1 : 'b';

      testWidgets('opening each row lets one click collapse all: $mode', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(_host(_Table(mode: mode)));
        await _tap(tester, 'Expand row Alpha');
        expect(find.bySemanticsLabel(_expandAll), findsOneWidget);
        await _tap(tester, 'Expand row Beta');
        expect(find.bySemanticsLabel(_expandAll), findsNothing);
        _state(tester).calls.clear();

        await _tap(tester, _collapseAll);
        expect(_state(tester).calls, <Set<Object>>[<Object>{}]);
        expect(find.bySemanticsLabel(_expandAll), findsOneWidget);
      });

      testWidgets('closing one row lets one click expand all: $mode', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(_host(_Table(mode: mode)));
        await _tap(tester, _expandAll);
        expect(_state(tester).calls, <Set<Object>>[
          <Object>{a, b},
        ]);
        await _tap(tester, 'Expand row Alpha');
        expect(find.bySemanticsLabel(_collapseAll), findsNothing);
        _state(tester).calls.clear();

        await _tap(tester, _expandAll);
        expect(_state(tester).calls, <Set<Object>>[
          <Object>{a, b},
        ]);
        expect(find.bySemanticsLabel(_collapseAll), findsOneWidget);
      });
    }

    testWidgets('a virtualized table expands rows that never mounted', (
      WidgetTester tester,
    ) async {
      final List<CarbonTableRow> rows = <CarbonTableRow>[
        for (int i = 0; i < 200; i++)
          CarbonTableRow(
            id: i,
            cells: <Widget>[Text('Record $i'), const Text('Ready')],
            expandedContent: Text('Details $i'),
          ),
      ];
      await tester.pumpWidget(
        _host(_Table(mode: _Mode.virtualizedSticky, rows: rows)),
      );
      expect(find.text('Record 199'), findsNothing);
      await _tap(tester, _expandAll);
      expect(_state(tester).expanded, <Object>{
        for (int i = 0; i < 200; i++) i,
      });
      await _tap(tester, _collapseAll);
      expect(_state(tester).expanded, isEmpty);
      expect(_state(tester).calls, hasLength(2));
    });

    testWidgets('absent and non-expandable IDs are ignored and retained', (
      WidgetTester tester,
    ) async {
      const Set<Object> initial = <Object>{'c', 'absent'};
      await tester.pumpWidget(_host(const _Table(initial: initial)));
      await _tap(tester, _expandAll);
      expect(_state(tester).expanded, <Object>{'a', 'b', 'c', 'absent'});
      await _tap(tester, _collapseAll);
      expect(_state(tester).expanded, initial);
      expect(initial, <Object>{'c', 'absent'});
    });

    testWidgets('a rejected proposal leaves the header unchanged', (
      WidgetTester tester,
    ) async {
      int calls = 0;
      await tester.pumpWidget(
        _host(
          CarbonDataTable(
            columns: _columns,
            rows: _rows,
            expandable: true,
            showExpandAll: true,
            expandedRowIds: const <Object>{},
            onExpansionChanged: (_) => calls++,
          ),
        ),
      );
      await _tap(tester, _expandAll);
      expect(calls, 1);
      expect(find.bySemanticsLabel(_expandAll), findsOneWidget);
    });
  });

  group('accessibility', () {
    testWidgets('the label and expanded state flip together', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(const _Table()));
      expect(
        tester.getSemantics(find.bySemanticsLabel(_expandAll)),
        isSemantics(
          label: _expandAll,
          isButton: true,
          isEnabled: true,
          isFocusable: true,
          hasExpandedState: true,
          isExpanded: false,
          hasTapAction: true,
        ),
      );
      tester.semantics.tap(find.semantics.byLabel(_expandAll));
      await tester.pumpAndSettle();
      expect(_state(tester).calls, hasLength(1));
      expect(
        tester.getSemantics(find.bySemanticsLabel(_collapseAll)),
        isSemantics(
          label: _collapseAll,
          isButton: true,
          hasExpandedState: true,
          isExpanded: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('labels are localizable', (WidgetTester tester) async {
      Widget table(Set<Object> expanded) => _host(
        CarbonDataTable(
          columns: _columns,
          rows: _rows,
          expandable: true,
          showExpandAll: true,
          expandAllLabel: 'Tout développer',
          collapseAllLabel: 'Tout réduire',
          expandedRowIds: expanded,
          onExpansionChanged: (_) {},
        ),
      );
      await tester.pumpWidget(table(<Object>{}));
      expect(find.bySemanticsLabel('Tout développer'), findsOneWidget);
      await tester.pumpWidget(table(<Object>{'a', 'b'}));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Tout réduire'), findsOneWidget);
    });

    for (final (String reason, List<CarbonTableRow> rows, bool callback)
        in <(String, List<CarbonTableRow>, bool)>[
          ('without a callback', _rows, false),
          ('without expandable rows', <CarbonTableRow>[_rows.last], true),
          ('without rows', <CarbonTableRow>[], true),
        ]) {
      testWidgets('is disabled $reason', (WidgetTester tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _host(
            CarbonDataTable(
              columns: _columns,
              rows: rows,
              expandable: true,
              showExpandAll: true,
              expandedRowIds: const <Object>{'c'},
              onExpansionChanged: callback ? (_) => fail('disabled') : null,
            ),
          ),
        );
        await _tap(tester, _expandAll);
        expect(
          tester.getSemantics(find.bySemanticsLabel(_expandAll)),
          isSemantics(
            hasEnabledState: true,
            isEnabled: false,
            isExpanded: false,
            hasTapAction: false,
          ),
        );
        handle.dispose();
      });
    }

    for (final TextDirection direction in TextDirection.values) {
      testWidgets('reads the header toggle first in $direction', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _host(
            const _Table(selection: CarbonTableSelection.multi),
            direction: direction,
          ),
        );
        final List<String> labels = traversalLabels(tester)
            .where((String label) => label != 'Data table')
            .toList();
        expect(labels.take(5), <String>[
          _expandAll,
          'Select all rows',
          'Name',
          'Status',
          'Expand row Alpha',
        ]);
        handle.dispose();
      });

      testWidgets('meets the accessibility guidelines in $direction', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(_host(const _Table(), direction: direction));
        // The per-row chevrons keep a 24px target inside Carbon's expand cell
        // padding; the header toggle's own 48dp target is asserted below.
        // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/data-table/expandable/_data-table-expandable.scss
        await expectA11y(tester, tapTargets: false);
        expect(
          tester.getSemantics(find.bySemanticsLabel(_expandAll)).rect.size,
          const Size.square(48),
        );
        handle.dispose();
      });
    }

    testWidgets('Enter and Space activate once and keep focus', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFFFFFFFF),
          home: _host(const _Table()),
          pageRouteBuilder:
              <T>(RouteSettings settings, WidgetBuilder builder) =>
                  PageRouteBuilder<T>(
                    settings: settings,
                    pageBuilder: (BuildContext context, _, _) =>
                        builder(context),
                  ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final FocusNode? focus = FocusManager.instance.primaryFocus;
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_state(tester).calls, <Set<Object>>[
        <Object>{'a', 'b'},
      ]);
      expect(FocusManager.instance.primaryFocus, same(focus));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(_state(tester).calls, hasLength(2));
      expect(_state(tester).expanded, isEmpty);
      expect(FocusManager.instance.primaryFocus, same(focus));
    });
  });

  group('layout', () {
    for (final TextDirection direction in TextDirection.values) {
      for (final double scale in <double>[1, 1.3, 2]) {
        for (final CarbonTableSize size in CarbonTableSize.values) {
          testWidgets('aligns with the row chevrons $direction $scale $size', (
            WidgetTester tester,
          ) async {
            await tester.pumpWidget(
              _host(
                _Table(size: size),
                direction: direction,
                scale: scale,
              ),
            );
            expect(tester.takeException(), isNull);
            final Rect table = tester.getRect(find.byType(CarbonDataTable));
            final Finder chevrons = find.byType(AnimatedRotation);
            final Rect header = tester.getRect(chevrons.first);
            final Rect title = tester.getRect(find.text('Name'));
            expect(header.center.dy, moreOrLessEquals(title.center.dy));
            final double sign = direction == TextDirection.ltr ? 1 : -1;
            expect(
              tester.getCenter(chevrons.at(1)).dx,
              moreOrLessEquals(header.center.dx),
            );
            final double edge = direction == TextDirection.ltr
                ? table.left
                : table.right;
            expect((header.center.dx - edge) * sign, 24);
            await _tap(tester, _expandAll);
            expect(tester.takeException(), isNull);
            expect(find.bySemanticsLabel(_collapseAll), findsOneWidget);
          });
        }
      }
    }
  });

  testWidgets('expand-all header across themes', (WidgetTester tester) async {
    await expectThemeGoldens(
      tester,
      name: 'data_table_expand_all',
      containsText: true,
      size: const Size(560, 520),
      directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
      builder: (BuildContext context) => const Center(
        child: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _Table(),
              SizedBox(height: CarbonSpacing.spacing05),
              _Table(initial: <Object>{'a', 'b'}),
            ],
          ),
        ),
      ),
      afterPump: (WidgetTester tester) async {
        await tester.pumpAndSettle();
      },
    );
  });
}
