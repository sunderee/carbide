// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

/// Shared accessibility assertions (#226), mirroring how
/// `expectThemeGoldens` made goldens a one-liner.
///
/// Four helpers:
///
/// * [expectA11y] — runs Flutter's accessibility guideline matchers
///   (tap-target size, labelled tap targets) against the currently pumped
///   tree. Call it from a component's state-matrix test with the tree in
///   its default size; where Carbon deliberately ships a sub-guideline
///   size (`sm` = 32px), keep the call off that variant and cite the SCSS
///   in a comment instead of skipping silently.
/// * [traversalLabels] — the labels in screen-reader reading order, for
///   composite components.
/// * [expectLegibleText] — measures text contrast in the rendered frame.
/// * [wcagContrastRatio] — the WCAG 2.1 relative-luminance contrast ratio,
///   used by the token-pair sweep in `test/theme/contrast_test.dart`.
library;

import 'dart:math' as math;
import 'dart:typed_data' show ByteData;
import 'dart:ui' as ui show Image;

import 'package:flutter/rendering.dart' show OffsetLayer, RenderView;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Asserts the pumped tree meets the platform accessibility guidelines.
///
/// [tapTargets] runs [androidTapTargetGuideline] (48×48dp minimum — the
/// stricter of the two platform guidelines, so passing it implies the iOS
/// 44×44 one). [labeled] runs [labeledTapTargetGuideline] (every tappable
/// node carries a label). Both default on; disable an axis only with a
/// comment citing the upstream size that makes it inapplicable.
Future<void> expectA11y(
  WidgetTester tester, {
  bool tapTargets = true,
  bool labeled = true,
}) async {
  if (tapTargets) {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  }
  if (labeled) {
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  }
}

/// The labels assistive technology reads, in reading order.
///
/// A merged node reads as one label. Nodes without a label, such as layout
/// containers, are left out. The tree needs an active `SemanticsHandle`.
List<String> traversalLabels(WidgetTester tester) => <String>[
  for (final SemanticsNode node
      in tester.semantics.simulatedAccessibilityTraversal())
    if (node.getSemanticsData().label case final String label
        when label.isNotEmpty)
      label,
];

/// The WCAG 2.1 contrast ratio between [foreground] and [background],
/// in `[1, 21]`.
///
/// If [foreground] is translucent it is composited over [background]
/// first, matching how the pixel actually renders.
double wcagContrastRatio(Color foreground, Color background) {
  final Color fg = foreground.a == 1.0
      ? foreground
      : Color.alphaBlend(foreground, background);
  final double lighter = math.max(_luminance(fg), _luminance(background));
  final double darker = math.min(_luminance(fg), _luminance(background));
  return (lighter + 0.05) / (darker + 0.05);
}

/// Asserts every visible text paints at least 4.5:1 against its background.
///
/// This reads the rendered frame, so it covers whatever a component composes:
/// fills, layers and opacity. The background is the most common color in the
/// text's box, and the ink is the pixel that contrasts with it most. Flutter's
/// `textContrastGuideline` compares the two most common colors instead, which
/// mistakes antialiasing and dividers for ink at Carbon's 12px sizes.
Future<void> expectLegibleText(WidgetTester tester) async {
  final RenderView view = tester.binding.renderViews.first;
  final Rect viewport = view.paintBounds;
  final double scale = tester.view.devicePixelRatio;
  final OffsetLayer layer = view.debugLayer! as OffsetLayer;
  final (int width, ByteData pixels) = (await tester.binding.runAsync(() async {
    final ui.Image image = await layer.toImage(viewport);
    final ByteData? bytes = await image.toByteData();
    final int width = image.width;
    image.dispose();
    return (width, bytes!);
  }))!;

  Color pixel(int x, int y) {
    final int rgba = pixels.getUint32((y * width + x) * 4);
    return Color(rgba >> 8 | 0xFF000000);
  }

  final Finder texts = find.byType(RichText).hitTestable();
  expect(texts, findsWidgets);
  for (final Element element in texts.evaluate()) {
    final RenderBox box = element.renderObject! as RenderBox;
    final Rect logical = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    final Rect rect = Rect.fromPoints(
      logical.topLeft * scale,
      logical.bottomRight * scale,
    ).intersect(viewport);
    final Map<Color, int> counts = <Color, int>{};
    for (int y = rect.top.ceil(); y < rect.bottom.floor(); y++) {
      for (int x = rect.left.ceil(); x < rect.right.floor(); x++) {
        counts.update(pixel(x, y), (count) => count + 1, ifAbsent: () => 1);
      }
    }
    final Color background = counts.entries
        .reduce((a, b) => a.value >= b.value ? a : b)
        .key;
    expect(
      counts.keys
          .map((color) => wcagContrastRatio(color, background))
          .reduce(math.max),
      greaterThanOrEqualTo(4.5),
      reason:
          '"${(element.widget as RichText).text.toPlainText()}" '
          'on $background',
    );
  }
}

/// WCAG relative luminance (sRGB linearization).
double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}
