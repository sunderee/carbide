// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// The AI label in the fluid text and password inputs (#494), per
// `_fluid-text-input.scss` ("AILabel styles", lines 251-307 at v11.123.0):
// the label is centered 2.625rem down and `spacing-05` from the end, and the
// value stops `spacing-08` from the end. Upstream's `PasswordInput` takes no
// decorator; Carbide places the label 8px before the visibility slot, as
// `CarbonField` does for the default password input.

import 'dart:ui' show ViewFocusDirection, ViewFocusEvent, ViewFocusState;

import 'package:carbide/carbide.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/legibility.dart';

const String _aiName = 'AI Show information';

final CarbonThemeData _theme = CarbonThemeData.white;

Widget _host(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  double scale = 1,
}) => WidgetsApp(
  color: const Color(0xFFFFFFFF),
  // The AI label's callout needs an Overlay.
  builder: (BuildContext context, _) => Overlay.wrap(
    child: MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: Directionality(
        textDirection: direction,
        child: CarbonTheme(
          data: _theme,
          child: Center(child: SizedBox(width: 320, child: child)),
        ),
      ),
    ),
  ),
);

/// A fluid text or password input with an AI label.
Widget _input({
  bool password = false,
  bool form = false,
  CarbonFieldStatus status = CarbonFieldStatus.none,
  bool label = true,
  CarbonAILabelSize size = CarbonAILabelSize.mini,
  bool revert = false,
  bool readOnly = false,
  bool disabled = false,
  FocusNode? focusNode,
  TextEditingController? controller,
}) {
  final Widget? aiLabel = label
      ? CarbonAILabel(size: size, revertActive: revert, onRevert: () {})
      : null;
  final String? initialValue = controller == null ? 'secret' : null;
  final bool invalid = status == CarbonFieldStatus.invalid;
  final bool warn = status == CarbonFieldStatus.warning;
  final Widget input = password
      ? CarbonPasswordInput(
          labelText: 'Field',
          initialValue: initialValue,
          controller: controller,
          focusNode: focusNode,
          fluid: !form,
          invalid: invalid,
          warn: warn,
          readOnly: readOnly,
          disabled: disabled,
          aiLabel: aiLabel,
          aiRevert: revert,
        )
      : CarbonTextInput(
          labelText: 'Field',
          initialValue: initialValue,
          controller: controller,
          focusNode: focusNode,
          fluid: !form,
          invalid: invalid,
          warn: warn,
          readOnly: readOnly,
          disabled: disabled,
          aiLabel: aiLabel,
          aiRevert: revert,
        );
  return form ? CarbonFluidForm(child: input) : input;
}

/// The field box: the editor's nearest focus ring wraps the whole box.
Finder get _fieldBox => find
    .ancestor(
      of: find.byType(EditableText),
      matching: find.byType(CarbonFocusRing),
    )
    .first;

Finder _icon(CarbonIconData icon) => find.byWidgetPredicate(
  (Widget widget) => widget is CarbonIcon && widget.icon == icon,
);

/// The inline-end insets of [inner]'s end and start edges within the field.
({double end, double start}) _insets(
  WidgetTester tester,
  Finder inner,
  TextDirection direction,
) {
  final Rect field = tester.getRect(_fieldBox);
  final Rect rect = tester.getRect(inner);
  return switch (direction) {
    TextDirection.ltr => (
      end: field.right - rect.right,
      start: field.right - rect.left,
    ),
    TextDirection.rtl => (
      end: rect.left - field.left,
      start: rect.right - field.left,
    ),
  };
}

Iterable<BoxDecoration> _surfaces(WidgetTester tester) => tester
    .widgetList<DecoratedBox>(
      find.descendant(of: _fieldBox, matching: find.byType(DecoratedBox)),
    )
    .map((DecoratedBox box) => box.decoration)
    .whereType<BoxDecoration>();

Gradient? _aura(WidgetTester tester) =>
    _surfaces(tester)
        .map((BoxDecoration decoration) => decoration.gradient)
        .nonNulls
        .firstOrNull;

/// The box that fills the field background and draws the bottom border.
BoxDecoration _surface(WidgetTester tester) => _surfaces(tester).firstWhere(
  (BoxDecoration decoration) =>
      decoration.color == _theme.field01 && decoration.border is Border,
);

Color _borderColor(WidgetTester tester) =>
    (_surface(tester).border! as Border).bottom.color;

void main() {
  group('geometry', () {
    for (final bool form in <bool>[false, true]) {
      for (final TextDirection direction in TextDirection.values) {
        final String route = form ? 'fluid form' : 'fluid flag';
        testWidgets('$route: the text input label sits on the value line in '
            '$direction', (WidgetTester tester) async {
          await tester.pumpWidget(
            _host(_input(form: form), direction: direction),
          );
          expect(find.byType(CarbonField), findsNothing);
          final Rect field = tester.getRect(_fieldBox);
          final Finder label = find.byType(CarbonAILabel);
          expect(field.height, 64);
          // inset-block-start: 2.625rem with translateY(-50%).
          expect(tester.getRect(label).center.dy - field.top, 42);
          // inset-inline-end: spacing-05.
          expect(_insets(tester, label, direction).end, 16);
          // padding-inline-end: spacing-08.
          final Finder editor = find.byType(EditableText);
          expect(_insets(tester, editor, direction).end, 40);
          expect(_insets(tester, editor, direction).start, 320 - 16);
          expect(tester.getRect(editor).top - field.top, 31);
        });

        testWidgets('$route: the password label sits 8px before the toggle '
            'slot in $direction', (WidgetTester tester) async {
          await tester.pumpWidget(
            _host(_input(form: form, password: true), direction: direction),
          );
          final Rect field = tester.getRect(_fieldBox);
          final Finder label = find.byType(CarbonAILabel);
          final double labelEnd = _insets(tester, label, direction).end;
          expect(labelEnd, 48 + 8);
          // Level with the visibility icon.
          expect(tester.getRect(label).center.dy - field.top, 42);
          expect(
            tester.getRect(_icon(CarbonIcons.view)).center.dy - field.top,
            42,
          );
          expect(
            _insets(tester, find.byType(EditableText), direction).end,
            labelEnd + 24,
          );
        });
      }
    }

    for (final CarbonAILabelSize size in CarbonAILabelSize.values) {
      testWidgets('a ${size.name} label stays in the box, clear of the value', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _host(_input(size: size, status: CarbonFieldStatus.invalid)),
        );
        final Rect field = tester.getRect(_fieldBox);
        final Rect label = tester.getRect(find.byType(CarbonAILabel));
        final Rect icon = tester.getRect(_icon(CarbonIcons.warningFilled));
        final Rect editor = tester.getRect(find.byType(EditableText));
        expect(label.height, label.width);
        expect(label.height, greaterThanOrEqualTo(size.dimension));
        expect(label.top, greaterThanOrEqualTo(field.top));
        expect(label.bottom, lessThanOrEqualTo(field.bottom));
        expect(field.right - label.right, 16);
        expect(icon.right, label.left);
        expect(editor.right, icon.left - 8);
      });
    }
  });

  group('status icon', () {
    for (final (CarbonFieldStatus status, CarbonIconData glyph)
        in <(CarbonFieldStatus, CarbonIconData)>[
          (CarbonFieldStatus.invalid, CarbonIcons.warningFilled),
          (CarbonFieldStatus.warning, CarbonIcons.warningAltFilled),
        ]) {
      for (final bool password in <bool>[false, true]) {
        for (final TextDirection direction in TextDirection.values) {
          for (final double scale in <double>[1, 1.3, 2]) {
            testWidgets('${status.name}, password=$password: value, icon and '
                'label stay apart at ${scale}x in $direction', (
              WidgetTester tester,
            ) async {
              await tester.pumpWidget(
                _host(
                  _input(password: password, status: status),
                  direction: direction,
                  scale: scale,
                ),
              );
              expect(tester.takeException(), isNull);
              expectNoClippedTextAtScale(tester, scale);
              final Rect field = tester.getRect(_fieldBox);
              final Finder label = find.byType(CarbonAILabel);
              final ({double end, double start}) labelInsets = _insets(
                tester,
                label,
                direction,
              );
              final ({double end, double start}) icon = _insets(
                tester,
                _icon(glyph),
                direction,
              );
              final double valueEnd = _insets(
                tester,
                find.byType(EditableText),
                direction,
              ).end;
              expect(labelInsets.end, password ? 56 : 16);
              // Flush before the label, as in CarbonField.
              expect(icon.end, closeTo(labelInsets.start, 0.01));
              expect(valueEnd, closeTo(icon.start + 8, 0.01));
              expect(
                tester.getRect(_icon(glyph)).center.dy,
                closeTo(tester.getRect(label).center.dy, 0.01),
              );
              // At 1.0x the text input matches upstream's spacing-10.
              if (!password && scale == 1) expect(valueEnd, 64);
              expect(tester.getRect(label).top, greaterThan(field.top));
              expect(tester.getRect(label).bottom, lessThan(field.bottom));
              expect(
                tester.getRect(label).center.dy -
                    tester.getRect(find.byType(EditableText)).center.dy,
                closeTo(2, 0.01),
              );
            });
          }
        }
      }
    }

    for (final double scale in <double>[1, 1.3, 2]) {
      testWidgets('without a status the value clears the label at ${scale}x', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(_host(_input(), scale: scale));
        expect(
          tester.getRect(find.byType(EditableText)).right,
          lessThanOrEqualTo(tester.getRect(find.byType(CarbonAILabel)).left),
        );
      });
    }
  });

  group('aura and border', () {
    for (final bool password in <bool>[false, true]) {
      testWidgets('password=$password: on by default, off with aiRevert or '
          'read-only', (WidgetTester tester) async {
        await tester.pumpWidget(_host(_input(password: password)));
        expect(_aura(tester), CarbonField.aiFieldGradient(_theme));
        expect(_borderColor(tester), _theme.aiBorderStrong);
        // The translucent aura keeps the field background behind it.
        expect(_surface(tester).gradient, isNull);

        await tester.pumpWidget(
          _host(_input(password: password, revert: true)),
        );
        expect(find.byType(CarbonAILabel), findsOneWidget);
        expect(_aura(tester), isNull);
        expect(_borderColor(tester), _theme.borderStrong01);

        await tester.pumpWidget(
          _host(_input(password: password, readOnly: true)),
        );
        expect(find.byType(CarbonAILabel), findsOneWidget);
        expect(_aura(tester), isNull);
        expect(_borderColor(tester), _theme.borderStrong01);

        await tester.pumpWidget(_host(_input(password: password)));
        expect(_aura(tester), isNotNull);

        await tester.pumpWidget(
          _host(_input(password: password, label: false)),
        );
        expect(_aura(tester), isNull);
        expect(_borderColor(tester), _theme.borderStrong01);
      });
    }

    testWidgets('invalid keeps the aura; disabled hides the border', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(_input(status: CarbonFieldStatus.invalid)));
      expect(_aura(tester), isNotNull);
      await tester.pumpWidget(_host(_input(disabled: true)));
      expect(_borderColor(tester), const Color(0x00000000));
    });
  });

  group('traversal', () {
    for (final TextDirection direction in TextDirection.values) {
      testWidgets('password: editor, AI label, toggle in $direction', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        final FocusNode input = FocusNode();
        try {
          await tester.pumpWidget(
            _host(
              _input(password: true, focusNode: input),
              direction: direction,
            ),
          );
          // Model entering the view first; a fresh browser test view has no
          // platform focus yet (see password_visibility_test.dart).
          tester.binding.handleViewFocusChanged(
            ViewFocusEvent(
              viewId: tester.view.viewId,
              state: ViewFocusState.focused,
              direction: ViewFocusDirection.undefined,
            ),
          );
          input.requestFocus();
          await tester.pumpAndSettle();
          for (final String name in <String>[_aiName, 'Show password']) {
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            expect(
              tester.getSemantics(find.bySemanticsLabel(name)),
              isSemantics(isFocused: true, isButton: true),
            );
          }
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pumpAndSettle();
          expect(input.hasPrimaryFocus, isTrue);

          // Assistive technology reads them in the same order.
          final List<String> labels = traversalLabels(tester);
          final List<int> order = <int>[
            labels.indexWhere((String label) => label.contains('Field')),
            labels.indexOf(_aiName),
            labels.indexOf('Show password'),
          ];
          expect(order, isNot(contains(-1)));
          expect(order, orderedEquals(<int>[...order]..sort()));
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          input.dispose();
          semantics.dispose();
        }
      });
    }

    testWidgets('the label and the toggle respond to taps', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(_input(password: true)));
      expect(
        tester.widget<CarbonPopover>(find.byType(CarbonPopover)).open,
        isFalse,
      );
      await tester.tap(find.byType(CarbonAILabel));
      await tester.pumpAndSettle();
      expect(
        tester.widget<CarbonPopover>(find.byType(CarbonPopover)).open,
        isTrue,
      );
      await tester.tap(_icon(CarbonIcons.view));
      await tester.pumpAndSettle();
      expect(_icon(CarbonIcons.viewOff), findsOneWidget);
    });
  });

  group('the editor survives', () {
    for (final bool password in <bool>[false, true]) {
      testWidgets('password=$password: label, status and revert changes', (
        WidgetTester tester,
      ) async {
        final FocusNode input = FocusNode();
        final TextEditingController controller = TextEditingController();
        Widget build({
          bool label = true,
          bool revert = false,
          bool readOnly = false,
          CarbonFieldStatus status = CarbonFieldStatus.none,
        }) => _host(
          _input(
            password: password,
            label: label,
            revert: revert,
            readOnly: readOnly,
            status: status,
            focusNode: input,
            controller: controller,
          ),
        );
        try {
          await tester.pumpWidget(build(label: false));
          input.requestFocus();
          await tester.pump();
          tester.testTextInput.updateEditingValue(
            const TextEditingValue(
              text: 'secr',
              selection: TextSelection.collapsed(offset: 4),
              composing: TextRange(start: 2, end: 4),
            ),
          );
          await tester.pump();
          final EditableTextState editor = tester.state<EditableTextState>(
            find.byType(EditableText),
          );
          final TextEditingValue composing = controller.value;
          tester.testTextInput.log.clear();

          for (final Widget next in <Widget>[
            build(),
            build(status: CarbonFieldStatus.invalid),
            build(status: CarbonFieldStatus.warning),
            build(status: CarbonFieldStatus.warning, revert: true),
            build(revert: true),
            build(),
            build(label: false, status: CarbonFieldStatus.invalid),
            build(label: false),
          ]) {
            await tester.pumpWidget(next);
            await tester.pump();
            expect(tester.takeException(), isNull);
            expect(
              tester.state<EditableTextState>(find.byType(EditableText)),
              same(editor),
            );
            expect(input.hasPrimaryFocus, isTrue);
            expect(controller.value, composing);
          }
          expect(
            tester.testTextInput.log.map((MethodCall call) => call.method),
            isNot(contains('TextInput.clearClient')),
          );
          await tester.pumpWidget(build(readOnly: true));
          expect(
            tester.state<EditableTextState>(find.byType(EditableText)),
            same(editor),
          );
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          controller.dispose();
          input.dispose();
        }
      });
    }
  });

  group('goldens', () {
    testWidgets('fluid AI text and password inputs across themes', (
      WidgetTester tester,
    ) async {
      const CarbonAILabel label = CarbonAILabel(size: CarbonAILabelSize.mini);
      await expectThemeGoldens(
        tester,
        name: 'fluid_ai_label',
        containsText: true,
        size: const Size(360, 330),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => const Center(
          child: SizedBox(
            width: 320,
            child: CarbonFluidForm(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CarbonTextInput(
                    labelText: 'Prompt',
                    initialValue: 'Generated text',
                    aiLabel: label,
                  ),
                  SizedBox(height: 8),
                  CarbonTextInput(
                    labelText: 'Prompt',
                    initialValue: 'Generated text',
                    invalid: true,
                    aiLabel: label,
                  ),
                  SizedBox(height: 8),
                  CarbonPasswordInput(
                    labelText: 'Password',
                    initialValue: 'secret',
                    aiLabel: label,
                  ),
                  SizedBox(height: 8),
                  CarbonPasswordInput(
                    labelText: 'Password',
                    initialValue: 'secret',
                    warn: true,
                    aiLabel: label,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  });
}
