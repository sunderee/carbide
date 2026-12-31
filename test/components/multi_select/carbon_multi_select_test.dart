// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart'
    show SemanticsAction, SemanticsData, SemanticsNode;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/legibility.dart';
import '../../support/overlay_entries.dart';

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
Widget _appHost(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  TextScaler textScaler = TextScaler.noScaling,
}) => WidgetsApp(
  color: const Color(0xFFFFFFFF),
  builder: (BuildContext context, Widget? _) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: textScaler),
    child: Directionality(
      textDirection: direction,
      child: CarbonTheme(
        data: CarbonThemeData.white,
        child: Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              // An opaque page, so a tap beside the picker lands somewhere.
              builder: (BuildContext context) => ColoredBox(
                color: const Color(0xFFFFFFFF),
                child: Center(child: SizedBox(width: 320, child: child)),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

const List<CarbonMultiSelectItem<String>> _items =
    <CarbonMultiSelectItem<String>>[
      CarbonMultiSelectItem<String>(value: 'a', label: 'Apple'),
      CarbonMultiSelectItem<String>(value: 'b', label: 'Banana'),
      CarbonMultiSelectItem<String>(value: 'c', label: 'Cherry'),
      CarbonMultiSelectItem<String>(value: 'd', label: 'Date'),
    ];

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  /// A stateful host that tracks the selection set.
  Widget stateful({
    Set<String> initial = const <String>{},
    bool filterable = false,
    void Function(Set<String>)? sink,
  }) => _host(
    _Tracked(initial: initial, filterable: filterable, onChanged: sink),
  );

  group('anatomy', () {
    testWidgets('title, label, helper, no badge when empty', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(stateful());
      expect(find.text('Fruit'), findsOneWidget);
      expect(find.text('Choose options'), findsOneWidget);
      expect(find.text('Pick some'), findsOneWidget);
      expect(find.byType(CarbonListBoxSelectionCount), findsNothing);
    });

    testWidgets('count badge shows the number selected', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(stateful(initial: <String>{'a', 'b'}));
      expect(find.byType(CarbonListBoxSelectionCount), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('count badge renders the number legibly (not clipped)', (
      WidgetTester tester,
    ) async {
      // Regression: the badge pill clamped its content to an 8px band, clipping
      // the count to an unreadable sliver. `find.text('2')` still passed, so
      // only a render-height check catches it.
      await tester.pumpWidget(stateful(initial: <String>{'a', 'b'}));
      expectTextNotClipped(tester, find.text('2'));
    });
  });

  group('selection', () {
    testWidgets('open shows checkbox rows; tapping toggles', (
      WidgetTester tester,
    ) async {
      Set<String>? last;
      await tester.pumpWidget(stateful(sink: (Set<String> s) => last = s));
      await tester.tap(find.byType(CarbonListBox));
      await tester.pump();
      expect(find.byType(CarbonCheckbox), findsNWidgets(4));
      // The option row owns pointer activation; its checkbox and label
      // ignore pointers, so tap the row rather than the label text.
      await tester.tap(
        find.ancestor(
          of: find.text('Cherry'),
          matching: find.byType(CarbonListBoxMenuItem),
        ),
      );
      await tester.pump();
      expect(last, <String>{'c'});
    });

    testWidgets('clear-all badge empties the selection', (
      WidgetTester tester,
    ) async {
      Set<String>? last;
      await tester.pumpWidget(
        stateful(
          initial: <String>{'a', 'b'},
          sink: (Set<String> s) => last = s,
        ),
      );
      await tester.tap(
        find.descendant(
          of: find.byType(CarbonListBoxSelectionCount),
          matching: find.byType(CarbonIcon),
        ),
      );
      await tester.pump();
      expect(last, <String>{});
    });
  });

  group('row centering (#262)', () {
    Future<void> expectCenteredRows(WidgetTester tester) async {
      await tester.tap(find.byType(CarbonListBox));
      await tester.pump();
      final Finder rows = find.byType(CarbonListBoxMenuItem);
      expect(rows, findsNWidgets(4));
      for (int i = 0; i < 4; i++) {
        final Finder row = rows.at(i);
        final Finder checkbox = find.descendant(
          of: row,
          matching: find.byType(CarbonCheckbox),
        );
        expect(
          tester.getCenter(checkbox).dy,
          moreOrLessEquals(tester.getCenter(row).dy, epsilon: 1),
          reason: 'row $i',
        );
      }
    }

    testWidgets('option checkboxes centre in their menu rows', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(stateful());
      await expectCenteredRows(tester);
    });

    testWidgets('option checkboxes centre in the 64px fluid rows', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonMultiSelect<String>(
            titleText: 'Fruit',
            label: 'Choose fruit',
            fluid: true,
            selectedValues: const <String>{'a'},
            onChanged: (Set<String> _) {},
            items: _items,
          ),
        ),
      );
      await expectCenteredRows(tester);
    });
  });

  group('keyboard', () {
    testWidgets('Down opens; arrows move; Space toggles; Escape closes', (
      WidgetTester tester,
    ) async {
      Set<String>? last;
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _host(
          _Tracked(
            initial: const <String>{},
            onChanged: (Set<String> s) => last = s,
            focusNode: node,
          ),
        ),
      );
      node.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(find.byType(CarbonListBoxMenu), findsOneWidget);
      // Apple highlighted → Down → Banana → Space toggles Banana.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(last, <String>{'b'});
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byType(CarbonListBoxMenu), findsNothing);
    });
  });

  group('filterable', () {
    testWidgets('typing filters the checkbox rows', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(const _Tracked(initial: <String>{}, filterable: true)),
      );
      await tester.enterText(find.byType(EditableText), 'ch');
      await tester.pumpAndSettle();
      expect(find.text('Cherry'), findsOneWidget);
      expect(find.text('Apple'), findsNothing);
    });
  });

  group('filter clear (#459)', () {
    Finder clear() => find.byType(CarbonListBoxSelection);
    Finder menu() => find.byType(CarbonListBoxMenu);
    String query(WidgetTester tester) =>
        tester.widget<EditableText>(find.byType(EditableText)).controller.text;
    FocusNode clearNode(WidgetTester tester) =>
        tester.widget<CarbonListBoxSelection>(clear()).focusNode!;
    CarbonFocusRing ringOf(WidgetTester tester, Finder finder) =>
        tester.widget<CarbonFocusRing>(
          find
              .ancestor(of: finder, matching: find.byType(CarbonFocusRing))
              .first,
        );
    CarbonFocusRing fieldRing(WidgetTester tester) => ringOf(
      tester,
      find.byKey(const ValueKey<String>('carbon-multi-select-filter-row')),
    );
    CarbonFocusRing clearRing(WidgetTester tester) => tester.widget(
      find.descendant(of: clear(), matching: find.byType(CarbonFocusRing)),
    );

    /// Pumps a filterable picker with Apple selected and returns its node.
    Future<FocusNode> pumpFilterable(
      WidgetTester tester, {
      void Function(Set<String>)? onChanged,
    }) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _appHost(
          _Tracked(
            initial: const <String>{'a'},
            filterable: true,
            focusNode: node,
            onChanged: onChanged,
          ),
        ),
      );
      return node;
    }

    testWidgets('typing shows the X; activating clears only the query', (
      WidgetTester tester,
    ) async {
      int changes = 0;
      final FocusNode node = await pumpFilterable(
        tester,
        onChanged: (_) => changes++,
      );
      expect(clear(), findsNothing);
      await tester.enterText(find.byType(EditableText), 'an');
      await tester.pump();
      expect(clear(), findsOneWidget);
      expect(find.text('Cherry'), findsNothing);

      await tester.tap(clear());
      await tester.pump();
      expect(query(tester), isEmpty);
      expect(clear(), findsNothing);
      expect(changes, 0);
      expect(find.text('1'), findsOneWidget);
      expect(node.hasPrimaryFocus, isTrue);
      expect(menu(), findsOneWidget);
      expect(find.text('Cherry'), findsOneWidget);
    });

    testWidgets('activating the X keeps a closed menu closed', (
      WidgetTester tester,
    ) async {
      final FocusNode node = await pumpFilterable(tester);
      await tester.enterText(find.byType(EditableText), 'an');
      await tester.pump();
      await tester.tapAt(const Offset(4, 4));
      await tester.pump();
      expect(menu(), findsNothing);
      expect(clear(), findsOneWidget);
      await tester.tap(clear());
      await tester.pump();
      expect(query(tester), isEmpty);
      expect(menu(), findsNothing);
      expect(node.hasPrimaryFocus, isTrue);
    });

    // Also runs in the PR Chrome subset, where the editor blurs on any
    // pointer down outside its tap region.
    testWidgets(
      'a mouse press moves focus to the X and keeps the menu and query; '
      'release returns focus to the input',
      (WidgetTester tester) async {
        int changes = 0;
        final FocusNode node = await pumpFilterable(
          tester,
          onChanged: (_) => changes++,
        );
        await tester.enterText(find.byType(EditableText), 'an');
        await tester.pump();
        expect(clearRing(tester).visible, isFalse);

        final TestGesture gesture = await tester.startGesture(
          tester.getCenter(clear()),
          kind: PointerDeviceKind.mouse,
        );
        addTearDown(gesture.removePointer);
        await tester.pump();
        expect(clearNode(tester).hasPrimaryFocus, isTrue);
        expect(node.hasFocus, isFalse);
        expect(menu(), findsOneWidget);
        expect(query(tester), 'an');
        expect(clearRing(tester).visible, isTrue);
        expect(fieldRing(tester).visible, isTrue);

        await gesture.up();
        await tester.pump();
        expect(query(tester), isEmpty);
        expect(node.hasPrimaryFocus, isTrue);
        expect(menu(), findsOneWidget);
        expect(fieldRing(tester).visible, isTrue);
        expect(changes, 0);
      },
      variant: TargetPlatformVariant.desktop(),
    );

    testWidgets('a touch press keeps the menu, the query and input focus', (
      WidgetTester tester,
    ) async {
      final FocusNode node = await pumpFilterable(tester);
      await tester.enterText(find.byType(EditableText), 'an');
      await tester.pump();
      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(clear()),
      );
      await tester.pump();
      expect(menu(), findsOneWidget);
      expect(query(tester), 'an');
      expect(node.hasPrimaryFocus, isTrue);
      await gesture.up();
      await tester.pump();
      expect(query(tester), isEmpty);
      expect(menu(), findsOneWidget);
    });

    testWidgets(
      'a cancelled press leaves focus on the X; Enter clears the query',
      (WidgetTester tester) async {
        int changes = 0;
        final FocusNode node = await pumpFilterable(
          tester,
          onChanged: (_) => changes++,
        );
        await tester.enterText(find.byType(EditableText), 'an');
        await tester.pump();
        final TestGesture gesture = await tester.startGesture(
          tester.getCenter(clear()),
          kind: PointerDeviceKind.mouse,
        );
        addTearDown(gesture.removePointer);
        await gesture.moveBy(const Offset(-120, 0));
        await gesture.up();
        await tester.pump();
        expect(clearNode(tester).hasPrimaryFocus, isTrue);
        expect(query(tester), 'an');
        expect(menu(), findsOneWidget);

        // The X claims Enter before the field could toggle the highlighted
        // row.
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(query(tester), isEmpty);
        expect(node.hasPrimaryFocus, isTrue);
        expect(menu(), findsOneWidget);
        expect(changes, 0);
      },
      variant: TargetPlatformVariant.desktop(),
    );

    testWidgets('Escape clears the query as it closes; a closed Escape '
        'reaches the ancestor and keeps the selection', (
      WidgetTester tester,
    ) async {
      int changes = 0;
      int ancestorEscapes = 0;
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _appHost(
          Focus(
            onKeyEvent: (FocusNode _, KeyEvent event) {
              if (event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.escape) {
                ancestorEscapes++;
              }
              return KeyEventResult.ignored;
            },
            child: _Tracked(
              initial: const <String>{'a'},
              filterable: true,
              focusNode: node,
              onChanged: (_) => changes++,
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(EditableText), 'an');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(menu(), findsNothing);
      expect(query(tester), isEmpty);
      expect(clear(), findsNothing);
      expect(node.hasPrimaryFocus, isTrue);
      expect(ancestorEscapes, 0);

      await tester.enterText(find.byType(EditableText), 'ch');
      await tester.pump();
      await tester.tapAt(const Offset(4, 4));
      await tester.pump();
      expect(menu(), findsNothing);
      // In a browser the outside tap also blurs the editor.
      node.requestFocus();
      await tester.pump();
      expect(menu(), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(ancestorEscapes, 1);
      expect(query(tester), 'ch');
      expect(changes, 0);
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('shows only while the picker is interactive', (
      WidgetTester tester,
    ) async {
      // (disabled, readOnly, invalid, callback)
      final ValueNotifier<(bool, bool, bool, bool)> state =
          ValueNotifier<(bool, bool, bool, bool)>((false, false, false, true));
      addTearDown(state.dispose);
      await tester.pumpWidget(
        _appHost(
          ValueListenableBuilder<(bool, bool, bool, bool)>(
            valueListenable: state,
            builder:
                (
                  BuildContext context,
                  (bool, bool, bool, bool) flags,
                  Widget? _,
                ) => CarbonMultiSelect<String>(
                  titleText: 'Fruit',
                  label: 'Choose options',
                  items: _items,
                  filterable: true,
                  disabled: flags.$1,
                  readOnly: flags.$2,
                  invalid: flags.$3,
                  invalidText: flags.$3 ? 'Required' : null,
                  onChanged: flags.$4 ? _noop : null,
                ),
          ),
        ),
      );
      await tester.enterText(find.byType(EditableText), 'an');
      await tester.pump();
      expect(clear(), findsOneWidget);
      for (final (bool, bool, bool, bool) inert in <(bool, bool, bool, bool)>[
        (false, true, false, true),
        (true, false, false, true),
        (false, false, false, false),
        // A read-only invalid picker suppresses its validation (#450).
        (false, true, true, true),
      ]) {
        state.value = inert;
        await tester.pumpAndSettle();
        expect(clear(), findsNothing, reason: '$inert');
      }
      state.value = (false, false, true, true);
      await tester.pumpAndSettle();
      expect(query(tester), 'an');
      expect(clear(), findsOneWidget);
    });

    for (final TextDirection direction in TextDirection.values) {
      testWidgets('reads input, clear, chevron in order (${direction.name})', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _appHost(
            const _Tracked(initial: <String>{'a'}, filterable: true),
            direction: direction,
          ),
        );
        await tester.enterText(find.byType(EditableText), 'an');
        await tester.pump();
        final List<SemanticsData> traversal = <SemanticsData>[
          for (final SemanticsNode node
              in tester.semantics.simulatedAccessibilityTraversal())
            node.getSemanticsData(),
        ];
        final int input = traversal.indexWhere(
          (SemanticsData node) => node.flagsCollection.isTextField,
        );
        final int clearIndex = traversal.indexWhere(
          (SemanticsData node) => node.label == 'Clear filter',
        );
        final int chevron = traversal.indexWhere(
          (SemanticsData node) =>
              node.flagsCollection.isButton &&
              !node.flagsCollection.isTextField &&
              node.label == 'Fruit',
        );
        expect(input, isNonNegative);
        expect(clearIndex, greaterThan(input));
        expect(chevron, greaterThan(clearIndex));
        final SemanticsData clearNode = traversal[clearIndex];
        expect(clearNode.flagsCollection.isButton, isTrue);
        expect(clearNode.hasAction(SemanticsAction.tap), isTrue);

        // The row mirrors in RTL; traversal follows reading order.
        final double editor = tester.getCenter(find.byType(EditableText)).dx;
        final double x = tester.getCenter(clear()).dx;
        final double icon = tester
            .getCenter(find.byType(CarbonListBoxMenuIcon))
            .dx;
        if (direction == TextDirection.ltr) {
          expect(editor < x && x < icon, isTrue);
        } else {
          expect(editor > x && x > icon, isTrue);
        }
        handle.dispose();
      });
    }

    testWidgets('meets the guidelines with the clear control visible', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          const CarbonMultiSelect<String>(
            titleText: 'Fruit',
            label: 'Choose options',
            items: _items,
            filterable: true,
            size: CarbonFieldSize.lg,
            onChanged: _noop,
          ),
        ),
      );
      await tester.enterText(find.byType(EditableText), 'an');
      await tester.pump();
      expect(clear(), findsOneWidget);
      // The clear control is Carbon's 24x24 `.cds--list-box__selection`
      // button, below the 48dp target, so this keeps the label gate only.
      // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/list-box/_list-box.scss
      await expectA11y(tester, tapTargets: false);
      handle.dispose();
    });

    for (final double scale in <double>[1.3, 2]) {
      for (final bool fluid in <bool>[false, true]) {
        testWidgets('scales with the clear control visible '
            '(${scale}x, fluid=$fluid)', (WidgetTester tester) async {
          await tester.binding.setSurfaceSize(const Size(800, 1200));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          await tester.pumpWidget(
            _appHost(
              CarbonMultiSelect<String>(
                titleText: 'Fruit',
                label: 'Choose options',
                items: _items,
                filterable: true,
                fluid: fluid,
                selectedValues: const <String>{'a'},
                onChanged: _noop,
              ),
              textScaler: TextScaler.linear(scale),
            ),
          );
          await tester.enterText(find.byType(EditableText), 'gy');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expectNoClippedTextAtScale(tester, scale);
          final Rect field = tester.getRect(
            find.byKey(
              const ValueKey<String>('carbon-multi-select-filter-row'),
            ),
          );
          final Rect x = tester.getRect(clear());
          final Rect chevron = tester.getRect(
            find.byType(CarbonListBoxMenuIcon),
          );
          expect(x.size, const Size(24, 24));
          expect(x.top, greaterThanOrEqualTo(field.top));
          expect(x.bottom, lessThanOrEqualTo(field.bottom));
          expect(
            x.left,
            greaterThan(tester.getRect(find.byType(EditableText)).right),
          );
          expect(x.right, lessThan(chevron.left));
          expect(x.center.dy, moreOrLessEquals(chevron.center.dy));
        });
      }
    }
  });

  group('semantics', () {
    testWidgets('field is a button carrying the title', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(stateful(initial: <String>{'a'}));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Fruit')),
        isSemantics(label: 'Fruit', isButton: true, value: 'Apple'),
      );
      handle.dispose();
    });

    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      // The md trigger is 40px (_list-box.scss layout.use('size',
      // $default: 'md')) — below the 48dp android guideline, so pump the
      // real lg (48px) variant instead.
      await tester.pumpWidget(
        _host(
          const CarbonMultiSelect<String>(
            titleText: 'Fruit',
            label: 'Choose options',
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
    testWidgets('filter clear across themes (#459)', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'multi_select_filter_clear',
        containsText: true,
        size: const Size(340, 220),
        builder: (BuildContext context) => TapRegionSurface(
          child: Overlay(
            initialEntries: <OverlayEntry>[
              managedOverlayEntry(
                // Transparent but hit-testable, so the outside tap that
                // closes the menus reaches the tap-region surface.
                builder: (BuildContext context) => const ColoredBox(
                  color: Color(0x00000000),
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: 300,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            CarbonMultiSelect<String>(
                              titleText: 'Filter text',
                              label: 'Choose options',
                              items: _items,
                              filterable: true,
                              selectedValues: <String>{'b', 'd'},
                              onChanged: _noop,
                            ),
                            SizedBox(height: 16),
                            CarbonMultiSelect<String>(
                              titleText: 'Clear focused',
                              label: 'Choose options',
                              items: _items,
                              filterable: true,
                              onChanged: _noop,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        afterPump: (WidgetTester tester) async {
          await tester.enterText(find.byType(EditableText).first, 'an');
          await tester.pump();
          await tester.enterText(find.byType(EditableText).last, 'ch');
          await tester.pump();
          // Close both menus, then focus the second X: no editor holds focus,
          // so no caret is captured.
          await tester.tapAt(const Offset(4, 4));
          await tester.pump();
          tester
              .widget<CarbonListBoxSelection>(
                find.byType(CarbonListBoxSelection).last,
              )
              .focusNode!
              .requestFocus();
          await tester.pumpAndSettle();
          expect(find.byType(CarbonListBoxMenu), findsNothing);
          expect(find.byType(CarbonListBoxSelection), findsNWidgets(2));
        },
      );
    });

    testWidgets('states across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'multi_select_states',
        containsText: true,
        size: const Size(340, 220),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => const Center(
          child: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CarbonMultiSelect<String>(
                  titleText: 'Empty',
                  label: 'Choose options',
                  items: _items,
                  onChanged: _noop,
                ),
                SizedBox(height: 12),
                CarbonMultiSelect<String>(
                  titleText: 'Selected',
                  label: 'Choose options',
                  items: _items,
                  selectedValues: <String>{'a', 'b', 'c'},
                  onChanged: _noop,
                ),
              ],
            ),
          ),
        ),
      );
    });

    testWidgets('open menu across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'multi_select_open',
        containsText: true,
        size: const Size(320, 280),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => const Padding(
                padding: EdgeInsets.all(12),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: 280,
                    child: CarbonMultiSelect<String>(
                      titleText: 'Fruit',
                      label: 'Choose options',
                      items: _items,
                      selectedValues: <String>{'b', 'd'},
                      onChanged: _noop,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        afterPump: (WidgetTester tester) async {
          await tester.tap(find.byType(CarbonListBox));
          await tester.pumpAndSettle();
        },
      );
    });
  });
}

void _noop(Set<String> _) {}

/// A small stateful wrapper that owns the selection set for interaction tests.
class _Tracked extends StatefulWidget {
  const _Tracked({
    required this.initial,
    this.filterable = false,
    this.onChanged,
    this.focusNode,
  });

  final Set<String> initial;
  final bool filterable;
  final void Function(Set<String>)? onChanged;
  final FocusNode? focusNode;

  @override
  State<_Tracked> createState() => _TrackedState();
}

class _TrackedState extends State<_Tracked> {
  late Set<String> _selected = widget.initial;

  @override
  Widget build(BuildContext context) => CarbonMultiSelect<String>(
    titleText: 'Fruit',
    label: 'Choose options',
    helperText: 'Pick some',
    items: _items,
    selectedValues: _selected,
    filterable: widget.filterable,
    filterPlaceholder: 'Filter…',
    focusNode: widget.focusNode,
    onChanged: (Set<String> s) {
      setState(() => _selected = s);
      widget.onChanged?.call(s);
    },
  );
}
