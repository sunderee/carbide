// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Modal and dialog footers treat Carbon's 64px as a minimum (#528), so button
// labels stay whole under text scaling. Policy in docs/text-scaling.md.

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/legibility.dart';
import '../support/narrow_specimens.dart';
import '../support/specimens.dart';

const Size _viewport = Size(800, 800);

Future<void> _pump(
  WidgetTester tester,
  WidgetBuilder builder, {
  required double scale,
  TextDirection direction = TextDirection.ltr,
}) async {
  await tester.binding.setSurfaceSize(_viewport);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  await tester.pumpWidget(
    carbideSpecimenHost(
      scale: scale,
      direction: direction,
      size: _viewport,
      child: Builder(builder: builder),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpFooter(
  WidgetTester tester,
  List<Widget> children, {
  required double scale,
}) => _pump(
  tester,
  (_) => Column(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[CarbonDialogFooter(children: children)],
  ),
  scale: scale,
);

Finder _labelled(String label) => find.widgetWithText(CarbonButton, label);

double _footerHeight(WidgetTester tester) =>
    tester.getSize(find.byType(CarbonDialogFooter)).height;

void main() {
  for (final String family in <String>['modal', 'dialog']) {
    for (final TextDirection direction in TextDirection.values) {
      for (final double scale in <double>[1, 1.3, 2, 3]) {
        testWidgets('$family footer labels are whole at ${scale}x $direction', (
          WidgetTester tester,
        ) async {
          await _pump(
            tester,
            narrowSpecimens[family]!.builder,
            scale: scale,
            direction: direction,
          );

          expect(tester.takeException(), isNull);
          expectNoClippedTextAtScale(tester, scale);
          final Iterable<Element> buttons = find
              .byWidgetPredicate(
                (Widget widget) => widget is CarbonButton && !widget.iconOnly,
              )
              .evaluate();
          expect(buttons, hasLength(2));
          final Set<double> heights = <double>{};
          for (final Element element in buttons) {
            final Finder button = find.byWidget(element.widget);
            expectFitsWithin(
              tester,
              find.descendant(of: button, matching: find.byType(Text)),
              within: button,
            );
            heights.add(tester.getSize(button).height);
          }
          expect(heights, hasLength(1));
          expect(heights.single, scale < 2 ? 64 : greaterThan(64));
        });
      }
    }
  }

  testWidgets('buttons of different sizes share the grown height', (
    WidgetTester tester,
  ) async {
    await _pumpFooter(tester, <Widget>[
      CarbonButton(
        label: 'Cancel',
        size: CarbonButtonSize.sm,
        onPressed: () {},
      ),
      CarbonButton(label: 'Save', size: CarbonButtonSize.xl, onPressed: () {}),
    ], scale: 2);

    final double height = _footerHeight(tester);
    expect(height, greaterThan(64));
    expect(tester.getSize(_labelled('Cancel')).height, height);
    expect(tester.getSize(_labelled('Save')).height, height);
  });

  testWidgets('the footer follows a change of text scale', (
    WidgetTester tester,
  ) async {
    final List<Widget> children = <Widget>[
      CarbonButton(label: 'Save', size: CarbonButtonSize.xl, onPressed: () {}),
    ];
    await _pumpFooter(tester, children, scale: 1);
    expect(_footerHeight(tester), 64);

    await _pumpFooter(tester, children, scale: 2);
    expect(_footerHeight(tester), greaterThan(64));

    await _pumpFooter(tester, children, scale: 1);
    expect(_footerHeight(tester), 64);
  });

  testWidgets('a stretched child can grow past its neighbours', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<double> height = ValueNotifier<double>(20);
    addTearDown(height.dispose);
    await _pumpFooter(tester, <Widget>[
      ValueListenableBuilder<double>(
        valueListenable: height,
        builder: (_, double value, _) => SizedBox(height: value),
      ),
      CarbonButton(label: 'Save', onPressed: () {}),
    ], scale: 1);
    expect(_footerHeight(tester), 64);

    height.value = 90;
    await tester.pump();

    expect(_footerHeight(tester), 90);
    expect(tester.getSize(_labelled('Save')).height, 90);
  });

  testWidgets('the dialog footer accepts a button set', (
    WidgetTester tester,
  ) async {
    await _pumpFooter(tester, <Widget>[
      CarbonButtonSet(
        children: <CarbonButton>[
          CarbonButton(label: 'Cancel', onPressed: () {}),
          CarbonButton(label: 'Save', onPressed: () {}),
        ],
      ),
    ], scale: 2);

    expect(tester.takeException(), isNull);
    expectNoClippedTextAtScale(tester, 2);
    expect(tester.getSize(_labelled('Save')).height, _footerHeight(tester));
  });
}
