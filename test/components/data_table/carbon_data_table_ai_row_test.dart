// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

// Row AI labels: react/src/components/DataTable/TableDecoratorRow.tsx,
// TableExpandRow.tsx and `ai-table-gradient` in _ai-gradient.scss.

import 'dart:ui' show PointerDeviceKind, SemanticsRole, Tristate;

import 'package:carbide/carbide.dart';
import 'package:carbide/src/components/ai_label/carbon_ai_label.dart'
    show CarbonAILabelTableRow;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';

const List<CarbonTableColumn> _columns = <CarbonTableColumn>[
  CarbonTableColumn(title: 'Name'),
  CarbonTableColumn(title: 'Status'),
];

CarbonTableRow _row(String name, {bool ai = false, Widget? status}) =>
    CarbonTableRow(
      id: name,
      label: name,
      cells: <Widget>[Text(name), status ?? const Text('Ready')],
      expandedContent: Text('$name details'),
      aiLabel: ai
          ? CarbonAILabel(
              label: 'Show information for $name',
              align: CarbonPopoverAlignment.bottomStart,
              content: Text('$name was generated'),
            )
          : null,
    );

/// Beta and Gamma are AI-generated.
List<CarbonTableRow> _rows() => <CarbonTableRow>[
  _row('Alpha'),
  _row('Beta', ai: true),
  _row('Gamma', ai: true),
];

// Web unit tests use wide placeholder glyphs; native browser tests load Plex.
const double _width = kIsWeb ? 720 : 520;

class _Table extends StatefulWidget {
  const _Table({
    super.key,
    required this.rows,
    this.selection = CarbonTableSelection.multi,
    this.expandable = true,
    this.size = CarbonTableSize.lg,
    this.zebra = false,
    this.sticky = false,
    this.virtualized = false,
    this.showColumn = false,
    this.selected = const <Object>{},
    this.expanded = const <Object>{},
  });

  final List<CarbonTableRow> rows;
  final CarbonTableSelection selection;
  final bool expandable;
  final CarbonTableSize size;
  final bool zebra;
  final bool sticky;
  final bool virtualized;
  final bool showColumn;
  final Set<Object> selected;
  final Set<Object> expanded;

  @override
  State<_Table> createState() => _TableState();
}

class _TableState extends State<_Table> {
  late Set<Object> selected = widget.selected;
  late Set<Object> expanded = widget.expanded;

  @override
  Widget build(BuildContext context) => CarbonDataTable(
    columns: _columns,
    rows: widget.rows,
    size: widget.size,
    zebra: widget.zebra,
    stickyHeader: widget.sticky,
    virtualized: widget.virtualized,
    showAiLabelColumn: widget.showColumn,
    selection: widget.selection,
    selectedRowIds: selected,
    onSelectedRowIdsChanged: (Set<Object> ids) =>
        setState(() => selected = ids),
    expandable: widget.expandable,
    expandedRowIds: expanded,
    onExpansionChanged: (Set<Object> ids) => setState(() => expanded = ids),
  );
}

/// A table-cell control with its own state.
class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  @override
  Widget build(BuildContext context) => const Text('Counter');
}

Widget _host(
  Widget child, {
  CarbonThemeData? theme,
  TextDirection direction = TextDirection.ltr,
  double scale = 1,
  double width = _width,
}) => WidgetsApp(
  color: const Color(0xFFFFFFFF),
  builder: (_, _) => Directionality(
    textDirection: direction,
    child: MediaQuery(
      data: MediaQueryData(
        textScaler: TextScaler.linear(scale),
        disableAnimations: true,
      ),
      child: CarbonTheme(
        data: theme ?? CarbonThemeData.white,
        child: Overlay.wrap(
          child: Center(
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    ),
  ),
);

Finder _aiButton(String name) =>
    find.bySemanticsLabel('AI Show information for $name');

BoxDecoration _fill(WidgetTester tester, String cell) =>
    tester
            .widget<AnimatedContainer>(
              find
                  .ancestor(
                    of: find.text(cell),
                    matching: find.byType(AnimatedContainer),
                  )
                  .first,
            )
            .decoration!
        as BoxDecoration;

void _expectAura(
  Gradient? gradient, {
  required Color start,
  required Color end,
  required Color base,
  required double midpoint,
}) {
  final LinearGradient aura = gradient! as LinearGradient;
  expect(aura.begin, AlignmentDirectional.centerStart);
  expect(aura.end, AlignmentDirectional.centerEnd);
  expect(aura.colors.first, Color.alphaBlend(start, base));
  expect(aura.colors.last, Color.alphaBlend(end, base));
  expect(aura.stops, <double>[0, midpoint, 0.5]);
}

void main() {
  group('label', () {
    test('a row label copies every field except size and inline', () {
      final FocusNode focus = FocusNode();
      addTearDown(focus.dispose);
      const Widget content = Text('content');
      final List<Widget> actions = <Widget>[const Text('action')];
      void onRevert() {}
      final CarbonAILabel label = CarbonAILabel(
        key: const ValueKey<String>('label'),
        content: content,
        actions: actions,
        aiText: 'KI',
        textLabel: 'text',
        inline: true,
        size: CarbonAILabelSize.xl,
        align: CarbonPopoverAlignment.topStart,
        autoAlign: false,
        label: 'label',
        revertActive: true,
        onRevert: onRevert,
        revertLabel: 'revert',
        defaultOpen: true,
        focusNode: focus,
      ).forTableRow();
      expect(label.size, CarbonAILabelSize.mini);
      expect(label.inline, isFalse);
      expect(label.key, const ValueKey<String>('label'));
      expect(label.content, same(content));
      expect(label.actions, same(actions));
      expect(label.aiText, 'KI');
      expect(label.textLabel, 'text');
      expect(label.align, CarbonPopoverAlignment.topStart);
      expect(label.autoAlign, isFalse);
      expect(label.label, 'label');
      expect(label.revertActive, isTrue);
      expect(label.onRevert, onRevert);
      expect(label.revertLabel, 'revert');
      expect(label.defaultOpen, isTrue);
      expect(label.focusNode, same(focus));
    });

    testWidgets('the revert button fits the column at every size', (
      WidgetTester tester,
    ) async {
      for (final CarbonTableSize size in CarbonTableSize.values) {
        await tester.pumpWidget(
          _host(
            _Table(
              size: size,
              rows: <CarbonTableRow>[
                CarbonTableRow(
                  id: 'a',
                  cells: const <Widget>[Text('Alpha'), Text('Ready')],
                  aiLabel: CarbonAILabel(revertActive: true, onRevert: () {}),
                ),
              ],
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final Rect button = tester.getRect(
          find.descendant(
            of: find.byType(CarbonAILabel),
            matching: find.byType(CarbonButton),
          ),
        );
        final double left = tester.getRect(find.byType(CarbonDataTable)).left;
        expect(button.left - left, 8);
        expect(button.right - left, 40);
      }
    });
  });

  group('layout', () {
    for (final TextDirection direction in TextDirection.values) {
      for (final double scale in <double>[1, 1.3, 2, if (!kIsWeb) 3]) {
        testWidgets('leads the row at every size $direction $scale', (
          WidgetTester tester,
        ) async {
          for (final CarbonTableSize size in CarbonTableSize.values) {
            await tester.pumpWidget(
              _host(
                _Table(rows: _rows(), size: size),
                direction: direction,
                scale: scale,
                // The batch-actions bar needs more room at 3x.
                width: 760,
              ),
            );
            expect(tester.takeException(), isNull);
            final Rect table = tester.getRect(find.byType(CarbonDataTable));
            double inset(double x) => direction == TextDirection.ltr
                ? x - table.left
                : table.right - x;
            final Rect box = tester.getRect(
              find.descendant(
                of: find.byType(CarbonAILabel).first,
                matching: find.byType(AnimatedContainer),
              ),
            );
            if (scale == 1) {
              // padding-inline-start: $spacing-05, then the 16px label.
              // Chrome's placeholder glyphs widen the box around its center.
              if (!kIsWeb) expect(box.size, const Size.square(16));
              expect(inset(box.center.dx), 24);
            }
            final double label = inset(box.center.dx);
            final double chevron = inset(
              tester.getCenter(find.bySemanticsLabel('Expand row Beta')).dx,
            );
            final double selector = inset(
              tester.getCenter(find.bySemanticsLabel('Select row Beta')).dx,
            );
            expect(label, lessThan(chevron));
            expect(chevron, lessThan(selector));
            // Unlabelled rows and the header keep the same columns.
            expect(
              inset(
                tester.getCenter(find.bySemanticsLabel('Select row Alpha')).dx,
              ),
              selector,
            );
            expect(
              inset(
                tester.getCenter(find.bySemanticsLabel('Select all rows')).dx,
              ),
              selector,
            );
          }
        });
      }
    }

    testWidgets('the column shows only when needed or requested', (
      WidgetTester tester,
    ) async {
      double selector() =>
          tester.getCenter(find.bySemanticsLabel('Select row Alpha')).dx;
      Future<double> pump(List<CarbonTableRow> rows, bool showColumn) async {
        await tester.pumpWidget(
          _host(_Table(rows: rows, showColumn: showColumn)),
        );
        return selector();
      }

      final List<CarbonTableRow> plain = <CarbonTableRow>[_row('Alpha')];
      final double without = await pump(plain, false);
      expect(await pump(_rows(), false), without + 40);
      expect(await pump(plain, true), without + 40);
      expect(find.byType(CarbonAILabel), findsNothing);
    });

    testWidgets('works with only a label column', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          _Table(
            rows: _rows(),
            selection: CarbonTableSelection.none,
            expandable: false,
          ),
        ),
      );
      final double left = tester.getRect(find.byType(CarbonDataTable)).left;
      expect(find.byType(CarbonAILabel), findsNWidgets(2));
      for (final String text in <String>['Name', 'Alpha', 'Beta']) {
        expect(tester.getRect(find.text(text)).left - left, 40 + 16);
      }
    });
  });

  group('stable identity', () {
    testWidgets('focus and cell state survive a label coming and going', (
      WidgetTester tester,
    ) async {
      Widget table({required bool ai}) => _host(
        _Table(
          rows: <CarbonTableRow>[
            _row('Alpha', ai: ai, status: const _Counter()),
          ],
        ),
      );
      await tester.pumpWidget(table(ai: false));
      final State cell = tester.state(find.byType(_Counter));
      await tester.tap(find.bySemanticsLabel('Select row Alpha'));
      await tester.pump();
      final FocusNode? focus = FocusManager.instance.primaryFocus;
      for (final bool ai in <bool>[true, false]) {
        await tester.pumpWidget(table(ai: ai));
        await tester.pump();
        expect(FocusManager.instance.primaryFocus, same(focus));
        expect(tester.state(find.byType(_Counter)), same(cell));
        expect(
          tester.getSemantics(find.bySemanticsLabel('Select row Alpha')),
          isSemantics(isChecked: true, isFocused: true),
        );
      }
    });

    for (final (bool sticky, bool virtualized) in <(bool, bool)>[
      (false, false),
      (true, false),
      (false, true),
      (true, true),
    ]) {
      testWidgets('an open callout follows its record, sticky=$sticky '
          'virtualized=$virtualized', (WidgetTester tester) async {
        Widget table(List<CarbonTableRow> rows) =>
            _host(_Table(rows: rows, sticky: sticky, virtualized: virtualized));
        await tester.pumpWidget(table(_rows()));
        await tester.tap(_aiButton('Beta'));
        await tester.pumpAndSettle();
        expect(find.text('Beta was generated'), findsOneWidget);
        final double before = tester.getCenter(_aiButton('Beta')).dy;
        await tester.pumpWidget(
          table(<CarbonTableRow>[
            _row('Beta', ai: true),
            _row('Gamma', ai: true),
            _row('Alpha'),
          ]),
        );
        await tester.pumpAndSettle();
        expect(tester.getCenter(_aiButton('Beta')).dy, before - 49);
        expect(find.text('Beta was generated'), findsOneWidget);
        expect(find.text('Gamma was generated'), findsNothing);
      });
    }
  });

  group('surface (ai-table-gradient)', () {
    for (final CarbonThemeVariant variant in CarbonThemeVariant.values) {
      testWidgets('rest, hover and selected fills on ${variant.label}', (
        WidgetTester tester,
      ) async {
        final CarbonThemeData theme = variant.theme;
        await tester.pumpWidget(
          _host(_Table(rows: _rows(), zebra: true), theme: theme),
        );
        expect(_fill(tester, 'Alpha').gradient, isNull);
        expect(_fill(tester, 'Alpha').color, theme.layer01);
        // Beta is an even row: the aura replaces the zebra tint.
        void expectRest() => _expectAura(
          _fill(tester, 'Beta').gradient,
          start: theme.aiAuraStartSm,
          end: theme.aiAuraEnd,
          base: theme.layer01,
          midpoint: 0.25,
        );
        void expectHover() => _expectAura(
          _fill(tester, 'Beta').gradient,
          start: theme.aiAuraHoverStart,
          end: theme.aiAuraHoverEnd,
          base: theme.aiAuraHoverBackground,
          midpoint: 0.15,
        );
        expectRest();
        final AnimatedContainer row = tester.widget(
          find
              .ancestor(
                of: find.text('Beta'),
                matching: find.byType(AnimatedContainer),
              )
              .first,
        );
        expect(
          (row.foregroundDecoration! as BoxDecoration).border,
          BorderDirectional(start: BorderSide(color: theme.aiBorderStrong)),
        );

        final TestGesture mouse = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(find.text('Beta')));
        await tester.pumpAndSettle();
        expectHover();
        await tester.tap(find.bySemanticsLabel('Select row Beta'));
        await tester.pumpAndSettle();
        // A hovered row keeps the hover aura when selected.
        expectHover();
        await mouse.moveTo(Offset.zero);
        await tester.pumpAndSettle();
        _expectAura(
          _fill(tester, 'Beta').gradient,
          start: theme.aiAuraStartSm,
          end: theme.aiAuraEnd,
          base: theme.layerSelected01,
          midpoint: 0.25,
        );
      });
    }

    testWidgets('the expanded detail continues the aura at row width', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(_Table(rows: _rows(), expanded: const <Object>{'Beta'})),
      );
      await tester.pumpAndSettle();
      final Finder detail = find
          .ancestor(
            of: find.text('Beta details'),
            matching: find.byType(DecoratedBox),
          )
          .first;
      expect(tester.getSize(detail).width, _width);
      final BoxDecoration decoration =
          tester.widget<DecoratedBox>(detail).decoration as BoxDecoration;
      expect(decoration.gradient, _fill(tester, 'Beta').gradient);
    });
  });

  group('accessibility', () {
    for (final TextDirection direction in TextDirection.values) {
      testWidgets('reads the label before the row controls in $direction', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _host(_Table(rows: _rows()), direction: direction),
        );
        expect(
          traversalLabels(tester)
              .where((String label) => label != 'Data table')
              .take(12),
          <String>[
            'Select all rows',
            'Name',
            'Status',
            'Expand row Alpha',
            'Select row Alpha',
            'Alpha',
            'Ready',
            'AI Show information for Beta',
            'Expand row Beta',
            'Select row Beta',
            'Beta',
            'Ready',
          ],
        );
      });
    }

    testWidgets('unlabelled rows keep a blank cell for the column', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(_Table(rows: _rows())));
      int cells(String name) {
        SemanticsNode node = tester.getSemantics(
          find.bySemanticsLabel('Select row $name'),
        );
        while (node.role != SemanticsRole.row) {
          node = node.parent!;
        }
        return node.childrenCount;
      }

      // AI label, expand, select, Name and Status.
      expect(cells('Alpha'), 5);
      expect(cells('Beta'), 5);
    });

    testWidgets('targets follow the documented size policy', (
      WidgetTester tester,
    ) async {
      for (final CarbonTableSize size in CarbonTableSize.values) {
        await tester.pumpWidget(_host(_Table(rows: _rows(), size: size)));
        for (final String label in <String>[
          'Select all rows',
          'Select row Beta',
        ]) {
          expect(
            tester.getSemantics(find.bySemanticsLabel(label)).rect.size,
            Size(48, size.height),
          );
        }
        for (final Finder control in <Finder>[
          _aiButton('Beta'),
          find.bySemanticsLabel('Expand row Beta'),
        ]) {
          expect(tester.getSemantics(control).rect.size, const Size.square(24));
        }
        // Carbon gives mini AI labels a 24px target at every row height.
        // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/slug/_slug.scss
        await expectA11y(tester, tapTargets: false);
      }
    });

    testWidgets('Tab visits label, chevron and checkbox; keys activate them', (
      WidgetTester tester,
    ) async {
      final GlobalKey<_TableState> key = GlobalKey<_TableState>();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFFFFFFFF),
          home: CarbonTheme(
            data: CarbonThemeData.white,
            child: Center(
              child: SizedBox(
                width: _width,
                child: _Table(
                  key: key,
                  rows: <CarbonTableRow>[_row('Beta', ai: true)],
                ),
              ),
            ),
          ),
          pageRouteBuilder:
              <T>(RouteSettings settings, WidgetBuilder builder) =>
                  PageRouteBuilder<T>(
                    settings: settings,
                    pageBuilder: (BuildContext context, _, _) =>
                        builder(context),
                  ),
        ),
      );
      Future<void> press(LogicalKeyboardKey logicalKey) async {
        await tester.sendKeyEvent(logicalKey);
        await tester.pumpAndSettle();
      }

      // Past the header controls to the row's label.
      bool labelFocused() =>
          tester.getSemantics(_aiButton('Beta')).flagsCollection.isFocused ==
          Tristate.isTrue;
      for (int i = 0; i < 4 && !labelFocused(); i++) {
        await press(LogicalKeyboardKey.tab);
      }
      await press(LogicalKeyboardKey.enter);
      expect(find.text('Beta was generated'), findsOneWidget);
      expect(key.currentState!.selected, isEmpty);
      await press(LogicalKeyboardKey.escape);
      expect(find.text('Beta was generated'), findsNothing);
      await press(LogicalKeyboardKey.tab);
      await press(LogicalKeyboardKey.enter);
      expect(key.currentState!.expanded, <Object>{'Beta'});
      await press(LogicalKeyboardKey.tab);
      await press(LogicalKeyboardKey.space);
      expect(key.currentState!.selected, <Object>{'Beta'});
      expect(key.currentState!.expanded, <Object>{'Beta'});
    });
  });

  group('goldens', () {
    testWidgets('rows across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'data_table_ai_rows',
        containsText: true,
        size: const Size(_width + 40, 420),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => Center(
          child: SizedBox(
            width: _width,
            // Rest, selected, and expanded AI rows beside a plain row.
            child: _Table(
              rows: <CarbonTableRow>[..._rows(), _row('Delta', ai: true)],
              selected: const <Object>{'Gamma'},
              expanded: const <Object>{'Delta'},
            ),
          ),
        ),
        afterPump: (WidgetTester tester) async {
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('hovered row across themes', (WidgetTester tester) async {
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: Offset.zero);
      await expectThemeGoldens(
        tester,
        name: 'data_table_ai_row_hover',
        containsText: true,
        size: const Size(_width + 40, 200),
        builder: (BuildContext context) => Center(
          child: SizedBox(
            width: _width,
            child: _Table(
              rows: _rows().take(2).toList(),
              size: CarbonTableSize.sm,
              selection: CarbonTableSelection.single,
            ),
          ),
        ),
        afterPump: (WidgetTester tester) async {
          await mouse.moveTo(Offset.zero);
          await tester.pump();
          await mouse.moveTo(tester.getCenter(find.text('Beta')));
          await tester.pumpAndSettle();
        },
      );
    });
  });
}
