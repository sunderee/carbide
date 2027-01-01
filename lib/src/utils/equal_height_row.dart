// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A [Row] that stretches every child to the tallest one.
///
/// [CrossAxisAlignment.stretch] needs a bounded height, and [IntrinsicHeight]
/// rejects children that contain a [LayoutBuilder], such as a button set. This
/// row supports both, so a footer can grow with its text.
class EqualHeightRow extends Row {
  /// Creates a row whose children share the height of the tallest.
  const EqualHeightRow({super.key, super.mainAxisAlignment, super.children})
    : super(crossAxisAlignment: CrossAxisAlignment.start);

  @override
  RenderFlex createRenderObject(BuildContext context) => _RenderEqualHeightRow(
    mainAxisAlignment: mainAxisAlignment,
    crossAxisAlignment: crossAxisAlignment,
    textDirection: getEffectiveTextDirection(context),
  );
}

class _RenderEqualHeightRow extends RenderFlex {
  _RenderEqualHeightRow({
    required super.mainAxisAlignment,
    required super.crossAxisAlignment,
    required super.textDirection,
  });

  @override
  void performLayout() {
    super.performLayout();
    // Widths and the top alignment are settled, so the offsets stay valid. Only
    // the minimum is raised: a tight height would make the child a relayout
    // boundary, and the row would miss its later growth.
    for (
      RenderBox? child = firstChild;
      child != null;
      child = childAfter(child)
    ) {
      if (child.size.height < size.height) {
        child.layout(
          BoxConstraints(
            minWidth: child.size.width,
            maxWidth: child.size.width,
            minHeight: size.height,
            maxHeight: constraints.maxHeight,
          ),
          parentUsesSize: true,
        );
      }
    }
  }
}
