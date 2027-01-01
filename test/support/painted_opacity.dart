// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The opacity [finder] is painted with, from all its animated ancestors.
double paintedOpacity(WidgetTester tester, Finder finder) {
  double opacity = 1;
  RenderObject? node = tester.renderObject(finder);
  while (node != null) {
    if (node is RenderAnimatedOpacity) opacity *= node.opacity.value;
    node = node.parent;
  }
  return opacity;
}
