// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/src/utils/picker_overlay.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(CarbonPickerOverlayController controller) => Directionality(
  textDirection: TextDirection.ltr,
  child: Overlay.wrap(
    child: CarbonPickerOverlay(
      controller: controller,
      overlayChildBuilder: (_) => const Center(child: Text('Options')),
      child: const Text('Trigger'),
    ),
  ),
);

void main() {
  late CarbonPickerOverlayController open;
  late CarbonPickerOverlayController closed;

  setUp(() {
    open = CarbonPickerOverlayController()..show();
    closed = CarbonPickerOverlayController();
  });
  tearDown(() {
    open.dispose();
    closed.dispose();
  });

  testWidgets('a replacement controller decides visibility', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(open));
    expect(find.text('Options'), findsOneWidget);

    await tester.pumpWidget(_host(closed));
    await tester.pump();
    expect(find.text('Options'), findsNothing);

    await tester.pumpWidget(_host(open));
    await tester.pump();
    expect(find.text('Options'), findsOneWidget);
    expect(find.text('Trigger'), findsOneWidget);
  });

  testWidgets('a replaced controller no longer drives the picker', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(open));
    await tester.pumpWidget(_host(closed));
    await tester.pump();

    open
      ..hide()
      ..show();
    await tester.pump();
    expect(find.text('Options'), findsNothing);

    closed.show();
    await tester.pump();
    expect(find.text('Options'), findsOneWidget);
    closed.hide();
    await tester.pump();
    expect(find.text('Options'), findsNothing);
  });
}
