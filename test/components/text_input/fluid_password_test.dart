// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// The fluid password toggle (#453). Upstream's `FluidTextInput isPassword`
// keeps its visibility toggle (`_fluid-text-input.scss`, "Password Input"):
// the tooltip host is 48px wide for the 64px field height at the end edge,
// and the 32px button sits 26px from the top and 8px from the end. The
// activation, traversal and disabled contract shared with the default
// treatment lives in password_visibility_test.dart.

import 'dart:ui' show ViewFocusDirection, ViewFocusEvent, ViewFocusState;

import 'package:carbide/carbide.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/legibility.dart';

Widget _host(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  double scale = 1,
  bool disableAnimations = false,
  bool highContrast = false,
}) => WidgetsApp(
  color: const Color(0xFFFFFFFF),
  builder: (BuildContext context, _) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(scale),
      disableAnimations: disableAnimations,
      highContrast: highContrast,
    ),
    child: Directionality(
      textDirection: direction,
      child: CarbonTheme(
        data: CarbonThemeData.white,
        child: Center(child: SizedBox(width: 320, child: child)),
      ),
    ),
  ),
);

/// The two ways into the fluid treatment.
final Map<String, Widget Function(CarbonPasswordInput Function(bool))> _routes =
    <String, Widget Function(CarbonPasswordInput Function(bool))>{
      'fluid flag': (CarbonPasswordInput Function(bool) build) => build(true),
      'fluid form': (CarbonPasswordInput Function(bool) build) =>
          CarbonFluidForm(child: build(false)),
    };

/// The field box: the editor's nearest focus ring wraps the whole box.
Rect _field(WidgetTester tester) => tester.getRect(
  find
      .ancestor(
        of: find.byType(EditableText),
        matching: find.byType(CarbonFocusRing),
      )
      .first,
);

Finder get _visibilityIcon => find.byWidgetPredicate(
  (Widget widget) =>
      widget is CarbonIcon &&
      (widget.icon == CarbonIcons.view || widget.icon == CarbonIcons.viewOff),
);

/// The visible 32px button: the icon's nearest focus ring.
Finder get _ring => find
    .ancestor(of: _visibilityIcon, matching: find.byType(CarbonFocusRing))
    .first;

/// The distance from [inner]'s inline end to [outer]'s.
double _endInset(Rect outer, Rect inner, TextDirection direction) =>
    direction == TextDirection.ltr
    ? outer.right - inner.right
    : inner.left - outer.left;

/// The distance from [inner]'s inline start to [outer]'s.
double _startInset(Rect outer, Rect inner, TextDirection direction) =>
    direction == TextDirection.ltr
    ? inner.left - outer.left
    : outer.right - inner.right;

EditableText _editor(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText));

void _focusInput(WidgetTester tester, FocusNode input) {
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
}

void _semanticsTap(WidgetTester tester, String label) {
  final Finder button = find.bySemanticsLabel(label);
  tester
      .renderObject(button)
      .owner!
      .semanticsOwner!
      .performAction(tester.getSemantics(button).id, SemanticsAction.tap);
}

void main() {
  group('fluid slot geometry (_fluid-text-input.scss)', () {
    for (final MapEntry<
          String,
          Widget Function(CarbonPasswordInput Function(bool))
        >
        route
        in _routes.entries) {
      for (final TextDirection direction in TextDirection.values) {
        testWidgets('${route.key} fills the 48px end slot in $direction', (
          WidgetTester tester,
        ) async {
          final SemanticsHandle semantics = tester.ensureSemantics();
          try {
            await tester.pumpWidget(
              _host(
                route.value(
                  (bool fluid) => CarbonPasswordInput(
                    labelText: 'Password',
                    initialValue: 'secret',
                    fluid: fluid,
                  ),
                ),
                direction: direction,
              ),
            );
            expect(find.byType(CarbonField), findsNothing);
            final Rect field = _field(tester);
            expect(field.height, CarbonTextInput.fluidHeight);

            // The tooltip host: inline-size 3rem, block-size 4rem, top 0,
            // inset-inline-end 0. It is the semantics and hit target.
            final Rect slot = tester.getRect(
              find.bySemanticsLabel('Show password'),
            );
            expect(slot.size, const Size(48, 64));
            expect(slot.top, field.top);
            expect(_endInset(field, slot, direction), 0);

            // The button: 2rem square, 26px down, inset-inline-end spacing-03.
            final Rect ring = tester.getRect(_ring);
            expect(ring.size, const Size.square(32));
            expect(ring.top - field.top, 26);
            expect(_endInset(field, ring, direction), 8);
            expect(tester.getRect(_visibilityIcon).center, ring.center);
            expect(tester.getSize(_visibilityIcon), const Size.square(16));

            // The value: padding-inline-end spacing-08 for the password.
            final Rect editor = tester.getRect(find.byType(EditableText));
            expect(_startInset(field, editor, direction), 16);
            expect(_endInset(field, editor, direction), 40);
            expect(editor.top - field.top, 31);
            expect(tester.getRect(find.text('Password')).top - field.top, 13);
          } finally {
            semantics.dispose();
          }
        });
      }
    }

    for (final TextDirection direction in TextDirection.values) {
      for (final (String kind, CarbonIconData glyph)
          in <(String, CarbonIconData)>[
            ('invalid', CarbonIcons.warningFilled),
            ('warn', CarbonIcons.warningAltFilled),
          ]) {
        testWidgets('the $kind icon moves inside the slot in $direction', (
          WidgetTester tester,
        ) async {
          await tester.pumpWidget(
            _host(
              CarbonPasswordInput(
                labelText: 'Password',
                initialValue: 'secret',
                fluid: true,
                invalid: kind == 'invalid',
                invalidText: 'Required',
                warn: kind == 'warn',
                warnText: 'Weak',
              ),
              direction: direction,
            ),
          );
          final Rect field = _field(tester);
          final Rect icon = tester.getRect(
            find.byWidgetPredicate(
              (Widget widget) => widget is CarbonIcon && widget.icon == glyph,
            ),
          );
          final Rect ring = tester.getRect(_ring);
          final Rect editor = tester.getRect(find.byType(EditableText));
          // Carbide keeps the fluid status icon on the value line; with the
          // slot it sits at the slot's start edge, 8px before the button.
          expect(_endInset(field, icon, direction), 48);
          expect(icon.top - field.top, 31);
          // An 8px gap between the icon and the 32px button.
          expect(
            _endInset(field, icon, direction) -
                (_endInset(field, ring, direction) + 32),
            8,
          );
          expect(_endInset(field, editor, direction), 80);
          expect(_endInset(field, ring, direction), 8);
          expect(field.height, CarbonTextInput.fluidHeight);
        });
      }
    }

    testWidgets('a fluid text input without a trailing slot is unchanged', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonTextInput(
            labelText: 'Name',
            initialValue: 'Ada',
            fluid: true,
          ),
        ),
      );
      Rect field = _field(tester);
      expect(field.height, 64);
      expect(
        _endInset(
          field,
          tester.getRect(find.byType(EditableText)),
          TextDirection.ltr,
        ),
        16,
      );
      await tester.pumpWidget(
        _host(
          const CarbonTextInput(
            labelText: 'Name',
            initialValue: 'Ada',
            fluid: true,
            invalid: true,
          ),
        ),
      );
      field = _field(tester);
      expect(
        _endInset(
          field,
          tester.getRect(find.byType(EditableText)),
          TextDirection.ltr,
        ),
        48,
      );
    });
  });

  group('the editor survives a toggle', () {
    for (final MapEntry<
          String,
          Widget Function(CarbonPasswordInput Function(bool))
        >
        route
        in _routes.entries) {
      for (final String path in <String>['pointer', 'semantics']) {
        testWidgets('${route.key}: focus and composing text survive $path', (
          WidgetTester tester,
        ) async {
          final SemanticsHandle semantics = tester.ensureSemantics();
          final FocusNode input = FocusNode();
          final TextEditingController controller = TextEditingController();
          try {
            await tester.pumpWidget(
              _host(
                route.value(
                  (bool fluid) => CarbonPasswordInput(
                    labelText: 'Password',
                    controller: controller,
                    focusNode: input,
                    fluid: fluid,
                  ),
                ),
              ),
            );
            _focusInput(tester, input);
            await tester.pump();
            expect(tester.testTextInput.hasAnyClients, isTrue);
            // An IME is mid-composition on the last two characters.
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
            expect(composing.composing, const TextRange(start: 2, end: 4));
            tester.testTextInput.log.clear();

            for (final String label in <String>[
              'Show password',
              'Hide password',
            ]) {
              if (path == 'pointer') {
                await tester.tap(find.bySemanticsLabel(label));
              } else {
                _semanticsTap(tester, label);
              }
              await tester.pump();
              expect(_editor(tester).obscureText, label == 'Hide password');
              expect(
                tester.state<EditableTextState>(find.byType(EditableText)),
                same(editor),
              );
              expect(input.hasPrimaryFocus, isTrue);
              expect(controller.value, composing);
            }
            // The input connection stayed open: no client was cleared and
            // the composition can be committed.
            expect(
              tester.testTextInput.log.map((MethodCall call) => call.method),
              isNot(contains('TextInput.clearClient')),
            );
            tester.testTextInput.updateEditingValue(
              const TextEditingValue(
                text: 'secret',
                selection: TextSelection.collapsed(offset: 6),
              ),
            );
            await tester.pump();
            expect(controller.text, 'secret');
          } finally {
            await tester.pumpWidget(const SizedBox.shrink());
            controller.dispose();
            input.dispose();
            semantics.dispose();
          }
        });
      }
    }
  });

  group('accessibility', () {
    for (final (String state, bool readOnly, bool disabled)
        in <(String, bool, bool)>[
          ('default', false, false),
          ('read-only', true, false),
          ('disabled', false, true),
        ]) {
      testWidgets('$state fluid password meets the guidelines', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _host(
              CarbonFluidForm(
                child: CarbonPasswordInput(
                  labelText: 'Password',
                  initialValue: 'secret',
                  readOnly: readOnly,
                  disabled: disabled,
                ),
              ),
            ),
          );
          expect(
            tester.getSemantics(find.bySemanticsLabel('Show password')),
            isSemantics(
              isButton: true,
              hasEnabledState: true,
              isEnabled: !disabled,
              isFocusable: !disabled,
              hasTapAction: !disabled,
            ),
          );
          // The 48px-wide, full-height slot meets the 48dp target, so both
          // guideline axes run.
          await expectA11y(tester);
        } finally {
          semantics.dispose();
        }
      });
    }
  });

  group('text scaling', () {
    for (final double scale in <double>[1.3, 2]) {
      for (final TextDirection direction in TextDirection.values) {
        testWidgets('${scale}x grows the field and keeps the toggle on the '
            'value line in $direction', (WidgetTester tester) async {
          final SemanticsHandle semantics = tester.ensureSemantics();
          try {
            await tester.pumpWidget(
              _host(
                const CarbonPasswordInput(
                  labelText: 'Password',
                  initialValue: 'secret',
                  fluid: true,
                ),
                direction: direction,
                scale: scale,
              ),
            );
            expect(tester.takeException(), isNull);
            expectNoClippedTextAtScale(tester, scale);

            final Rect field = _field(tester);
            final Rect label = tester.getRect(find.text('Password'));
            final Rect editor = tester.getRect(find.byType(EditableText));
            final Rect ring = tester.getRect(_ring);
            final Rect slot = tester.getRect(
              find.bySemanticsLabel('Show password'),
            );
            // The box grows by the laid-out lines: label, 2px gap, value and
            // the bottom padding keep their 1.0x spacing.
            expect(field.height, greaterThan(64));
            expect(
              field.height,
              closeTo(13 + label.height + 2 + editor.height + 15, 0.01),
            );
            expect(label.top - field.top, closeTo(13, 0.01));
            expect(editor.top - label.bottom, closeTo(2, 0.01));
            expect(field.bottom - editor.bottom, closeTo(15, 0.01));
            // The button follows the value line, 2px low as at 1.0x
            // (26px down on a value centered 40px down).
            expect(ring.center.dy - editor.center.dy, closeTo(2, 0.01));
            expect(ring.top, greaterThan(field.top));
            expect(ring.bottom, lessThan(field.bottom));
            expect(_endInset(field, ring, direction), 8);
            // The slot spans the grown field; the value stays clear of it.
            expect(slot.height, closeTo(field.height, 0.01));
            expect(slot.width, 48);
            expect(
              _endInset(field, editor, direction),
              greaterThanOrEqualTo(_endInset(field, ring, direction) + 32),
            );
          } finally {
            semantics.dispose();
          }
        });
      }

      testWidgets('${scale}x keeps the status icon on the value line', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _host(
            const CarbonPasswordInput(
              labelText: 'Password',
              initialValue: 'secret',
              fluid: true,
              invalid: true,
              invalidText: 'Required',
            ),
            scale: scale,
          ),
        );
        expect(tester.takeException(), isNull);
        expectNoClippedTextAtScale(tester, scale);
        final Rect icon = tester.getRect(
          find.byWidgetPredicate(
            (Widget widget) =>
                widget is CarbonIcon &&
                widget.icon == CarbonIcons.warningFilled,
          ),
        );
        final Rect editor = tester.getRect(find.byType(EditableText));
        final Rect ring = tester.getRect(_ring);
        expect(icon.top, closeTo(editor.top, 0.01));
        expect(editor.right, lessThanOrEqualTo(icon.left - 16));
        expect(icon.right, lessThanOrEqualTo(ring.left - 8));
      });
    }
  });

  group('reduced motion', () {
    testWidgets('toggling and the focus ring settle on the next frame', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final FocusNode input = FocusNode();
      final FocusHighlightStrategy old =
          FocusManager.instance.highlightStrategy;
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      try {
        await tester.pumpWidget(
          _host(
            CarbonFluidForm(
              child: CarbonPasswordInput(
                labelText: 'Password',
                initialValue: 'secret',
                focusNode: input,
              ),
            ),
            disableAnimations: true,
          ),
        );
        _focusInput(tester, input);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(tester.widget<CarbonFocusRing>(_ring).visible, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(_editor(tester).obscureText, isFalse);
        expect(find.bySemanticsLabel('Hide password'), findsOneWidget);
        expect(
          tester.widget<CarbonIcon>(_visibilityIcon).icon,
          CarbonIcons.viewOff,
        );
        expect(tester.binding.hasScheduledFrame, isFalse);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        input.dispose();
        semantics.dispose();
        FocusManager.instance.highlightStrategy = old;
      }
    });
  });

  group('read-only value (_fluid-text-input.scss:58-62)', () {
    for (final bool fluid in <bool>[false, true]) {
      testWidgets('fluid=$fluid value colors by state', (
        WidgetTester tester,
      ) async {
        final CarbonThemeData theme = CarbonThemeData.white;
        Future<Color?> color({
          bool readOnly = false,
          bool disabled = false,
        }) async {
          await tester.pumpWidget(
            _host(
              CarbonPasswordInput(
                labelText: 'Password',
                initialValue: 'secret',
                fluid: fluid,
                readOnly: readOnly,
                disabled: disabled,
              ),
            ),
          );
          return _editor(tester).style.color;
        }

        expect(await color(), theme.textPrimary);
        expect(
          await color(readOnly: true),
          fluid ? theme.textSecondary : theme.textPrimary,
        );
        expect(await color(readOnly: true, disabled: true), theme.textDisabled);
        // A read-only field can still reveal its value.
        await color(readOnly: true);
        await tester.tap(_visibilityIcon);
        await tester.pump();
        expect(_editor(tester).obscureText, isFalse);
      });
    }
  });

  group('high contrast', () {
    testWidgets('the toggle and field read the adapted tokens', (
      WidgetTester tester,
    ) async {
      final CarbonThemeData adapted = CarbonThemeData.highContrast(
        CarbonThemeData.white,
      );
      for (final bool disabled in <bool>[false, true]) {
        await tester.pumpWidget(
          _host(
            CarbonPasswordInput(
              labelText: 'Password',
              initialValue: 'secret',
              fluid: true,
              disabled: disabled,
            ),
            highContrast: true,
          ),
        );
        expect(
          tester.widget<CarbonIcon>(_visibilityIcon).color,
          disabled ? adapted.iconDisabled : adapted.iconPrimary,
        );
        expect(
          wcagContrastRatio(
            tester.widget<CarbonIcon>(_visibilityIcon).color!,
            adapted.field01,
          ),
          greaterThanOrEqualTo(disabled ? 3 : 4.5),
        );
        final BoxDecoration surface =
            tester
                    .widget<DecoratedBox>(
                      find
                          .ancestor(
                            of: find.byType(EditableText),
                            matching: find.byWidgetPredicate(
                              (Widget widget) =>
                                  widget is DecoratedBox &&
                                  widget.position ==
                                      DecorationPosition.background,
                            ),
                          )
                          .first,
                    )
                    .decoration
                as BoxDecoration;
        expect(
          (surface.border! as Border).bottom.color,
          disabled ? const Color(0x00000000) : adapted.borderStrong01,
        );
      }
    });
  });

  group('goldens', () {
    testWidgets('a 2x fluid password across themes', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'fluid_password_scaled_2_0',
        containsText: true,
        size: const Size(360, 200),
        mediaQuery: const MediaQueryData(textScaler: TextScaler.linear(2)),
        builder: (BuildContext context) => const Center(
          child: SizedBox(
            width: 320,
            child: CarbonPasswordInput(
              labelText: 'Password',
              initialValue: 'secret',
              fluid: true,
            ),
          ),
        ),
      );
    });
  });
}
