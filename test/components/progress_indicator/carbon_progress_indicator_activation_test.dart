// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';

const List<CarbonProgressStep> _steps = <CarbonProgressStep>[
  CarbonProgressStep(label: 'Complete'),
  CarbonProgressStep(label: 'Current'),
  CarbonProgressStep(label: 'Invalid', invalid: true),
  CarbonProgressStep(label: 'Incomplete'),
  CarbonProgressStep(label: 'Disabled', disabled: true),
];

/// A flow whose host moves [CarbonProgressIndicator.currentIndex] on
/// selection, with a disabled step for Tab to skip.
const List<CarbonProgressStep> _flow = <CarbonProgressStep>[
  CarbonProgressStep(label: 'Account'),
  CarbonProgressStep(label: 'Details'),
  CarbonProgressStep(label: 'Billing', disabled: true),
  CarbonProgressStep(label: 'Review'),
];

void main() {
  for (final bool vertical in <bool>[false, true]) {
    testWidgets('vertical=$vertical current step is focusable but inert', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        final List<int> calls = <int>[];
        await tester.pumpWidget(_host(_indicator(vertical, calls.add)));
        expect(
          _node(tester, 'Current'),
          isSemantics(
            label: 'Current',
            value: 'Current',
            isSelected: true,
            hasEnabledState: true,
            isEnabled: true,
            isButton: true,
            isFocusable: true,
            hasFocusAction: true,
            hasTapAction: false,
          ),
        );
        _perform(tester, 'Current', SemanticsAction.tap);
        await tester.pump();
        expect(calls, isEmpty);
        _perform(tester, 'Complete', SemanticsAction.focus);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_node(tester, 'Current'), isSemantics(isFocused: true));
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.tap(find.text('Current'));
        await tester.pump();
        expect(calls, isEmpty);
        // Positive control: the same keys reach a clickable step.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_node(tester, 'Invalid'), isSemantics(isFocused: true));
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        expect(calls, <int>[2]);
        await expectA11y(tester);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('vertical=$vertical other enabled steps activate once each', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        final List<int> calls = <int>[];
        await tester.pumpWidget(_host(_indicator(vertical, calls.add)));
        for (final (int index, String label) in <(int, String)>[
          (0, 'Complete'),
          (2, 'Invalid'),
          (3, 'Incomplete'),
        ]) {
          calls.clear();
          expect(_node(tester, label), isSemantics(hasTapAction: true));
          _perform(tester, label, SemanticsAction.tap);
          await tester.pump();
          expect(calls, <int>[index], reason: '$label via AT');
          _perform(tester, label, SemanticsAction.focus);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          expect(calls, <int>[index, index], reason: '$label via Enter');
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          expect(calls, <int>[index, index, index], reason: '$label via Space');
          await tester.tap(find.text(label));
          expect(calls, <int>[index, index, index, index], reason: label);
        }
        await expectA11y(tester);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('vertical=$vertical an invalid current step is inert', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        final List<int> calls = <int>[];
        await tester.pumpWidget(
          _host(
            CarbonProgressIndicator(
              steps: _steps,
              currentIndex: 2,
              vertical: vertical,
              interactive: true,
              onStepSelected: calls.add,
            ),
          ),
        );
        expect(
          _node(tester, 'Invalid'),
          isSemantics(
            value: 'Invalid',
            isFocusable: true,
            hasFocusAction: true,
            hasTapAction: false,
          ),
        );
        _perform(tester, 'Invalid', SemanticsAction.tap);
        await tester.pump();
        expect(calls, isEmpty);
        _perform(tester, 'Invalid', SemanticsAction.focus);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.tap(find.text('Invalid'));
        expect(calls, isEmpty);
        await tester.tap(find.text('Current'));
        expect(calls, <int>[1]);
      } finally {
        handle.dispose();
      }
    });

    for (final (String input, Future<void> Function(WidgetTester) activate)
        in <(String, Future<void> Function(WidgetTester))>[
          (
            'Enter',
            (WidgetTester tester) =>
                tester.sendKeyEvent(LogicalKeyboardKey.enter),
          ),
          (
            'Space',
            (WidgetTester tester) =>
                tester.sendKeyEvent(LogicalKeyboardKey.space),
          ),
          (
            'AT',
            (WidgetTester tester) async =>
                _perform(tester, 'Details', SemanticsAction.tap),
          ),
        ]) {
      testWidgets('vertical=$vertical $input keeps focus as the step turns '
          'current', (WidgetTester tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        try {
          final ValueNotifier<int> current = ValueNotifier<int>(0);
          addTearDown(current.dispose);
          final List<int> calls = <int>[];
          await tester.pumpWidget(_host(_flowHost(vertical, current, calls)));
          _perform(tester, 'Details', SemanticsAction.focus);
          await tester.pump();
          final FocusNode focus = _focusOf(tester, 'Details');
          expect(focus.hasPrimaryFocus, isTrue);
          await activate(tester);
          await tester.pump();
          expect(calls, <int>[1]);
          expect(current.value, 1);
          expect(_node(tester, 'Details'), _focusedCurrentStep);
          expect(_focusOf(tester, 'Details'), same(focus));
          expect(focus.hasPrimaryFocus, isTrue);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pump();
          expect(calls, <int>[1]);
          expect(focus.hasPrimaryFocus, isTrue);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          expect(_node(tester, 'Review'), isSemantics(isFocused: true));
          expect(_focusOf(tester, 'Review').hasPrimaryFocus, isTrue);
        } finally {
          handle.dispose();
        }
      });
    }

    testWidgets('vertical=$vertical a focused current step keeps focus when '
        'the host moves on', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        final ValueNotifier<int> current = ValueNotifier<int>(1);
        addTearDown(current.dispose);
        final List<int> calls = <int>[];
        await tester.pumpWidget(_host(_flowHost(vertical, current, calls)));
        _perform(tester, 'Details', SemanticsAction.focus);
        await tester.pump();
        final FocusNode focus = _focusOf(tester, 'Details');
        current.value = 3;
        await tester.pump();
        expect(
          _node(tester, 'Details'),
          isSemantics(
            value: 'Complete',
            isSelected: false,
            isFocused: true,
            hasTapAction: true,
          ),
        );
        expect(_focusOf(tester, 'Details'), same(focus));
        expect(focus.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        expect(calls, <int>[1]);
        await tester.pump();
        expect(_node(tester, 'Details'), _focusedCurrentStep);
        await expectA11y(tester);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('vertical=$vertical current step keeps the basic cursor', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(_indicator(vertical, (_) {})));
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      final Map<String, MouseCursor> expected = <String, MouseCursor>{
        'Complete': SystemMouseCursors.click,
        'Current': SystemMouseCursors.basic,
        'Invalid': SystemMouseCursors.click,
        'Incomplete': SystemMouseCursors.click,
      };
      for (final MapEntry<String, MouseCursor>(:String key, :MouseCursor value)
          in expected.entries) {
        final Finder label = find.text(key);
        expect(
          tester
              .widget<MouseRegion>(
                find
                    .ancestor(of: label, matching: find.byType(MouseRegion))
                    .first,
              )
              .cursor,
          value,
          reason: key,
        );
        await mouse.moveTo(tester.getCenter(label));
        await tester.pump();
        expect(
          // A test mouse reports device 1.
          RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
          value,
          reason: key,
        );
      }
    });

    testWidgets('vertical=$vertical one node carries each step state', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _host(
            CarbonProgressIndicator(
              steps: _steps,
              currentIndex: 1,
              vertical: vertical,
              interactive: true,
              onStepSelected: (_) {},
            ),
          ),
        );
        final List<SemanticsNode> nodes = tester.semantics
            .simulatedAccessibilityTraversal()
            .where(
              (SemanticsNode node) => _steps.any(
                (CarbonProgressStep step) =>
                    step.label == node.getSemanticsData().label,
              ),
            )
            .toList();
        expect(nodes, hasLength(5));
        expect(
          tester.semantics.simulatedAccessibilityTraversal().where(
            (SemanticsNode node) =>
                node.getSemanticsData().hasAction(SemanticsAction.tap),
          ),
          hasLength(3),
        );
        for (int i = 0; i < _steps.length; i++) {
          final SemanticsNode node = tester.getSemantics(
            find.bySemanticsLabel(_steps[i].label),
          );
          expect(
            node.getSemanticsData().value,
            <String>[
              'Complete',
              'Current',
              'Invalid',
              'Incomplete',
              'Disabled',
            ][i],
          );
          expect(
            node,
            isSemantics(
              isSelected: i == 1,
              isEnabled: i != 4,
              isFocusable: i != 4,
              hasTapAction: i != 1 && i != 4,
            ),
          );
        }
      } finally {
        handle.dispose();
      }
    });

    testWidgets(
      'vertical=$vertical disabled and callback-free steps are inert',
      (WidgetTester tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        try {
          int calls = 0;
          await tester.pumpWidget(
            _host(
              CarbonProgressIndicator(
                steps: const <CarbonProgressStep>[
                  CarbonProgressStep(label: 'Disabled', disabled: true),
                ],
                currentIndex: 0,
                vertical: vertical,
                interactive: true,
                onStepSelected: (_) => calls++,
              ),
            ),
          );
          expect(
            tester
                .getSemantics(find.bySemanticsLabel('Disabled'))
                .getSemanticsData()
                .hasAction(SemanticsAction.tap),
            isFalse,
          );
          await tester.tap(find.text('Disabled'));
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          expect(calls, 0);
          await tester.pumpWidget(
            _host(
              CarbonProgressIndicator(
                steps: _steps,
                currentIndex: 1,
                vertical: vertical,
                interactive: true,
              ),
            ),
          );
          for (final CarbonProgressStep step in _steps) {
            final SemanticsData data = tester
                .getSemantics(find.bySemanticsLabel(step.label))
                .getSemanticsData();
            expect(data.flagsCollection.isButton, isFalse);
            expect(data.hasAction(SemanticsAction.tap), isFalse);
          }
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets('vertical=$vertical focus ring follows input highlight mode', (
      WidgetTester tester,
    ) async {
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTouch;
      await tester.pumpWidget(
        _host(
          CarbonProgressIndicator(
            steps: _steps,
            currentIndex: 1,
            vertical: vertical,
            interactive: true,
            onStepSelected: (_) {},
          ),
        ),
      );
      await tester.tap(find.text('Current'));
      await tester.pump();
      expect(
        tester
            .widgetList<CarbonFocusRing>(find.byType(CarbonFocusRing))
            .any((CarbonFocusRing ring) => ring.visible),
        isFalse,
      );
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      Focus.of(tester.element(find.text('Current'))).requestFocus();
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<CarbonFocusRing>(find.byType(CarbonFocusRing))
            .any((CarbonFocusRing ring) => ring.visible),
        isTrue,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }
}

CarbonProgressIndicator _indicator(
  bool vertical,
  ValueChanged<int> onStepSelected,
) => CarbonProgressIndicator(
  steps: _steps,
  currentIndex: 1,
  vertical: vertical,
  interactive: true,
  onStepSelected: onStepSelected,
);

/// Hosts [_flow] with a [current] index that selection moves, as in an app.
Widget _flowHost(bool vertical, ValueNotifier<int> current, List<int> calls) =>
    ValueListenableBuilder<int>(
      valueListenable: current,
      builder: (BuildContext context, int index, Widget? child) =>
          CarbonProgressIndicator(
            steps: _flow,
            currentIndex: index,
            vertical: vertical,
            interactive: true,
            onStepSelected: (int selected) {
              calls.add(selected);
              current.value = selected;
            },
          ),
    );

/// The inert, still-focused semantics of a step that has just become current.
final Matcher _focusedCurrentStep = isSemantics(
  value: 'Current',
  isSelected: true,
  isButton: true,
  hasEnabledState: true,
  isEnabled: true,
  isFocusable: true,
  isFocused: true,
  hasFocusAction: true,
  hasTapAction: false,
);

/// The focus node owning keyboard focus for the step labelled [label].
FocusNode _focusOf(WidgetTester tester, String label) =>
    Focus.of(tester.element(find.text(label)));

SemanticsNode _node(WidgetTester tester, String label) =>
    tester.getSemantics(find.bySemanticsLabel(label));

void _perform(WidgetTester tester, String label, SemanticsAction action) =>
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: action,
        nodeId: _node(tester, label).id,
        viewId: tester.view.viewId,
      ),
    );

/// Hosts [child] under the app-level shortcuts and actions, so Tab moves
/// focus and Enter/Space map to `ActivateIntent` as in a real app.
Widget _host(Widget child) => Shortcuts(
  shortcuts: WidgetsApp.defaultShortcuts,
  child: Actions(
    actions: WidgetsApp.defaultActions,
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: CarbonTheme(
        data: CarbonThemeData.white,
        child: Center(child: child),
      ),
    ),
  ),
);
