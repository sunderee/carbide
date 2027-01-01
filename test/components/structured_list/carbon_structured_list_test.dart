// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/specimens.dart';

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: CarbonTheme(
    data: CarbonThemeData.white,
    child: Center(child: SizedBox(width: 400, child: child)),
  ),
);

/// The bare host has no WidgetsApp shortcut map, so real Tab traversal is
/// wired up locally (same pattern as the ui_shell header tests).
Widget _tabTraversal(Widget child) => Shortcuts(
  shortcuts: const <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.tab): NextFocusIntent(),
  },
  child: Actions(
    actions: <Type, Action<Intent>>{NextFocusIntent: NextFocusAction()},
    child: FocusScope(autofocus: true, child: child),
  ),
);

List<CarbonStructuredListRow> _rows() => const <CarbonStructuredListRow>[
  CarbonStructuredListRow(
    cells: <Widget>[Text('Load balancer'), Text('Routine')],
  ),
  CarbonStructuredListRow(cells: <Widget>[Text('Database'), Text('Default')]),
  CarbonStructuredListRow(cells: <Widget>[Text('Cache'), Text('Routine')]),
];

void main() {
  final CarbonThemeData theme = CarbonThemeData.white;

  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('structure', () {
    testWidgets('renders headers and cells', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CarbonStructuredList(
            headers: const <String>['Name', 'Type'],
            rows: _rows(),
          ),
        ),
      );
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Load balancer'), findsOneWidget);
      expect(find.text('Database'), findsOneWidget);
      // The header uses the secondary label colour.
      expect(
        tester.widget<Text>(find.text('Name')).style!.color,
        theme.textSecondary,
      );
    });
  });

  group('selection', () {
    testWidgets('selecting a row reports its index and shows a checkmark', (
      WidgetTester tester,
    ) async {
      int? selected;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return CarbonStructuredList(
                headers: const <String>['Name', 'Type'],
                rows: _rows(),
                selectable: true,
                selectedIndex: selected,
                onSelected: (int i) => setState(() => selected = i),
              );
            },
          ),
        ),
      );
      expect(find.byType(CarbonIcon), findsNothing);
      await tester.tap(find.text('Database'));
      await tester.pump();
      expect(selected, 1);
      // A CheckmarkFilled marks the selected row.
      expect(
        tester
            .widgetList<CarbonIcon>(find.byType(CarbonIcon))
            .where((CarbonIcon i) => i.icon == CarbonIcons.checkmarkFilled)
            .length,
        1,
      );
    });

    testWidgets('non-selectable rows are not tappable radios', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonStructuredList(
            headers: const <String>['Name', 'Type'],
            rows: _rows(),
          ),
        ),
      );
      expect(find.byType(GestureDetector), findsNothing);
      handle.dispose();
    });
  });

  group('semantics', () {
    testWidgets('selectable rows are exclusive-group radios', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonStructuredList(
            headers: const <String>['Name', 'Type'],
            rows: _rows(),
            selectable: true,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp('Load balancer'))),
        isSemantics(isInMutuallyExclusiveGroup: true, isChecked: true),
      );
      handle.dispose();
    });
  });

  group('table semantics (#525)', () {
    Iterable<SemanticsNode> children(SemanticsNode node) => node
        .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)
        .where((child) => !child.isMergedIntoParent);

    Iterable<SemanticsNode> withRole(SemanticsNode node, SemanticsRole role) =>
        <SemanticsNode>[
          if (node.role == role) node,
          for (final SemanticsNode child in children(node))
            ...withRole(child, role),
        ];

    /// The roles of the cells in each row of the only table.
    List<List<SemanticsRole>> tableRoles(WidgetTester tester) {
      final SemanticsNode root = tester
          .binding
          .renderViews
          .single
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!;
      return <List<SemanticsRole>>[
        for (final SemanticsNode row in children(
          withRole(root, SemanticsRole.table).single,
        ))
          <SemanticsRole>[
            for (final SemanticsNode cell in children(row)) cell.role,
          ],
      ];
    }

    const List<SemanticsRole> headerRow = <SemanticsRole>[
      SemanticsRole.columnHeader,
      SemanticsRole.columnHeader,
    ];
    const List<SemanticsRole> bodyRow = <SemanticsRole>[
      SemanticsRole.cell,
      SemanticsRole.cell,
    ];

    testWidgets('headers are column headers of a table', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonStructuredList(
            headers: const <String>['Name', 'Type'],
            rows: _rows(),
          ),
        ),
      );
      expect(tableRoles(tester), <List<SemanticsRole>>[
        headerRow,
        bodyRow,
        bodyRow,
        bodyRow,
      ]);
      expect(
        tester.getSemantics(find.text('Name')),
        isSemantics(label: 'Name', role: SemanticsRole.columnHeader),
      );
      handle.dispose();
    });

    for (final TextDirection direction in TextDirection.values) {
      testWidgets('cells follow a nested ${direction.name} direction', (
        tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          Semantics(
            container: true,
            explicitChildNodes: true,
            textDirection: direction == TextDirection.ltr
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: Directionality(
              textDirection: direction,
              child: CarbonTheme(
                data: CarbonThemeData.white,
                child: CarbonStructuredList(
                  headers: const <String>['Name', 'Type'],
                  rows: _rows().take(1).toList(),
                ),
              ),
            ),
          ),
        );
        expect(traversalLabels(tester), <String>[
          'Name',
          'Type',
          'Load balancer',
          'Routine',
        ]);
        handle.dispose();
      });
    }

    testWidgets('a blank cell keeps its place in the row', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          const CarbonStructuredList(
            headers: <String>['Name', 'Type'],
            rows: <CarbonStructuredListRow>[
              CarbonStructuredListRow(
                cells: <Widget>[SizedBox.shrink(), Text('Routine')],
              ),
            ],
          ),
        ),
      );
      expect(tableRoles(tester), <List<SemanticsRole>>[headerRow, bodyRow]);
      handle.dispose();
    });

    testWidgets('a selectable row is one cell with a working radio', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<int> selected = <int>[];
      await tester.pumpWidget(
        _host(
          CarbonStructuredList(
            headers: const <String>['Name', 'Type'],
            rows: _rows(),
            selectable: true,
            onSelected: selected.add,
          ),
        ),
      );
      expect(tableRoles(tester), <List<SemanticsRole>>[
        headerRow,
        for (int i = 0; i < 3; i++) <SemanticsRole>[SemanticsRole.cell],
      ]);
      tester.semantics.tap(find.semantics.byLabel('Database\nDefault'));
      await tester.pump();
      expect(selected, <int>[1]);
      expect(
        tester.getSemantics(find.text('Database')),
        isSemantics(
          role: SemanticsRole.none,
          isInMutuallyExclusiveGroup: true,
          isChecked: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('a control in a cell keeps its own semantics', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      int presses = 0;
      await tester.pumpWidget(
        _host(
          CarbonStructuredList(
            headers: const <String>['Action'],
            rows: <CarbonStructuredListRow>[
              CarbonStructuredListRow(
                cells: <Widget>[
                  CarbonButton(label: 'Restart', onPressed: () => presses += 1),
                ],
              ),
            ],
          ),
        ),
      );
      final button = find.semantics.byLabel('Restart');
      expect(button, isSemantics(role: SemanticsRole.none, isButton: true));
      tester.semantics.tap(button);
      expect(presses, 1);
      handle.dispose();
    });
  });

  group('keyboard and hover', () {
    Widget selectableList(ValueChanged<int> onSelected) => _host(
      CarbonStructuredList(
        headers: const <String>['Name', 'Type'],
        rows: _rows(),
        selectable: true,
        selectedIndex: 0,
        onSelected: onSelected,
      ),
    );

    Color rowColor(WidgetTester tester, String cellText) {
      final BoxDecoration deco =
          tester
                  .widget<DecoratedBox>(
                    find
                        .ancestor(
                          of: find.text(cellText),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      return deco.color!;
    }

    testWidgets('Enter and Space select the focused row', (
      WidgetTester tester,
    ) async {
      final List<int> selected = <int>[];
      await tester.pumpWidget(selectableList(selected.add));
      // Focus the first row, Enter selects it.
      Focus.of(tester.element(find.text('Load balancer'))).requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(selected, <int>[0]);
      // Focus the second row, Space selects it too.
      Focus.of(tester.element(find.text('Database'))).requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(selected, <int>[0, 1]);
    });

    testWidgets('hovering a selectable row shows the hover layer', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(selectableList((_) {}));
      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();

      await gesture.moveTo(tester.getCenter(find.text('Database')));
      await tester.pump();
      expect(rowColor(tester, 'Database'), theme.layerHover01);

      await gesture.moveTo(Offset.zero);
      await tester.pump();
      expect(rowColor(tester, 'Database'), const Color(0x00000000));
    });

    testWidgets('rows built at runtime render their cells', (
      WidgetTester tester,
    ) async {
      final List<CarbonStructuredListRow> rows = <CarbonStructuredListRow>[
        for (int i = 0; i < 2; i++)
          CarbonStructuredListRow(cells: <Widget>[Text('Cell $i')]),
      ];
      await tester.pumpWidget(
        _host(
          CarbonStructuredList(headers: const <String>['Name'], rows: rows),
        ),
      );
      expect(find.text('Cell 0'), findsOneWidget);
      expect(find.text('Cell 1'), findsOneWidget);
    });
  });

  group('keyboard reachability (#231)', () {
    // Upstream: documentation/carbon-website/src/pages/components/
    // structured-list/accessibility.mdx defers to the WAI-ARIA table
    // pattern and IBM requirements 2.1.1 Keyboard, 2.4.3 Focus Order and
    // 2.4.7 Focus Visible; the react implementation
    // (documentation/carbon/packages/react/src/components/StructuredList/
    // StructuredList.tsx) defines no arrow-key handling — selectable rows
    // are sequential Tab stops activated with Enter/Space.

    testWidgets('rows are sequential Tab stops with a visible focus ring; '
        'Space selects the reached row', (WidgetTester tester) async {
      final List<int> selected = <int>[];
      await tester.pumpWidget(
        _host(
          _tabTraversal(
            CarbonStructuredList(
              headers: const <String>['Name', 'Type'],
              rows: _rows(),
              selectable: true,
              selectedIndex: 0,
              onSelected: selected.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      CarbonFocusRing ringOf(String cell) => tester.widget<CarbonFocusRing>(
        find
            .ancestor(
              of: find.text(cell),
              matching: find.byType(CarbonFocusRing),
            )
            .first,
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(ringOf('Load balancer').visible, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(ringOf('Database').visible, isTrue);
      expect(ringOf('Load balancer').visible, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(selected, <int>[1]);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(ringOf('Cache').visible, isTrue);
    });
  });

  group('condensed and flush (#521)', () {
    // Paddings from `_structured-list.scss` and its `_mixins.scss`, v11.123.0.
    Future<void> pumpList(
      WidgetTester tester, {
      bool condensed = false,
      bool flush = false,
      bool selectable = false,
      TextDirection direction = TextDirection.ltr,
    }) => tester.pumpWidget(
      Directionality(
        textDirection: direction,
        child: CarbonTheme(
          data: theme,
          child: Center(
            child: SizedBox(
              width: 400,
              child: CarbonStructuredList(
                condensed: condensed,
                flush: flush,
                selectable: selectable,
                selectedIndex: selectable ? 0 : null,
                headers: const <String>['Name', 'Type'],
                rows: _rows(),
              ),
            ),
          ),
        ),
      ),
    );

    Rect listRect(WidgetTester tester) =>
        tester.getRect(find.byType(CarbonStructuredList));

    double startOf(WidgetTester tester, String text) =>
        tester.getTopLeft(find.text(text)).dx - listRect(tester).left;

    double rowPitch(WidgetTester tester) =>
        tester.getTopLeft(find.text('Cache')).dy -
        tester.getTopLeft(find.text('Database')).dy;

    List<Rect> layoutOf(WidgetTester tester) => <Rect>[
      listRect(tester),
      for (final String text in <String>[
        'Name',
        'Type',
        'Load balancer',
        'Database',
        'Default',
        'Cache',
      ])
        tester.getRect(find.text(text)),
      for (final Element icon in find.byType(CarbonIcon).evaluate())
        tester.getRect(find.byWidget(icon.widget)),
    ];

    testWidgets('both default to false', (tester) async {
      const CarbonStructuredList list = CarbonStructuredList(
        headers: <String>[],
        rows: <CarbonStructuredListRow>[],
      );
      expect(list.condensed, isFalse);
      expect(list.flush, isFalse);

      await pumpList(tester);
      // 16px above and below an 18px line; the rule paints inside the row.
      expect(rowPitch(tester), 50);
      expect(startOf(tester, 'Load balancer'), 16);
      expect(startOf(tester, 'Default'), 200);
    });

    testWidgets('condensed pads cells by 8px', (tester) async {
      await pumpList(tester, condensed: true);
      // 8px above and below an 18px line; the rule paints inside the row.
      expect(rowPitch(tester), 34);
      // The first column keeps 16px; the second starts 8px into its half.
      for (final String text in <String>['Name', 'Load balancer']) {
        expect(startOf(tester, text), 16);
      }
      for (final String text in <String>['Type', 'Default']) {
        expect(startOf(tester, text), 208);
      }
    });

    testWidgets('flush starts the text at the list edge', (tester) async {
      await pumpList(tester);
      final double height = listRect(tester).height;
      await pumpList(tester, flush: true);
      for (final String text in <String>['Name', 'Load balancer']) {
        expect(startOf(tester, text), 0);
      }
      for (final String text in <String>['Type', 'Default']) {
        expect(startOf(tester, text), 200);
      }
      // Flush changes the horizontal padding only.
      expect(rowPitch(tester), 50);
      expect(listRect(tester).height, height);
    });

    testWidgets('flush keeps 16px at the end of each cell', (tester) async {
      await tester.pumpWidget(
        _host(
          const CarbonStructuredList(
            flush: true,
            headers: <String>['A', 'B'],
            rows: <CarbonStructuredListRow>[
              CarbonStructuredListRow(
                cells: <Widget>[
                  SizedBox(
                    key: Key('first'),
                    width: double.infinity,
                    height: 1,
                  ),
                  SizedBox(key: Key('last'), width: double.infinity, height: 1),
                ],
              ),
            ],
          ),
        ),
      );
      final double left = listRect(tester).left;
      expect(
        tester.getRect(find.byKey(const Key('first'))).right - left,
        200 - 16,
      );
      expect(
        tester.getRect(find.byKey(const Key('last'))).right - left,
        400 - 16,
      );
    });

    testWidgets('condensed and flush combine', (tester) async {
      await pumpList(tester, condensed: true, flush: true);
      expect(rowPitch(tester), 34);
      expect(startOf(tester, 'Load balancer'), 0);
      expect(startOf(tester, 'Default'), 200);
    });

    for (final bool condensed in <bool>[false, true]) {
      testWidgets('flush has no effect on a selectable list, '
          'condensed: $condensed', (tester) async {
        await pumpList(tester, selectable: true, condensed: condensed);
        final List<Rect> expected = layoutOf(tester);
        await pumpList(
          tester,
          selectable: true,
          condensed: condensed,
          flush: true,
        );
        expect(layoutOf(tester), expected);
        expect(startOf(tester, 'Load balancer'), 16);
      });
    }

    testWidgets('condensed applies to a selectable list', (tester) async {
      await pumpList(tester, selectable: true, condensed: true);
      expect(rowPitch(tester), 34);
      expect(startOf(tester, 'Load balancer'), 16);
      // 24px for the checkmark and 8px of end padding leave 184px a column.
      expect(startOf(tester, 'Default'), 184 + 8);
    });

    testWidgets('paddings mirror in RTL', (tester) async {
      double rightInset(String text) =>
          listRect(tester).right - tester.getTopRight(find.text(text)).dx;

      await pumpList(tester, condensed: true, direction: TextDirection.rtl);
      expect(rightInset('Load balancer'), 16);
      expect(rightInset('Default'), 208);

      await pumpList(tester, flush: true, direction: TextDirection.rtl);
      expect(rightInset('Load balancer'), 0);
      expect(rightInset('Default'), 200);
    });

    testWidgets('condensed selectable rows stay labelled and tappable', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<int> selected = <int>[];
      await tester.pumpWidget(
        _host(
          CarbonStructuredList(
            condensed: true,
            selectable: true,
            selectedIndex: 0,
            onSelected: selected.add,
            headers: const <String>['Name', 'Type'],
            rows: _rows(),
          ),
        ),
      );
      // Condensed rows are 8px + one text line + 8px, below 48px by design.
      // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/structured-list/_structured-list.scss
      await expectA11y(tester, tapTargets: false);
      await tester.tap(find.text('Database'));
      expect(selected, <int>[1]);
      handle.dispose();
    });

    testWidgets('switching the treatment keeps the state of the cells', (
      tester,
    ) async {
      Future<State> pumpCell({bool condensed = false, bool flush = false}) =>
          tester
              .pumpWidget(
                _host(
                  CarbonStructuredList(
                    condensed: condensed,
                    flush: flush,
                    headers: const <String>['Name'],
                    rows: <CarbonStructuredListRow>[
                      CarbonStructuredListRow(
                        cells: <Widget>[
                          StatefulBuilder(
                            builder: (_, _) => const Text('Cell'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              )
              .then((_) => tester.state(find.byType(StatefulBuilder)));

      final State initial = await pumpCell();
      expect(await pumpCell(condensed: true), same(initial));
      expect(await pumpCell(flush: true), same(initial));
    });
  });

  group('accessibility guidelines (#226)', () {
    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonStructuredList(
            headers: const <String>['Name', 'Type'],
            rows: _rows(),
            selectable: true,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
        ),
      );
      // Selectable rows span the list width at ≥50px (16px vertical cell
      // padding around the body line, `_structured-list.scss`), and each
      // row merges its cell text into one labelled radio node.
      await expectA11y(tester);
      handle.dispose();
    });
  });

  group('goldens', () {
    testWidgets('selectable structured list across themes', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'structured_list',
        containsText: true,
        size: const Size(420, 240),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => Center(
          child: SizedBox(
            width: 380,
            child: CarbonStructuredList(
              headers: const <String>['Name', 'Type'],
              rows: _rows(),
              selectable: true,
              selectedIndex: 1,
              onSelected: (_) {},
            ),
          ),
        ),
      );
    });
  });

  group('condensed and flush goldens', () {
    CarbonStructuredList list({
      bool condensed = false,
      bool flush = false,
      bool selectable = false,
    }) => CarbonStructuredList(
      condensed: condensed,
      flush: flush,
      selectable: selectable,
      selectedIndex: selectable ? 1 : null,
      headers: const <String>['Name', 'Type'],
      rows: _rows(),
    );

    final Map<String, List<Widget>> scenes = <String, List<Widget>>{
      'structured_list_condensed': <Widget>[
        list(condensed: true),
        list(condensed: true, selectable: true),
      ],
      'structured_list_flush': <Widget>[
        list(flush: true),
        list(condensed: true, flush: true),
      ],
    };
    for (final MapEntry<String, List<Widget>> scene in scenes.entries) {
      testWidgets('${scene.key} across themes', (tester) async {
        await expectThemeGoldens(
          tester,
          name: scene.key,
          containsText: true,
          size: const Size(420, 400),
          directions: TextDirection.values.toSet(),
          builder: (_) => Center(
            child: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 24,
                children: scene.value,
              ),
            ),
          ),
        );
      });
    }
  });

  group('reading order', () {
    for (final TextDirection direction in TextDirection.values) {
      testWidgets(
        'selectable rows read as one label each, in order, ${direction.name}',
        (tester) async {
          final SemanticsHandle handle = tester.ensureSemantics();
          await tester.pumpWidget(
            carbideSpecimenHost(
              direction: direction,
              child: SizedBox(
                width: 400,
                child: CarbonStructuredList(
                  headers: const <String>['Name', 'Type'],
                  selectable: true,
                  selectedIndex: 0,
                  onSelected: (_) {},
                  rows: const <CarbonStructuredListRow>[
                    CarbonStructuredListRow(
                      cells: <Widget>[Text('Load'), Text('Routine')],
                    ),
                    CarbonStructuredListRow(
                      cells: <Widget>[Text('Save'), Text('Urgent')],
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(traversalLabels(tester), <String>[
            'Name',
            'Type',
            'Load\nRoutine',
            'Save\nUrgent',
          ]);
          handle.dispose();
        },
      );

      testWidgets('headers precede the cells, ${direction.name}', (
        tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          carbideSpecimenHost(
            direction: direction,
            child: const SizedBox(
              width: 400,
              child: CarbonStructuredList(
                headers: <String>['Name', 'Type'],
                rows: <CarbonStructuredListRow>[
                  CarbonStructuredListRow(
                    cells: <Widget>[Text('Load'), Text('Routine')],
                  ),
                  CarbonStructuredListRow(
                    cells: <Widget>[Text('Save'), Text('Urgent')],
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(traversalLabels(tester), <String>[
          'Name',
          'Type',
          'Load',
          'Routine',
          'Save',
          'Urgent',
        ]);
        handle.dispose();
      });
    }
  });
}
