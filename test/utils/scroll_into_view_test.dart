// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/src/utils/scroll_into_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A 100px viewport over a 400px gap, then a 50px target when [showTarget].
Widget _host({
  required ScrollController controller,
  required bool showTarget,
  GlobalKey? targetKey,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: 100,
      height: 100,
      child: SingleChildScrollView(
        controller: controller,
        child: Column(
          children: <Widget>[
            const SizedBox(height: 400),
            if (showTarget) SizedBox(key: targetKey, height: 50),
          ],
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('revealNearestAfterFrame scrolls the minimal distance', (
    WidgetTester tester,
  ) async {
    final ScrollController controller = ScrollController();
    addTearDown(controller.dispose);
    final GlobalKey target = GlobalKey();
    await tester.pumpWidget(
      _host(controller: controller, showTarget: true, targetKey: target),
    );

    revealNearestAfterFrame(target.currentContext!);
    await tester.pump();

    // The target's bottom edge (450) meets the viewport's (offset + 100).
    expect(controller.offset, 350);

    revealNearestAfterFrame(target.currentContext!);
    await tester.pump();
    expect(controller.offset, 350, reason: 'already fully visible');
  });

  testWidgets('revealNearestAfterFrame skips a widget gone before the frame', (
    WidgetTester tester,
  ) async {
    final ScrollController controller = ScrollController();
    addTearDown(controller.dispose);
    final GlobalKey target = GlobalKey();
    await tester.pumpWidget(
      _host(controller: controller, showTarget: true, targetKey: target),
    );

    revealNearestAfterFrame(target.currentContext!);
    await tester.pumpWidget(_host(controller: controller, showTarget: false));

    expect(tester.takeException(), isNull);
    expect(controller.offset, 0);
  });
}
