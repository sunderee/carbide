// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:flutter/widgets.dart';

/// Internal implementation helper, not exported from carbide.dart.
///
/// Scrolls the widget at [context] into view inside every enclosing
/// [Scrollable] after the current frame.
///
/// The reveal is the minimal movement that makes the widget fully visible
/// (nothing moves when it already is), like the browser's
/// `scrollIntoView({block: 'nearest', inline: 'nearest'})`. The jump is
/// instant. Without an enclosing [Scrollable] this does nothing.
void revealNearestAfterFrame(BuildContext context) {
  // Post-frame: callers run during a rebuild (a key handler set state) or
  // while focus changes are being applied, when layout may be stale and
  // moving a scroll position mid-build is not safe. The paired policies
  // scroll the minimal distance — the first only if the widget sits past
  // the viewport end, the second only if it sits before the start — the
  // same idiom the framework's focus traversal uses.
  WidgetsBinding.instance
    ..addPostFrameCallback((_) {
      if (!context.mounted) {
        return;
      }
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    })
    ..ensureVisualUpdate();
}

/// Internal implementation helper, not exported from carbide.dart.
///
/// Scrolls [child] into view inside the enclosing [Scrollable] whenever
/// [active] flips true — and on first build when already true, so a popup
/// that opens with its highlight below the fold reveals it immediately.
///
/// Uses [revealNearestAfterFrame], matching how browsers keep the
/// keyboard-highlighted option of a native list box in view (#279).
class ScrollIntoView extends StatefulWidget {
  /// Creates a scroll-into-view region driven by [active].
  const ScrollIntoView({required this.active, required this.child, super.key});

  /// Whether the child must be kept visible (typically "is highlighted").
  final bool active;

  /// The widget to reveal.
  final Widget child;

  @override
  State<ScrollIntoView> createState() => _ScrollIntoViewState();
}

class _ScrollIntoViewState extends State<ScrollIntoView> {
  @override
  void initState() {
    super.initState();
    if (widget.active) {
      revealNearestAfterFrame(context);
    }
  }

  @override
  void didUpdateWidget(ScrollIntoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      revealNearestAfterFrame(context);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Internal implementation helper, not exported from carbide.dart.
///
/// Scrolls [child] into view with [revealNearestAfterFrame] whenever focus
/// enters it, however focus arrived: traversal, autofocus, a programmatic
/// `requestFocus` or an assistive-technology focus action.
///
/// The listener node can't take focus and is skipped by traversal, so it
/// adds no tab stop and leaves the focus tree's behavior unchanged.
class RevealOnFocus extends StatelessWidget {
  /// Creates a region that reveals [child] when it gains focus.
  const RevealOnFocus({required this.child, super.key});

  /// The widget to reveal; it or a descendant owns the focus node.
  final Widget child;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onFocusChange: (bool focused) {
      if (focused) {
        revealNearestAfterFrame(context);
      }
    },
    child: child,
  );
}
