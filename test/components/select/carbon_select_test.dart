// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/overlay_entries.dart';
import '../../support/tab_traversal.dart';

/// OverlayPortal needs an Overlay ancestor.
Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: CarbonTheme(
    data: CarbonThemeData.white,
    child: Overlay(
      initialEntries: <OverlayEntry>[
        managedOverlayEntry(
          builder: (BuildContext context) =>
              Center(child: SizedBox(width: 320, child: child)),
        ),
      ],
    ),
  ),
);

const List<CarbonSelectEntry<String>> _items = <CarbonSelectEntry<String>>[
  CarbonSelectItem<String>(value: 'a', label: 'Apple'),
  CarbonSelectItem<String>(value: 'b', label: 'Banana'),
  CarbonSelectItem<String>(value: 'c', label: 'Cherry', disabled: true),
  CarbonSelectItem<String>(value: 'd', label: 'Date'),
];

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  Widget select({
    String? value,
    ValueChanged<String>? onChanged = _noop,
    bool fluid = false,
    bool disabled = false,
    bool invalid = false,
    String? invalidText,
    bool warn = false,
    String? warnText,
    String? helperText,
    bool inline = false,
    String placeholder = 'Choose',
    List<CarbonSelectEntry<String>> items = _items,
    FocusNode? focusNode,
  }) => _host(
    CarbonSelect<String>(
      labelText: 'Fruit',
      items: items,
      value: value,
      onChanged: disabled ? null : onChanged,
      placeholder: placeholder,
      fluid: fluid,
      disabled: disabled,
      invalid: invalid,
      invalidText: invalidText,
      warn: warn,
      warnText: warnText,
      helperText: helperText,
      inline: inline,
      focusNode: focusNode,
    ),
  );

  group('anatomy', () {
    testWidgets('placeholder shown when empty; chevron present', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(select());
      expect(find.text('Choose'), findsOneWidget);
      expect(find.byType(CarbonIcon), findsOneWidget); // the chevron
      expect(tester.getSize(find.byType(CarbonField)).height, 40);
    });

    testWidgets('selected value is displayed', (WidgetTester tester) async {
      await tester.pumpWidget(select(value: 'b'));
      expect(find.text('Banana'), findsOneWidget);
      expect(find.text('Choose'), findsNothing);
    });
  });

  group('open / select / close', () {
    testWidgets('tap opens the menu; tapping an item selects and closes', (
      WidgetTester tester,
    ) async {
      String? chosen;
      await tester.pumpWidget(select(onChanged: (String v) => chosen = v));
      // Menu closed: only the trigger placeholder is shown.
      expect(find.text('Banana'), findsNothing);
      await tester.tap(find.byType(CarbonField));
      await tester.pumpAndSettle();
      // Menu open: all items rendered.
      expect(find.text('Banana'), findsOneWidget);
      expect(find.text('Date'), findsOneWidget);

      await tester.tap(find.text('Date'));
      await tester.pumpAndSettle();
      expect(chosen, 'd');
      // Closed again: only the trigger value remains.
      expect(find.text('Banana'), findsNothing);
    });

    testWidgets('a disabled item cannot be selected', (
      WidgetTester tester,
    ) async {
      String? chosen;
      await tester.pumpWidget(select(onChanged: (String v) => chosen = v));
      await tester.tap(find.byType(CarbonField));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cherry'));
      await tester.pumpAndSettle();
      expect(chosen, isNull);
    });

    testWidgets('disabled select does not open', (WidgetTester tester) async {
      await tester.pumpWidget(select(disabled: true));
      await tester.tap(find.byType(CarbonField));
      await tester.pumpAndSettle();
      expect(find.text('Banana'), findsNothing);
    });
  });

  group('outside tap', () {
    testWidgets('closes the menu without choosing a value', (
      WidgetTester tester,
    ) async {
      final List<String> chosen = <String>[];
      await tester.pumpWidget(
        // The surface only sees taps that hit something, so paint a page.
        TapRegionSurface(
          child: ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: select(onChanged: chosen.add),
          ),
        ),
      );
      await tester.tap(find.byType(CarbonField));
      await tester.pumpAndSettle();
      expect(find.text('Banana'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Banana'), findsNothing);
      expect(chosen, isEmpty);
    });
  });

  group('keyboard', () {
    testWidgets('Down opens; arrows move; Enter selects; Escape closes', (
      WidgetTester tester,
    ) async {
      String? chosen;
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        select(onChanged: (String v) => chosen = v, focusNode: node),
      );
      node.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(find.text('Banana'), findsOneWidget); // opened

      // Highlight starts at Apple (0); Down → Banana (1).
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(chosen, 'b');

      // Re-open and Escape.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(find.text('Date'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Date'), findsNothing);
    });

    testWidgets('Enter and Space also open the closed menu', (
      WidgetTester tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(select(focusNode: node));
      node.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Banana'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Banana'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.text('Banana'), findsOneWidget);
    });

    testWidgets('Up wraps backwards; Space selects the highlight', (
      WidgetTester tester,
    ) async {
      String? chosen;
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        select(onChanged: (String v) => chosen = v, focusNode: node),
      );
      node.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      // Highlight starts at Apple (0); Up wraps to Date (3).
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(chosen, 'd');
    });

    testWidgets('type-ahead jumps to the next matching label', (
      WidgetTester tester,
    ) async {
      String? chosen;
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        select(onChanged: (String v) => chosen = v, focusNode: node),
      );
      node.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      // No label starts with x: the highlight stays put.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
      await tester.pump();
      // 'b' jumps the highlight to Banana; Enter selects it.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(chosen, 'b');
    });

    testWidgets('Down skips the disabled item', (WidgetTester tester) async {
      String? chosen;
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        select(
          value: 'b',
          onChanged: (String v) => chosen = v,
          focusNode: node,
        ),
      );
      node.requestFocus();
      await tester.pump();
      // Enter opens at the current selection (Banana).
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      // Highlight at Banana(1); Down skips Cherry(2, disabled) → Date(3).
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(chosen, 'd');
    });
  });

  group('groups, validation, fluid, semantics', () {
    testWidgets('group label renders in the menu', (WidgetTester tester) async {
      await tester.pumpWidget(
        select(
          items: const <CarbonSelectEntry<String>>[
            CarbonSelectItemGroup<String>(
              label: 'Citrus',
              items: <CarbonSelectItem<String>>[
                CarbonSelectItem<String>(value: 'o', label: 'Orange'),
                CarbonSelectItem<String>(value: 'l', label: 'Lemon'),
              ],
            ),
          ],
        ),
      );
      await tester.tap(find.byType(CarbonField));
      await tester.pumpAndSettle();
      expect(find.text('Citrus'), findsOneWidget);
      expect(find.text('Orange'), findsOneWidget);
    });

    testWidgets('invalid shows the message', (WidgetTester tester) async {
      await tester.pumpWidget(select(invalid: true, invalidText: 'Pick one'));
      expect(find.text('Pick one'), findsOneWidget);
    });

    testWidgets('fluid puts the label inside a 64px box', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(select(value: 'a', fluid: true));
      expect(find.byType(CarbonField), findsNothing);
      expect(find.text('Fruit'), findsOneWidget); // label inside
      expect(find.text('Apple'), findsOneWidget);
    });

    group('fluid status icon (#488)', () {
      Finder glyph(CarbonIconData icon) => find.byWidgetPredicate(
        (Widget widget) => widget is CarbonIcon && widget.icon == icon,
      );
      Finder chevron() => glyph(CarbonIcons.chevronDown);

      testWidgets('invalid draws WarningFilled in support-error', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          select(value: 'a', fluid: true, invalid: true, invalidText: 'Bad'),
        );
        final Finder icon = glyph(CarbonIcons.warningFilled);
        expect(icon, findsOneWidget);
        expect(glyph(CarbonIcons.warningAltFilled), findsNothing);
        expect(
          tester.widget<CarbonIcon>(icon).color,
          CarbonThemeData.white.supportError,
        );
        // The glyph sits before the chevron with an 8px gap.
        expect(
          tester.getTopLeft(chevron()).dx - tester.getTopRight(icon).dx,
          CarbonSpacing.spacing03,
        );
        expect(
          tester.getCenter(icon).dy,
          moreOrLessEquals(tester.getCenter(chevron()).dy),
        );
      });

      testWidgets('warn draws WarningAltFilled in support-warning', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          select(value: 'a', fluid: true, warn: true, warnText: 'Careful'),
        );
        final Finder icon = glyph(CarbonIcons.warningAltFilled);
        expect(icon, findsOneWidget);
        expect(glyph(CarbonIcons.warningFilled), findsNothing);
        expect(
          tester.widget<CarbonIcon>(icon).color,
          CarbonThemeData.white.supportWarning,
        );
      });

      testWidgets('invalid wins over warn', (WidgetTester tester) async {
        await tester.pumpWidget(
          select(value: 'a', fluid: true, invalid: true, warn: true),
        );
        expect(glyph(CarbonIcons.warningFilled), findsOneWidget);
        expect(glyph(CarbonIcons.warningAltFilled), findsNothing);
      });

      testWidgets('no status draws only the chevron', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(select(value: 'a', fluid: true));
        expect(find.byType(CarbonIcon), findsOneWidget);
        expect(chevron(), findsOneWidget);
      });

      testWidgets('toggling validation keeps the field mounted', (
        WidgetTester tester,
      ) async {
        final FocusNode node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpWidget(
          select(value: 'a', fluid: true, focusNode: node),
        );
        node.requestFocus();
        await tester.pump();
        final Element value = tester.element(find.text('Apple'));
        final Element arrow = tester.element(chevron());
        final double valueWidth = tester.getSize(find.text('Apple')).width;

        for (final (bool invalid, bool warn) in <(bool, bool)>[
          (true, false),
          (false, true),
          (false, false),
        ]) {
          await tester.pumpWidget(
            select(
              value: 'a',
              fluid: true,
              focusNode: node,
              invalid: invalid,
              warn: warn,
            ),
          );
          expect(tester.element(find.text('Apple')), same(value));
          expect(tester.element(chevron()), same(arrow));
          expect(node.hasFocus, isTrue);
        }
        node.unfocus();
        await tester.pump();
        expect(tester.element(find.text('Apple')), same(value));
        expect(tester.getSize(find.text('Apple')).width, valueWidth);
      });

      testWidgets('mirrors to the start of the chevron in RTL', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _host(
            const Directionality(
              textDirection: TextDirection.rtl,
              child: CarbonSelect<String>(
                labelText: 'Fruit',
                items: _items,
                value: 'a',
                fluid: true,
                invalid: true,
                onChanged: _noop,
              ),
            ),
          ),
        );
        final Finder icon = glyph(CarbonIcons.warningFilled);
        expect(
          tester.getTopLeft(icon).dx - tester.getTopRight(chevron()).dx,
          CarbonSpacing.spacing03,
        );
      });

      testWidgets('an invalid fluid select meets the guidelines', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            select(
              value: 'a',
              fluid: true,
              invalid: true,
              invalidText: 'Pick one',
            ),
          );
          // The fluid trigger is 64px tall, so the full 48dp target applies.
          await expectA11y(tester);
          expect(
            tester.getSemantics(find.bySemanticsLabel('Fruit')),
            isSemantics(label: 'Fruit', value: 'Apple', isButton: true),
          );
        } finally {
          handle.dispose();
        }
      });
    });

    testWidgets('exposes a button with the selected value', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(select(value: 'a'));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Fruit')),
        isSemantics(label: 'Fruit', value: 'Apple', isButton: true),
      );
      handle.dispose();
    });

    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      // The md trigger is 40px (_select.scss layout.use('size',
      // $default: 'md')) — below the 48dp android guideline, so pump the
      // real lg (48px) variant instead.
      await tester.pumpWidget(
        _host(
          const CarbonSelect<String>(
            labelText: 'Fruit',
            items: _items,
            size: CarbonFieldSize.lg,
            onChanged: _noop,
          ),
        ),
      );
      await expectA11y(tester);
      handle.dispose();
    });
  });

  group('goldens', () {
    testWidgets('closed field states across themes', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'select_states',
        containsText: true,
        size: const Size(340, 280),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => const Center(
                child: SizedBox(
                  width: 300,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      CarbonSelect<String>(
                        labelText: 'Default',
                        items: _items,
                        placeholder: 'Choose a fruit',
                        onChanged: _noop,
                      ),
                      SizedBox(height: 12),
                      CarbonSelect<String>(
                        labelText: 'Selected',
                        items: _items,
                        value: 'b',
                        onChanged: _noop,
                      ),
                      SizedBox(height: 12),
                      CarbonSelect<String>(
                        labelText: 'Invalid',
                        items: _items,
                        value: 'a',
                        invalid: true,
                        invalidText: 'Error message',
                        onChanged: _noop,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });

    testWidgets('open menu across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'select_open',
        containsText: true,
        size: const Size(340, 280),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => TapRegionSurface(
          child: Overlay(
            initialEntries: <OverlayEntry>[
              managedOverlayEntry(
                builder: (BuildContext context) => const Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: SizedBox(
                      width: 300,
                      child: CarbonSelect<String>(
                        labelText: 'Fruit',
                        items: _items,
                        value: 'b',
                        onChanged: _noop,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Down opens the menu on the selection, then highlights the next row.
        afterPump: (WidgetTester tester) async {
          await tester.tap(find.byType(CarbonField));
          await tester.pumpAndSettle();
          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          expect(find.text('Date'), findsOneWidget);
        },
      );
    });

    testWidgets('fluid status icons across themes', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'select_fluid_status',
        containsText: true,
        size: const Size(340, 240),
        builder: (BuildContext context) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => const Center(
                child: SizedBox(
                  width: 300,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      CarbonSelect<String>(
                        labelText: 'Invalid',
                        items: _items,
                        value: 'a',
                        fluid: true,
                        invalid: true,
                        invalidText: 'Error message',
                        onChanged: _noop,
                      ),
                      SizedBox(height: 12),
                      CarbonSelect<String>(
                        labelText: 'Warning',
                        items: _items,
                        value: 'b',
                        fluid: true,
                        warn: true,
                        warnText: 'Warning message',
                        onChanged: _noop,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  });
}

void _noop(String _) {}
