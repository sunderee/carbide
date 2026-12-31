// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A path drawn by a painter and the color it was filled with.
typedef PaintedPath = ({Path path, Color color});

/// The paths [painter] draws on a canvas of [size], in paint order.
List<PaintedPath> paintedPaths(CustomPainter painter, Size size) {
  final TestRecordingCanvas canvas = TestRecordingCanvas();
  painter.paint(canvas, size);
  return <PaintedPath>[
    for (final RecordedInvocation call in canvas.invocations)
      if (call.invocation.memberName == #drawPath)
        (
          path: call.invocation.positionalArguments[0] as Path,
          // Paint stores 32-bit floats; round back to the token's 8 bits.
          color: Color(
            (call.invocation.positionalArguments[1] as Paint).color.toARGB32(),
          ),
        ),
  ];
}

/// The paths drawn by the only [CustomPaint] below [ancestor].
List<PaintedPath> paintedPathsOf(WidgetTester tester, Finder ancestor) {
  final Finder finder = find.descendant(
    of: ancestor,
    matching: find.byType(CustomPaint),
  );
  return paintedPaths(
    tester.widget<CustomPaint>(finder).painter!,
    tester.getSize(finder),
  );
}
