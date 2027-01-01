// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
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

/// A [WidgetsApp] host: unlike [_host], it installs the tap-region surface
/// that outside-tap dismissal and the editor's outside-tap blur rely on.
Widget _appHost(Widget child) => WidgetsApp(
  color: const Color(0xFFFFFFFF),
  builder: (BuildContext context, Widget? _) =>
      ColoredBox(color: const Color(0xFFFFFFFF), child: _host(child)),
);

const List<CarbonComboBoxItem<String>> _items = <CarbonComboBoxItem<String>>[
  CarbonComboBoxItem<String>(value: 'a', label: 'Apple'),
  CarbonComboBoxItem<String>(value: 'b', label: 'Banana'),
  CarbonComboBoxItem<String>(value: 'c', label: 'Cherry'),
  CarbonComboBoxItem<String>(value: 'd', label: 'Date'),
];

void main() {
  final CarbonThemeData theme = CarbonThemeData.white;

  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  Widget combo({
    String? value,
    ValueChanged<String?>? onChanged = _noop,
    String? helperText,
    bool invalid = false,
    String? invalidText,
    bool warn = false,
    String? warnText,
    bool disabled = false,
    FocusNode? focusNode,
  }) => _host(
    CarbonComboBox<String>(
      titleText: 'Fruit',
      placeholder: 'Filter…',
      items: _items,
      selectedItem: value,
      onChanged: onChanged,
      helperText: helperText,
      invalid: invalid,
      invalidText: invalidText,
      warn: warn,
      warnText: warnText,
      disabled: disabled,
      focusNode: focusNode,
    ),
  );

  group('anatomy', () {
    testWidgets('title, placeholder, editable input', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(combo(helperText: 'Pick one'));
      expect(find.text('Fruit'), findsOneWidget);
      expect(find.text('Filter…'), findsOneWidget);
      expect(find.text('Pick one'), findsOneWidget);
      expect(find.byType(EditableText), findsOneWidget);
    });

    testWidgets('selected value seeds the field text', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(combo(value: 'b'));
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'Banana',
      );
    });
  });

  group('filtering', () {
    testWidgets('typing opens the menu and filters options', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(combo());
      await tester.enterText(find.byType(EditableText), 'ch');
      await tester.pump();
      expect(find.byType(CarbonListBoxMenu), findsOneWidget);
      expect(find.text('Cherry'), findsOneWidget);
      expect(find.text('Apple'), findsNothing);
      expect(find.text('Banana'), findsNothing);
    });

    testWidgets('selecting a filtered item fills the field and reports it', (
      WidgetTester tester,
    ) async {
      String? chosen;
      await tester.pumpWidget(combo(onChanged: (String? v) => chosen = v));
      await tester.enterText(find.byType(EditableText), 'ch');
      await tester.pump();
      await tester.tap(find.text('Cherry'));
      await tester.pump();
      expect(chosen, 'c');
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'Cherry',
      );
      expect(find.byType(CarbonListBoxMenu), findsNothing);
    });
  });

  group('clear', () {
    testWidgets('clear control resets the value and reopens', (
      WidgetTester tester,
    ) async {
      String? chosen = 'b';
      await tester.pumpWidget(
        combo(value: 'b', onChanged: (String? v) => chosen = v),
      );
      // The clear (X) selection control is shown when there is text.
      expect(find.byType(CarbonListBoxSelection), findsOneWidget);
      await tester.tap(find.byType(CarbonListBoxSelection));
      await tester.pump();
      expect(chosen, isNull);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        '',
      );
    });
  });

  // Also runs in the PR Chrome subset, where the editor blurs on any pointer
  // down outside its tap region.
  group('clear focus (#504)', () {
    Finder clear() => find.byType(CarbonListBoxSelection);
    Finder menu() => find.byType(CarbonListBoxMenu);
    String text(WidgetTester tester) =>
        tester.widget<EditableText>(find.byType(EditableText)).controller.text;
    FocusNode clearNode(WidgetTester tester) =>
        tester.widget<CarbonListBoxSelection>(clear()).focusNode!;
    bool clearRing(WidgetTester tester) => tester
        .widget<CarbonFocusRing>(
          find.descendant(of: clear(), matching: find.byType(CarbonFocusRing)),
        )
        .visible;
    bool fieldRing(WidgetTester tester) => tester
        .widget<CarbonFocusRing>(
          find
              .ancestor(
                of: find.byType(CarbonListBoxMenuIcon),
                matching: find.byType(CarbonFocusRing),
              )
              .first,
        )
        .visible;

    /// Pumps a combo box holding Banana beside another focusable control.
    Future<({FocusNode input, FocusNode other, List<String?> changes})>
    pumpCombo(WidgetTester tester) async {
      final FocusNode input = FocusNode();
      final FocusNode other = FocusNode();
      addTearDown(input.dispose);
      addTearDown(other.dispose);
      final List<String?> changes = <String?>[];
      await tester.pumpWidget(
        _appHost(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Focus(focusNode: other, child: const SizedBox(height: 8)),
              _Tracked(focusNode: input, onChanged: changes.add),
            ],
          ),
        ),
      );
      return (input: input, other: other, changes: changes);
    }

    Future<TestGesture> press(WidgetTester tester) async {
      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(clear()),
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(gesture.removePointer);
      await tester.pump();
      return gesture;
    }

    Future<void> cancelledPress(WidgetTester tester) async {
      final TestGesture gesture = await press(tester);
      await gesture.moveBy(const Offset(-120, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(clearNode(tester).hasPrimaryFocus, isTrue);
    }

    Future<void> focus(WidgetTester tester, FocusNode node) async {
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(node.hasPrimaryFocus, isTrue);
    }

    testWidgets(
      'a mouse press focuses the X and keeps the menu and value; release '
      'clears and returns focus to the input',
      (WidgetTester tester) async {
        final (:input, other: _, :changes) = await pumpCombo(tester);
        await focus(tester, input);
        expect(menu(), findsOneWidget);
        expect(clearRing(tester), isFalse);

        final TestGesture gesture = await press(tester);
        expect(clearNode(tester).hasPrimaryFocus, isTrue);
        expect(input.hasFocus, isFalse);
        expect(clearRing(tester), isTrue);
        expect(fieldRing(tester), isTrue);
        expect(menu(), findsOneWidget);
        expect(text(tester), 'Banana');
        expect(changes, isEmpty);

        await gesture.up();
        await tester.pumpAndSettle();
        expect(changes, <String?>[null]);
        expect(text(tester), isEmpty);
        expect(clear(), findsNothing);
        expect(input.hasPrimaryFocus, isTrue);
        expect(fieldRing(tester), isTrue);
        expect(menu(), findsOneWidget);
      },
      variant: TargetPlatformVariant.desktop(),
    );

    testWidgets('a touch press leaves focus in the input', (
      WidgetTester tester,
    ) async {
      final (:input, other: _, :changes) = await pumpCombo(tester);
      await focus(tester, input);
      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(clear()),
      );
      await tester.pump();
      expect(input.hasPrimaryFocus, isTrue);
      expect(menu(), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(changes, <String?>[null]);
      expect(input.hasPrimaryFocus, isTrue);
    });

    for (final LogicalKeyboardKey key in <LogicalKeyboardKey>[
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.space,
    ]) {
      testWidgets(
        'a cancelled press keeps the open menu; ${key.debugName} then clears',
        (WidgetTester tester) async {
          final (:input, other: _, :changes) = await pumpCombo(tester);
          await focus(tester, input);
          await cancelledPress(tester);
          expect(menu(), findsOneWidget);
          expect(text(tester), 'Banana');
          expect(changes, isEmpty);

          // The X claims the key before the field could select the
          // highlighted option.
          await pressKey(tester, key);
          expect(changes, <String?>[null]);
          expect(text(tester), isEmpty);
          expect(input.hasPrimaryFocus, isTrue);
          expect(menu(), findsOneWidget);
        },
        variant: TargetPlatformVariant.desktop(),
      );
    }

    testWidgets(
      'a dismissed menu stays closed through a cancelled press and the '
      'return to the input',
      (WidgetTester tester) async {
        final (:input, :other, :changes) = await pumpCombo(tester);
        await focus(tester, input);
        await pressKey(tester, LogicalKeyboardKey.escape);
        expect(menu(), findsNothing);

        await cancelledPress(tester);
        expect(menu(), findsNothing);
        expect(fieldRing(tester), isTrue);
        await focus(tester, input);
        expect(menu(), findsNothing);

        // Leaving from the X ends the session, so entering opens again.
        await cancelledPress(tester);
        await focus(tester, other);
        expect(fieldRing(tester), isFalse);
        await focus(tester, input);
        expect(menu(), findsOneWidget);
        expect(changes, isEmpty);
      },
      variant: TargetPlatformVariant.desktop(),
    );

    testWidgets('activating the X opens a dismissed menu', (
      WidgetTester tester,
    ) async {
      final (:input, other: _, :changes) = await pumpCombo(tester);
      await focus(tester, input);
      await pressKey(tester, LogicalKeyboardKey.escape);
      await cancelledPress(tester);
      await pressKey(tester, LogicalKeyboardKey.enter);
      expect(changes, <String?>[null]);
      expect(input.hasPrimaryFocus, isTrue);
      expect(menu(), findsOneWidget);
    });

    testWidgets('dismissing the menu from the X keeps it closed', (
      WidgetTester tester,
    ) async {
      final (:input, other: _, :changes) = await pumpCombo(tester);
      await focus(tester, input);
      await cancelledPress(tester);
      await pressKey(tester, LogicalKeyboardKey.escape);
      expect(menu(), findsNothing);
      await focus(tester, input);
      expect(menu(), findsNothing);

      // Choosing an option while the X holds focus also closes for good.
      await pressKey(tester, LogicalKeyboardKey.arrowDown);
      await cancelledPress(tester);
      expect(menu(), findsOneWidget);
      await tester.tap(find.text('Cherry'));
      await tester.pumpAndSettle();
      expect(changes, <String?>['c']);
      expect(input.hasPrimaryFocus, isTrue);
      expect(menu(), findsNothing);
    });

    testWidgets('a press on an unfocused field does not open the menu; '
        'entering the input still does', (WidgetTester tester) async {
      final (:input, other: _, changes: _) = await pumpCombo(tester);
      await cancelledPress(tester);
      expect(menu(), findsNothing);
      expect(fieldRing(tester), isTrue);
      await focus(tester, input);
      expect(menu(), findsOneWidget);
    });

    testWidgets('a menu that never opened stays closed on the return', (
      WidgetTester tester,
    ) async {
      final (:input, other: _, changes: _) = await pumpCombo(tester);
      final _TrackedState field = tester.state(find.byType(_Tracked));
      // Focusing a read-only field opens nothing.
      field.update(readOnly: true);
      await tester.pumpAndSettle();
      await focus(tester, input);
      field.update(readOnly: false);
      await tester.pumpAndSettle();
      expect(input.hasPrimaryFocus, isTrue);
      expect(menu(), findsNothing);
      await cancelledPress(tester);
      await focus(tester, input);
      expect(menu(), findsNothing);
      // Re-enabling the field on the web reattaches its editor, which can count
      // as entering the field and open the menu before the press.
    }, skip: kIsWeb);

    testWidgets('removing the focused X returns focus to the input', (
      WidgetTester tester,
    ) async {
      final (:input, other: _, :changes) = await pumpCombo(tester);
      await focus(tester, input);
      await pressKey(tester, LogicalKeyboardKey.escape);
      await cancelledPress(tester);
      tester.state<_TrackedState>(find.byType(_Tracked)).select(null);
      await tester.pumpAndSettle();
      expect(clear(), findsNothing);
      expect(input.hasPrimaryFocus, isTrue);
      expect(menu(), findsNothing);
      expect(changes, isEmpty);
    });

    testWidgets('exposes the X as a labelled button', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpCombo(tester);
      expect(
        tester.getSemantics(clear()),
        isSemantics(
          label: 'Clear selection',
          isButton: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });
  });

  group('keyboard', () {
    testWidgets('field taps stay inside the open menu session', (
      WidgetTester tester,
    ) async {
      final FocusNode focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        TapRegionSurface(
          child: ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: combo(focusNode: focus),
          ),
        ),
      );
      focus.requestFocus();
      await tester.pumpAndSettle();
      expect(find.byType(CarbonListBoxMenu), findsOneWidget);
      await tester.tap(find.byType(EditableText));
      await tester.pumpAndSettle();
      expect(find.byType(CarbonListBoxMenu), findsOneWidget);
      expect(focus.hasFocus, isTrue);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byType(CarbonListBoxMenu), findsNothing);
    });

    testWidgets('Down opens; arrows move; Enter selects highlighted', (
      WidgetTester tester,
    ) async {
      String? chosen;
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        combo(onChanged: (String? v) => chosen = v, focusNode: node),
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      // Focusing opens the menu.
      expect(find.byType(CarbonListBoxMenu), findsOneWidget);
      // Apple highlighted → Down → Banana → Enter.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(chosen, 'b');
    });

    testWidgets('Escape closes, then preserves the committed value', (
      WidgetTester tester,
    ) async {
      String? chosen = 'a';
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        combo(
          value: 'a',
          onChanged: (String? v) => chosen = v,
          focusNode: node,
        ),
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      // First Escape closes the (focus-opened) menu.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byType(CarbonListBoxMenu), findsNothing);
      // A closed popup leaves Escape for an ancestor and preserves the value.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(chosen, 'a');
      expect(find.byType(CarbonListBoxMenu), findsNothing);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'Apple',
      );
    });
  });

  group('validation + semantics', () {
    testWidgets('invalid shows the error message', (WidgetTester tester) async {
      await tester.pumpWidget(
        combo(invalid: true, invalidText: 'Required', helperText: 'Optional'),
      );
      expect(find.text('Required'), findsOneWidget);
      expect(find.text('Optional'), findsNothing);
      expect(
        tester.widget<Text>(find.text('Required')).style!.color,
        theme.textError,
      );
    });

    testWidgets('exposes a text field with its title', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(combo());
      expect(
        tester.getSemantics(find.byType(EditableText)),
        isSemantics(label: 'Fruit', isTextField: true),
      );
      expect(
        tester.getSemantics(find.byType(CarbonListBoxMenuIcon)),
        isSemantics(label: 'Fruit', isButton: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.byType(EditableText)).id,
        isNot(tester.getSemantics(find.byType(CarbonListBoxMenuIcon)).id),
      );
      handle.dispose();
    });

    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      // The md field is 40px (_list-box.scss layout.use('size',
      // $default: 'md')) — below the 48dp android guideline, so pump the
      // real lg (48px) variant instead.
      await tester.pumpWidget(
        _host(
          const CarbonComboBox<String>(
            titleText: 'Fruit',
            placeholder: 'Filter…',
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
    testWidgets('states across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'combo_box_states',
        containsText: true,
        size: const Size(340, 280),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => const Center(
          child: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CarbonComboBox<String>(
                  titleText: 'Empty',
                  placeholder: 'Filter…',
                  items: _items,
                  onChanged: _noop,
                ),
                SizedBox(height: 12),
                CarbonComboBox<String>(
                  titleText: 'Selected',
                  items: _items,
                  selectedItem: 'b',
                  onChanged: _noop,
                ),
                SizedBox(height: 12),
                CarbonComboBox<String>(
                  titleText: 'Invalid',
                  placeholder: 'Filter…',
                  items: _items,
                  invalid: true,
                  invalidText: 'Required',
                  onChanged: _noop,
                ),
              ],
            ),
          ),
        ),
      );
    });

    testWidgets('focused clear control across themes (#504)', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'combo_box_clear_focus',
        containsText: true,
        size: const Size(340, 120),
        builder: (BuildContext context) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => const Center(
                child: SizedBox(
                  width: 300,
                  child: CarbonComboBox<String>(
                    titleText: 'Clear focused',
                    items: _items,
                    selectedItem: 'b',
                    onChanged: _noop,
                  ),
                ),
              ),
            ),
          ],
        ),
        // The input never takes focus, so the menu stays closed and no caret
        // is captured.
        afterPump: (WidgetTester tester) async {
          tester
              .widget<CarbonListBoxSelection>(
                find.byType(CarbonListBoxSelection),
              )
              .focusNode!
              .requestFocus();
          await tester.pumpAndSettle();
          expect(find.byType(CarbonListBoxMenu), findsNothing);
        },
      );
    });

    testWidgets('open menu across themes', (WidgetTester tester) async {
      // The focused field must not capture its caret mid-blink.
      EditableText.debugDeterministicCursor = true;
      addTearDown(() => EditableText.debugDeterministicCursor = false);
      await expectThemeGoldens(
        tester,
        name: 'combo_box_open',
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
                      child: CarbonComboBox<String>(
                        titleText: 'Fruit',
                        items: _items,
                        selectedItem: 'b',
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
          await tester.tap(find.byType(EditableText));
          await tester.pumpAndSettle();
          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          expect(find.text('Date'), findsOneWidget);
        },
      );
    });
  });
}

void _noop(String? _) {}

/// A controlled combo box that starts with Banana selected.
class _Tracked extends StatefulWidget {
  const _Tracked({required this.focusNode, required this.onChanged});

  final FocusNode focusNode;
  final ValueChanged<String?> onChanged;

  @override
  State<_Tracked> createState() => _TrackedState();
}

class _TrackedState extends State<_Tracked> {
  String? _value = 'b';

  bool _readOnly = false;

  void select(String? value) => setState(() => _value = value);

  void update({required bool readOnly}) => setState(() => _readOnly = readOnly);

  @override
  Widget build(BuildContext context) => CarbonComboBox<String>(
    titleText: 'Fruit',
    items: _items,
    selectedItem: _value,
    readOnly: _readOnly,
    focusNode: widget.focusNode,
    onChanged: (String? value) {
      widget.onChanged(value);
      select(value);
    },
  );
}
