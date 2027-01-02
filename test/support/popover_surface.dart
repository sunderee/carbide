// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The painted surface of the popover or tooltip that contains [content].
Finder popoverSurface(Finder content) =>
    find.ancestor(of: content, matching: find.byType(DecoratedBox)).first;

/// The decoration of [popoverSurface].
BoxDecoration popoverDecoration(WidgetTester tester, Finder content) =>
    tester.widget<DecoratedBox>(popoverSurface(content)).decoration
        as BoxDecoration;

/// The distance between two boxes that do not overlap on one axis.
double gapBetween(Rect a, Rect b) => <double>[
  a.top - b.bottom,
  b.top - a.bottom,
  a.left - b.right,
  b.left - a.right,
].reduce((double x, double y) => x > y ? x : y);

/// Checks Carbon's compact icon tooltip (`_tooltip.scss` icon-tooltip).
///
/// [bubble] is the tooltip text and [trigger] the control it names. [height] is
/// one 18px `body-compact-01` line plus the block padding.
void expectIconTooltip(
  WidgetTester tester, {
  required Finder bubble,
  required Finder trigger,
  double height = 22,
}) {
  final Rect surface = tester.getRect(popoverSurface(bubble));
  expect(surface.height, closeTo(height, 0.5));
  expect(tester.getRect(bubble).left - surface.left, 16);
  expect(gapBetween(surface, tester.getRect(trigger)), closeTo(8, 0.01));
  expect(
    tester.widget<Text>(bubble).style?.height,
    CarbonTypeStyles.bodyCompact01.height,
  );
  expect(popoverDecoration(tester, bubble).boxShadow, isNull);
}
