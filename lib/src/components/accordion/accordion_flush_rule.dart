// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/accordion/_accordion.scss (`--accordion--flush`)
//
// Internal: shared by CarbonAccordion and CarbonAccordionSkeleton.

import 'package:flutter/widgets.dart';

import '../../foundations/layout.dart';
import '../../theme/carbon_layer.dart';

/// Reserves a 1px row on one edge of [child] and draws the flush rule in it.
///
/// The rule stops `spacing05` short of both sides, so it lines up with the
/// title and the chevron. It is painted behind [child], which lets a hovered
/// title row cover it.
///
/// With [visible] false the child is laid out as if this widget were absent,
/// so switching the treatment keeps the child's state.
class AccordionFlushRule extends StatelessWidget {
  /// Creates a flush rule above or below [child].
  const AccordionFlushRule({
    required this.edge,
    required this.child,
    super.key,
    this.visible = true,
  });

  /// The edge the rule sits on.
  final VerticalDirection edge;

  /// Whether the rule is drawn and takes up space.
  final bool visible;

  /// The content next to the rule.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool above = edge == VerticalDirection.up;
    final double thickness = visible ? 1 : 0;
    return CustomPaint(
      painter: visible
          ? _FlushRulePainter(
              color: CarbonLayer.of(context).borderSubtle,
              above: above,
            )
          : null,
      child: Padding(
        padding: EdgeInsets.only(
          top: above ? thickness : 0,
          bottom: above ? 0 : thickness,
        ),
        child: child,
      ),
    );
  }
}

class _FlushRulePainter extends CustomPainter {
  const _FlushRulePainter({required this.color, required this.above});

  final Color color;
  final bool above;

  @override
  void paint(Canvas canvas, Size size) {
    const double inset = CarbonSpacing.spacing05;
    final double width = size.width - 2 * inset;
    if (width <= 0) return;
    canvas.drawRect(
      Rect.fromLTWH(inset, above ? 0 : size.height - 1, width, 1),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_FlushRulePainter oldDelegate) =>
      color != oldDelegate.color || above != oldDelegate.above;
}
