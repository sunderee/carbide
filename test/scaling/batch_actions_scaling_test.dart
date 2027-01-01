// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// The data table batch-actions bar wraps its buttons below the selected count
// when they do not fit beside it (#529). Policy in docs/text-scaling.md.

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/legibility.dart';
import '../support/narrow_specimens.dart';
import '../support/specimens.dart';

const String _summary = '1 item selected';

Future<void> _pump(
  WidgetTester tester, {
  required double width,
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
  List<String> actions = const <String>[],
  Set<int> initialSelection = const <int>{0},
  ValueChanged<String>? onAction,
}) async {
  final Size viewport = Size(width, 1000);
  await tester.binding.setSurfaceSize(viewport);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  Set<int> selected = initialSelection;
  await tester.pumpWidget(
    carbideSpecimenHost(
      scale: scale,
      direction: direction,
      size: viewport,
      child: StatefulBuilder(
        builder: (_, StateSetter setState) => CarbonDataTable(
          selection: CarbonTableSelection.multi,
          selectedRows: selected,
          onSelectionChanged: (Set<int> next) =>
              setState(() => selected = next),
          batchActions: <CarbonTableBatchAction>[
            for (final String label in actions)
              CarbonTableBatchAction(
                label: label,
                onPressed: () => onAction?.call(label),
              ),
          ],
          columns: const <CarbonTableColumn>[CarbonTableColumn(title: 'Name')],
          rows: const <CarbonTableRow>[
            CarbonTableRow(cells: <Widget>[Text('Ada')]),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _button(String label) => find.widgetWithText(CarbonButton, label);

/// The distance from the start edge of the table to the start edge of [finder].
double _startInset(WidgetTester tester, Finder finder) {
  final Rect table = tester.getRect(find.byType(CarbonDataTable));
  final Rect rect = tester.getRect(finder);
  return Directionality.of(tester.element(finder)) == TextDirection.ltr
      ? rect.left - table.left
      : table.right - rect.right;
}

double _headerBandHeight(WidgetTester tester) => tester
    .getSize(
      find
          .ancestor(
            of: find.byType(AnimatedSlide),
            matching: find.byType(ClipRect),
          )
          .first,
    )
    .height;

void main() {
  for (final TextDirection direction in TextDirection.values) {
    for (final double scale in <double>[1, 1.3, 2, 3]) {
      testWidgets('every action is whole and works at 320px, '
          '${scale}x $direction', (WidgetTester tester) async {
        const List<String> actions = <String>['Delete', 'Download', 'Save'];
        final List<String> pressed = <String>[];
        await _pump(
          tester,
          width: narrowViewportWidth,
          scale: scale,
          direction: direction,
          actions: actions,
          onAction: pressed.add,
        );

        expect(tester.takeException(), isNull);
        expectNoClippedTextAtScale(tester, scale);
        expectNoTextCutOffAtWidth(
          tester,
          const Size(narrowViewportWidth, 1000),
        );
        final double summaryBottom = tester.getRect(find.text(_summary)).bottom;
        for (final String label in <String>[...actions, 'Cancel']) {
          expect(
            tester.getRect(_button(label)).top,
            greaterThanOrEqualTo(summaryBottom),
          );
        }
        // The first button's label continues the summary's text edge.
        expect(
          _startInset(tester, find.text('Delete')),
          moreOrLessEquals(_startInset(tester, find.text(_summary))),
        );

        for (final String label in actions) {
          await tester.tap(_button(label));
        }
        expect(pressed, actions);
        await tester.tap(_button('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text(_summary), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the bar stays on one 48px line where it fits $direction', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        width: 800,
        direction: direction,
        actions: const <String>['Delete'],
      );

      expect(_headerBandHeight(tester), 48);
      final Rect cancel = tester.getRect(_button('Cancel'));
      expect(tester.getCenter(find.text(_summary)).dy, cancel.center.dy);
      expect(tester.getCenter(_button('Delete')).dy, cancel.center.dy);
      expect(_startInset(tester, find.text(_summary)), 16);
      expect(_startInset(tester, _button('Cancel')) + cancel.width, 800);
    });
  }

  testWidgets('only a visible bar makes room for wrapped buttons', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      width: narrowViewportWidth,
      actions: const <String>['Delete', 'Download', 'Save'],
      initialSelection: const <int>{},
    );
    expect(_headerBandHeight(tester), 48);

    await tester.tap(find.bySemanticsLabel('Select row 1'));
    await tester.pumpAndSettle();
    expect(_headerBandHeight(tester), greaterThan(48));

    await tester.tap(_button('Cancel'));
    await tester.pumpAndSettle();
    expect(_headerBandHeight(tester), 48);
  });
}
