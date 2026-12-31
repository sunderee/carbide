// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Reports whether the first paragraph below it is visually truncated.
///
/// Upstream's `useEllipsisCheck` measures the rendered label from a
/// `ResizeObserver`. This reads the laid-out paragraph instead of measuring the
/// text again, so width, text scale, font and locale changes are all covered.
/// Unlike a `LayoutBuilder`, it keeps the intrinsic sizes of [child].
class CarbonTruncationObserver extends SingleChildRenderObjectWidget {
  /// Creates an observer around the widget that renders the text.
  const CarbonTruncationObserver({
    required this.onChanged,
    required Widget super.child,
    super.key,
  });

  /// Called after the frame in which truncation starts or stops.
  ///
  /// Text starts out as not truncated, so a fitting label never reports.
  final ValueChanged<bool> onChanged;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTruncationObserver(onChanged);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderTruncationObserver).onChanged = onChanged;
}

class _RenderTruncationObserver extends RenderProxyBox {
  _RenderTruncationObserver(this.onChanged);

  ValueChanged<bool> onChanged;
  bool _truncated = false;
  bool _reported = false;

  @override
  void performLayout() {
    super.performLayout();
    final RenderParagraph? paragraph = _paragraphBelow(this);
    // Text with no room at all has no visible ellipsis to explain.
    _truncated =
        paragraph != null &&
        paragraph.constraints.maxWidth > 0 &&
        paragraph.didExceedMaxLines;
    if (_truncated == _reported) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!attached || _truncated == _reported) return;
      _reported = _truncated;
      onChanged(_truncated);
    });
  }

  static RenderParagraph? _paragraphBelow(RenderObject parent) {
    RenderParagraph? found;
    parent.visitChildren((RenderObject child) {
      found ??= child is RenderParagraph ? child : _paragraphBelow(child);
    });
    return found;
  }
}
