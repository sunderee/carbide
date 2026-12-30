// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of the Carbide gallery and is licensed under the
// Apache License, Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:carbide_gallery/src/catalog.dart';
import 'package:carbide_gallery/src/registry.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('progress demo responds to AT and both orientation controls', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(_host('progress-indicator'));
      final SemanticsNode confirm = tester.getSemantics(
        find.bySemanticsLabel('Confirm with a deliberately long name'),
      );
      tester.binding.platformDispatcher.onSemanticsActionEvent!(
        SemanticsActionEvent(
          type: SemanticsAction.tap,
          viewId: tester.view.viewId,
          nodeId: confirm.id,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CarbonProgressIndicator>(
              find.byType(CarbonProgressIndicator),
            )
            .currentIndex,
        2,
      );
      await tester.ensureVisible(_toggle('Vertical'));
      await tester.tap(_toggle('Vertical'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CarbonProgressIndicator>(
              find.byType(CarbonProgressIndicator),
            )
            .vertical,
        isTrue,
      );
      await tester.ensureVisible(_toggle('Interactive'));
      await tester.tap(_toggle('Interactive'));
      await tester.pumpAndSettle();
      expect(
        tester
            .getSemantics(
              find.bySemanticsLabel('Confirm with a deliberately long name'),
            )
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isFalse,
      );
      // Regression for #440: the toggles above scroll the page, which used
      // to leave `Account` above the viewport so the tap hit nothing and the
      // assertion passed vacuously.
      await tester.ensureVisible(find.text('Account'));
      await tester.pumpAndSettle();
      _expectTappable(tester, find.text('Account'));
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      expect(_progress(tester).currentIndex, 2);
      // Positive control: the same tap activates the step once Interactive
      // is back on, so the assertion above fails if the step still reacted.
      await tester.ensureVisible(_toggle('Interactive'));
      await tester.tap(_toggle('Interactive'));
      await tester.pumpAndSettle();
      expect(_progress(tester).interactive, isTrue);
      await tester.ensureVisible(find.text('Account'));
      await tester.pumpAndSettle();
      _expectTappable(tester, find.text('Account'));
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      expect(_progress(tester).currentIndex, 0);
      // #457: the current step stays focusable and selected, but it has no
      // tap action and keeps the basic cursor, so the tap below cannot
      // reach `onStepSelected`.
      expect(
        tester.getSemantics(find.bySemanticsLabel('Account')),
        isSemantics(
          value: 'Current',
          isSelected: true,
          isFocusable: true,
          hasTapAction: false,
        ),
      );
      _expectTappable(tester, find.text('Account'));
      expect(
        await _cursorAt(tester, find.text('Account')),
        SystemMouseCursors.basic,
      );
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      expect(_progress(tester).currentIndex, 0);
      // Positive control: a neighbouring on-screen step is still clickable.
      _expectTappable(tester, find.text('Profile'));
      expect(
        await _cursorAt(tester, find.text('Profile')),
        SystemMouseCursors.click,
      );
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(_progress(tester).currentIndex, 1);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Account')),
        isSemantics(value: 'Complete', hasTapAction: true),
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets('table demo responds to AT row selection', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(_host('data-table'));
      final SemanticsNode row = tester.getSemantics(
        find.bySemanticsLabel('Select row Load balancer 2'),
      );
      tester.binding.platformDispatcher.onSemanticsActionEvent!(
        SemanticsActionEvent(
          type: SemanticsAction.tap,
          viewId: tester.view.viewId,
          nodeId: row.id,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CarbonDataTable>(find.byType(CarbonDataTable))
            .selectedRowIds,
        <Object>{'Load balancer 2'},
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Select all rows')),
        isSemantics(isCheckStateMixed: true),
      );
    } finally {
      handle.dispose();
    }
  });
  testWidgets('table demo sorting preserves selected and expanded record IDs', (
    tester,
  ) async {
    await tester.pumpWidget(_host('data-table'));
    await tester.ensureVisible(_toggle('Expandable'));
    await tester.tap(_toggle('Expandable'));
    await tester.pumpAndSettle();
    final table = tester.widget<CarbonDataTable>(find.byType(CarbonDataTable));
    table.onSelectedRowIdsChanged!(<Object>{'Load balancer 2'});
    table.onExpansionChanged!(<Object>{'Load balancer 2'});
    await tester.pumpAndSettle();
    for (int i = 0; i < 3; i++) {
      tester.widget<CarbonDataTable>(find.byType(CarbonDataTable)).onSort!(0);
      await tester.pumpAndSettle();
      final current = tester.widget<CarbonDataTable>(
        find.byType(CarbonDataTable),
      );
      expect(current.selectedRowIds, <Object>{'Load balancer 2'});
      expect(current.expandedRowIds, <Object>{'Load balancer 2'});
      expect(
        current.rows.map((row) => row.id),
        i == 1
            ? <Object>['Load balancer 3', 'Load balancer 2', 'Load balancer 1']
            : <Object>['Load balancer 1', 'Load balancer 2', 'Load balancer 3'],
      );
    }
  });
}

Widget _host(String slug) => Directionality(
  textDirection: TextDirection.ltr,
  child: CarbonTheme(
    data: CarbonThemeData.white,
    child: Center(
      child: SizedBox(
        width: 700,
        child: entryForSlug(kCatalog, slug)!.builder(),
      ),
    ),
  ),
);

Finder _toggle(String label) => find.byWidgetPredicate(
  (Widget widget) => widget is Semantics && widget.properties.label == label,
);

CarbonProgressIndicator _progress(WidgetTester tester) => tester
    .widget<CarbonProgressIndicator>(find.byType(CarbonProgressIndicator));

/// The cursor a mouse shows when it hovers [finder]'s center.
Future<MouseCursor?> _cursorAt(WidgetTester tester, Finder finder) async {
  final TestGesture mouse = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  await mouse.addPointer(location: tester.getCenter(finder));
  await tester.pump();
  // A test mouse reports device 1.
  final MouseCursor? cursor = RendererBinding.instance.mouseTracker
      .debugDeviceActiveCursor(1);
  await mouse.removePointer();
  await tester.pump();
  return cursor;
}

/// Fails unless [finder]'s center is inside the test view and a pointer
/// there hits [finder]'s render object.
void _expectTappable(WidgetTester tester, Finder finder) {
  final Offset center = tester.getCenter(finder);
  final Size viewport = tester.view.physicalSize / tester.view.devicePixelRatio;
  expect(
    (Offset.zero & viewport).contains(center),
    isTrue,
    reason: '$finder is at $center, outside the $viewport viewport',
  );
  expect(
    tester.hitTestOnBinding(center).path.map((entry) => entry.target),
    contains(tester.renderObject(finder)),
    reason: 'a tap at $center does not reach $finder',
  );
}
