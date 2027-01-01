// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// The time picker's selects widen with the text scale and wrap below the field
// when they do not fit beside it (#530). Policy in docs/text-scaling.md.

import 'package:carbide/carbide.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/specimens.dart';

final Finder _selects = find.byType(CarbonTimePickerSelect<String>);

Widget _select(String value, {bool fluid = false, double? width}) =>
    CarbonTimePickerSelect<String>(
      labelText: 'Zone',
      value: value,
      fluid: fluid,
      width: width ?? CarbonTimePickerSelect.defaultWidth,
      onChanged: (String _) {},
      items: <CarbonSelectItem<String>>[
        CarbonSelectItem<String>(value: value, label: value),
      ],
    );

Future<void> _pump(
  WidgetTester tester, {
  required List<Widget> children,
  double scale = 1,
  double width = 1000,
  TextDirection direction = TextDirection.ltr,
  bool fluid = false,
}) async {
  final Size viewport = Size(width, 600);
  await tester.binding.setSurfaceSize(viewport);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    carbideSpecimenHost(
      scale: scale,
      direction: direction,
      size: viewport,
      child: CarbonTimePicker(
        labelText: 'Time',
        initialValue: '12:00',
        fluid: fluid,
        children: children,
      ),
    ),
  );
  await tester.pump();
  expect(tester.takeException(), isNull);
}

void main() {
  for (final TextDirection direction in TextDirection.values) {
    for (final bool fluid in <bool>[false, true]) {
      for (final double scale in <double>[1, 1.3, 2, 3]) {
        testWidgets('the default width shows the whole value, '
            '${scale}x $direction fluid=$fluid', (WidgetTester tester) async {
          await _pump(
            tester,
            scale: scale,
            direction: direction,
            fluid: fluid,
            children: <Widget>[_select('AM', fluid: fluid)],
          );
          final RenderParagraph value = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.text('AM'),
              matching: find.byType(RichText),
            ),
          );
          expect(
            value.getMaxIntrinsicWidth(double.infinity),
            lessThanOrEqualTo(value.size.width),
          );
        });
      }
    }
  }

  testWidgets('a custom width scales too, but never shrinks', (
    WidgetTester tester,
  ) async {
    for (final (double scale, double expected) in <(double, double)>[
      (0.8, 120),
      (1, 120),
      (2, 240),
    ]) {
      await _pump(
        tester,
        scale: scale,
        children: <Widget>[_select('EET', width: 120)],
      );
      expect(tester.getSize(_selects).width, closeTo(expected, 0.01));
    }
  });

  for (final TextDirection direction in TextDirection.values) {
    testWidgets('selects wrap only when they do not fit, $direction', (
      WidgetTester tester,
    ) async {
      final List<Widget> children = <Widget>[_select('AM'), _select('EET')];
      double startOf(Rect rect, double width) =>
          direction == TextDirection.ltr ? rect.left : width - rect.right;

      await _pump(tester, width: 320, direction: direction, children: children);
      Rect field = tester.getRect(find.byType(CarbonField).first);
      expect(tester.getRect(_selects.first).bottom, field.bottom);
      expect(tester.getRect(_selects.last).bottom, field.bottom);

      await _pump(
        tester,
        width: 320,
        scale: 2,
        direction: direction,
        children: children,
      );
      field = tester.getRect(find.byType(CarbonField).first);
      final Rect wrapped = tester.getRect(_selects.last);
      expect(tester.getRect(_selects.first).bottom, field.bottom);
      expect(wrapped.top, field.bottom + CarbonSpacing.spacing01);
      expect(startOf(wrapped, 320), startOf(field, 320));
    });
  }
}
