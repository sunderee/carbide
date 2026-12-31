// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';

const String _name = 'Back up Alpha';

Widget _host(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    Directionality(
      textDirection: direction,
      child: CarbonTheme(
        data: CarbonThemeData.white,
        child: Center(child: child),
      ),
    );

SemanticsNode _node(WidgetTester tester) =>
    tester.getSemantics(find.bySemanticsLabel(_name));

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  testWidgets('defaults to a 24px target around the 16px box', (
    WidgetTester tester,
  ) async {
    bool? changed;
    await tester.pumpWidget(
      _host(
        CarbonInlineCheckbox(
          semanticsLabel: _name,
          value: false,
          onChanged: (bool value) => changed = value,
        ),
      ),
    );
    final Rect target = tester.getRect(find.byType(CarbonInlineCheckbox));
    expect(target.size, const Size.square(24));
    expect(
      tester.getRect(find.byType(CarbonCheckbox)),
      Rect.fromCenter(center: target.center, width: 16, height: 16),
    );
    // Outside the box, inside the target.
    await tester.tapAt(target.topLeft + const Offset(1, 1));
    expect(changed, isTrue);
  });

  testWidgets('rejects a target below 24px', (WidgetTester tester) async {
    await tester.pumpWidget(
      _host(
        const CarbonInlineCheckbox(
          semanticsLabel: _name,
          value: false,
          targetSize: Size(48, 20),
        ),
      ),
    );
    expect(tester.takeException(), isAssertionError);
  });

  testWidgets('a 48px target meets the touch guideline', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        CarbonInlineCheckbox(
          semanticsLabel: _name,
          value: false,
          targetSize: const Size.square(48),
          onChanged: (_) {},
        ),
      ),
    );
    await expectA11y(tester);
  });

  for (final (bool value, bool indeterminate) in <(bool, bool)>[
    (false, false),
    (true, false),
    (false, true),
    (true, true),
  ]) {
    testWidgets('one node reports value=$value mixed=$indeterminate', (
      WidgetTester tester,
    ) async {
      final List<bool> calls = <bool>[];
      await tester.pumpWidget(
        _host(
          CarbonInlineCheckbox(
            semanticsLabel: _name,
            value: value,
            indeterminate: indeterminate,
            indeterminateLabel: 'Teilweise',
            onChanged: calls.add,
          ),
        ),
      );
      expect(traversalLabels(tester), <String>[_name]);
      expect(
        _node(tester),
        isSemantics(
          label: _name,
          // Only the web engine needs the mixed state in words.
          value: kIsWeb && indeterminate ? 'Teilweise' : '',
          hasCheckedState: true,
          isChecked: value && !indeterminate,
          isCheckStateMixed: indeterminate,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      tester.semantics.tap(find.semantics.byLabel(_name));
      await tester.pump();
      expect(calls, <bool>[!value]);
    });
  }

  testWidgets('taps move focus, and Space activates once', (
    WidgetTester tester,
  ) async {
    final FocusNode focus = FocusNode();
    addTearDown(focus.dispose);
    int calls = 0;
    await tester.pumpWidget(
      _host(
        CarbonInlineCheckbox(
          semanticsLabel: _name,
          value: false,
          focusNode: focus,
          onChanged: (_) => calls++,
        ),
      ),
    );
    await tester.tap(find.byType(CarbonInlineCheckbox));
    await tester.pump();
    expect(calls, 1);
    expect(focus.hasPrimaryFocus, isTrue);
    expect(_node(tester), isSemantics(isFocused: true));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(calls, 2);
  });

  for (final (String reason, bool disabled, bool callback)
      in <(String, bool, bool)>[
        ('disabled', true, true),
        ('no callback', false, false),
      ]) {
    testWidgets('is inert with $reason', (WidgetTester tester) async {
      final FocusNode focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        _host(
          CarbonInlineCheckbox(
            semanticsLabel: _name,
            value: true,
            disabled: disabled,
            focusNode: focus,
            onChanged: callback ? (_) => fail('activated') : null,
          ),
        ),
      );
      await tester.tap(find.byType(CarbonInlineCheckbox));
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasPrimaryFocus, isFalse);
      expect(
        _node(tester),
        isSemantics(
          isChecked: true,
          hasEnabledState: true,
          isEnabled: false,
          hasTapAction: false,
          hasFocusAction: false,
        ),
      );
    });
  }

  testWidgets('swaps between owned and borrowed focus nodes', (
    WidgetTester tester,
  ) async {
    final FocusNode focus = FocusNode();
    addTearDown(focus.dispose);
    Widget build(FocusNode? node) => _host(
      CarbonInlineCheckbox(
        semanticsLabel: _name,
        value: false,
        focusNode: node,
        onChanged: (_) {},
      ),
    );
    await tester.pumpWidget(build(null));
    await tester.pumpWidget(build(focus));
    await tester.tap(find.byType(CarbonInlineCheckbox));
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.pumpWidget(build(null));
    await tester.tap(find.byType(CarbonInlineCheckbox));
    await tester.pump();
    expect(focus.hasPrimaryFocus, isFalse);
    expect(_node(tester), isSemantics(isFocused: true));
  });

  testWidgets('states across themes', (WidgetTester tester) async {
    await expectThemeGoldens(
      tester,
      name: 'inline_checkbox',
      strict: true,
      size: const Size(168, 32),
      builder: (BuildContext context) => Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final (bool value, bool mixed, bool enabled)
                in <(bool, bool, bool)>[
                  (false, false, true),
                  (true, false, true),
                  (false, true, true),
                  (false, false, false),
                  (true, false, false),
                  (false, true, false),
                ])
              CarbonInlineCheckbox(
                semanticsLabel: _name,
                value: value,
                indeterminate: mixed,
                onChanged: enabled ? (_) {} : null,
              ),
          ],
        ),
      ),
    );
  });
}
