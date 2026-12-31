// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/legibility.dart';

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(textScaler: TextScaler.linear(2)),
    child: DefaultTextStyle(
      style: CarbonTypeStyles.bodyCompact01,
      child: Center(child: child),
    ),
  ),
);

void main() {
  testWidgets('the guard rejects a scale clamp even when the line fits', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.noScaling),
          child: SizedBox(height: 48, child: Text('gypy')),
        ),
      ),
    );
    expect(
      () => expectNoClippedTextAtScale(tester, 2),
      throwsA(isA<TestFailure>()),
    );
  });
  testWidgets('the guard rejects a clipped inherited line box', (tester) async {
    await tester.pumpWidget(
      _host(const SizedBox(height: 30, child: Text('gypy'))),
    );
    expect(tester.takeException(), isNull);
    expect(
      () => expectNoClippedTextAtScale(tester, 2),
      throwsA(isA<TestFailure>()),
    );
  });

  testWidgets('the guard resolves Text semantics wrappers and actual font', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const SizedBox(
          height: 48,
          child: Text('gypy', semanticsLabel: 'Full name'),
        ),
      ),
    );
    expectNoClippedTextAtScale(tester, 2);
  });

  testWidgets('the guard rejects a clipped editor with no Text widgets', (
    tester,
  ) async {
    final TextEditingController controller = TextEditingController(
      text: 'gypy',
    );
    final FocusNode focus = FocusNode();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      focus.dispose();
    });
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 160,
          height: 30,
          child: EditableText(
            controller: controller,
            focusNode: focus,
            style: CarbonTypeStyles.bodyCompact01,
            cursorColor: CarbonColors.blue60,
            backgroundCursorColor: CarbonColors.gray50,
          ),
        ),
      ),
    );
    expect(find.byType(Text), findsNothing);
    expect(tester.takeException(), isNull);
    expect(
      () => expectNoClippedTextAtScale(tester, 2),
      throwsA(isA<TestFailure>()),
    );
  });

  group('horizontal cut-off guard', () {
    const Size viewport = Size(320, 600);
    Widget narrow(Widget child) => _host(
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 320, child: child),
      ),
    );
    void expectRejected(WidgetTester tester) {
      expect(tester.takeException(), isNull);
      expectNoClippedTextAtScale(tester, 2);
      expect(
        () => expectNoTextCutOffAtWidth(tester, viewport),
        throwsA(isA<TestFailure>()),
      );
    }

    testWidgets('rejects text cut off by a clipping ancestor', (tester) async {
      await tester.pumpWidget(
        narrow(
          const ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              maxWidth: 1000,
              maxHeight: 60,
              child: Text('A label much wider than the viewport'),
            ),
          ),
        ),
      );
      expectRejected(tester);
    });

    testWidgets('rejects text pushed past the viewport', (tester) async {
      await tester.pumpWidget(
        narrow(
          Transform.translate(
            offset: const Offset(300, 0),
            child: const Text('gypy'),
          ),
        ),
      );
      expectRejected(tester);
    });

    testWidgets('rejects a line cut off without an ellipsis', (tester) async {
      await tester.pumpWidget(
        narrow(
          const Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 40,
              child: Text('gypy', maxLines: 1, softWrap: false),
            ),
          ),
        ),
      );
      expectRejected(tester);
    });

    testWidgets('rejects text that ellipsizes to nothing', (tester) async {
      await tester.pumpWidget(
        narrow(
          const Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 12,
              child: Text('gypy', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ),
      );
      expectRejected(tester);
    });

    testWidgets('accepts wrapping, ellipsis and horizontal scrolling', (
      tester,
    ) async {
      const String label = 'A label much wider than the viewport';
      await tester.pumpWidget(
        narrow(
          const Column(
            children: <Widget>[
              Text(label),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Text(label, maxLines: 1),
              ),
            ],
          ),
        ),
      );
      expectNoTextCutOffAtWidth(tester, viewport);
    });
  });
}
