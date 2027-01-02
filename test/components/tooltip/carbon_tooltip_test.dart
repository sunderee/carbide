// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/overlay_entries.dart';
import '../../support/popover_surface.dart';
import '../../support/tab_traversal.dart';

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: CarbonTheme(
    data: CarbonThemeData.white,
    child: Overlay(
      initialEntries: <OverlayEntry>[
        managedOverlayEntry(
          builder: (BuildContext context) => Center(child: child),
        ),
      ],
    ),
  ),
);

/// A focusable trigger so the tooltip's focus path can be exercised.
Widget _trigger(FocusNode node) => Focus(
  focusNode: node,
  child: const SizedBox(
    width: 40,
    height: 40,
    child: ColoredBox(color: Color(0xFF8A3FFC)),
  ),
);

const Key _edgeTrigger = ValueKey<String>('edge trigger');

/// The tooltip anchors to its child's own bounds.
const double _edgeOutset = 0;

void main() {
  testWidgets(
    'Escape stays dismissed through ancestor parking and trigger repair',
    (WidgetTester tester) async {
      final FocusNode node = FocusNode();
      final FocusNode other = FocusNode();
      final FocusScopeNode scope = FocusScopeNode();
      addTearDown(node.dispose);
      addTearDown(other.dispose);
      addTearDown(scope.dispose);
      await tester.pumpWidget(
        _host(
          FocusScope(
            node: scope,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CarbonTooltip(label: 'Information', child: _trigger(node)),
                _trigger(other),
              ],
            ),
          ),
        ),
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Information'), findsNothing);
      node.unfocus();
      await tester.pumpAndSettle();
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(find.text('Information'), findsNothing);
      other.requestFocus();
      await tester.pumpAndSettle();
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(find.text('Information'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'visibility callback coordinates changes without duplicate events',
    (WidgetTester tester) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      final List<bool> changes = <bool>[];
      await tester.pumpWidget(
        _host(
          CarbonTooltip(
            label: 'Information',
            onOpenChanged: changes.add,
            child: _trigger(node),
          ),
        ),
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(changes, <bool>[true]);
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(changes, <bool>[true]);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(changes, <bool>[true, false]);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(changes, <bool>[true, false]);
    },
  );

  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('hover', () {
    testWidgets('shows after the enter delay, hides after the leave delay', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonTooltip(
            label: 'Duplicate',
            child: SizedBox(width: 40, height: 40),
          ),
        ),
      );
      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();

      await gesture.moveTo(tester.getCenter(find.byType(CarbonTooltip)));
      await tester.pump();
      // Not yet — still within the 100ms enter delay.
      expect(find.text('Duplicate'), findsNothing);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(); // the popover's deferred show renders next frame.
      expect(find.text('Duplicate'), findsOneWidget);

      await gesture.moveTo(const Offset(500, 500));
      await tester.pump();
      // Still shown during the 300ms leave delay.
      expect(find.text('Duplicate'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 320));
      await tester.pump();
      expect(find.text('Duplicate'), findsNothing);
    });
  });

  group('focus + escape', () {
    testWidgets('focus shows immediately; Escape hides', (
      WidgetTester tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _host(CarbonTooltip(label: 'Info', child: _trigger(node))),
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(find.text('Info'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Info'), findsNothing);
    });
  });

  group('keyboard', () {
    testWidgets('Tab moves the tooltip between triggers', (
      WidgetTester tester,
    ) async {
      final FocusNode first = FocusNode();
      final FocusNode second = FocusNode();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await tester.pumpWidget(
        _host(
          tabTraversal(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CarbonTooltip(label: 'First', child: _trigger(first)),
                CarbonTooltip(label: 'Second', child: _trigger(second)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.tab);
      expect(first.hasPrimaryFocus, isTrue);
      expect(find.text('First'), findsOneWidget);
      await pressKey(tester, LogicalKeyboardKey.tab);
      expect(second.hasPrimaryFocus, isTrue);
      expect(find.text('First'), findsNothing);
      expect(find.text('Second'), findsOneWidget);
      await pressKey(tester, LogicalKeyboardKey.escape);
      expect(find.text('Second'), findsNothing);
      expect(second.hasPrimaryFocus, isTrue);
    });
  });

  group('edge flip', () {
    // A trigger parked at the requested side has no room there, so autoAlign
    // moves the surface to the opposite side and keeps the Start/End edge.
    for (final CarbonPopoverAlignment align in CarbonPopoverAlignment.values) {
      for (final bool autoAlign in <bool>[true, false]) {
        testWidgets('${align.name} with autoAlign=$autoAlign', (
          WidgetTester tester,
        ) async {
          final String name = align.name;
          final Alignment edge = name.startsWith('top')
              ? Alignment.topCenter
              : name.startsWith('bottom')
              ? Alignment.bottomCenter
              : name.startsWith('left')
              ? Alignment.centerLeft
              : Alignment.centerRight;
          await tester.pumpWidget(
            _host(
              SizedBox.expand(
                child: Align(
                  alignment: edge,
                  child: CarbonTooltip(
                    label: 'Information',
                    align: align,
                    autoAlign: autoAlign,
                    defaultOpen: true,
                    child: const SizedBox.square(
                      key: _edgeTrigger,
                      dimension: 40,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final Rect trigger = tester.getRect(find.byKey(_edgeTrigger));
          final Rect surface = tester.getRect(
            find
                .ancestor(
                  of: find.text('Information'),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          );
          final bool vertical = edge.x == 0;
          final bool before = vertical ? edge.y < 0 : edge.x < 0;
          // Unflipped, the surface leaves the viewport on the requested side.
          if (vertical) {
            before == autoAlign
                ? expect(surface.top, greaterThanOrEqualTo(trigger.bottom))
                : expect(surface.bottom, lessThanOrEqualTo(trigger.top));
          } else {
            before == autoAlign
                ? expect(surface.left, greaterThanOrEqualTo(trigger.right))
                : expect(surface.right, lessThanOrEqualTo(trigger.left));
          }
          final (double surfaceStart, double surfaceEnd) = vertical
              ? (surface.left, surface.right)
              : (surface.top, surface.bottom);
          final (double triggerStart, double triggerEnd) = vertical
              ? (trigger.left - _edgeOutset, trigger.right + _edgeOutset)
              : (trigger.top - _edgeOutset, trigger.bottom + _edgeOutset);
          if (name.endsWith('Start')) {
            expect(surfaceStart, closeTo(triggerStart, 0.01));
          } else if (name.endsWith('End')) {
            expect(surfaceEnd, closeTo(triggerEnd, 0.01));
          } else {
            expect(
              surfaceStart + surfaceEnd,
              closeTo(triggerStart + triggerEnd, 0.01),
            );
          }
        });
      }
    }
  });

  group('geometry (_tooltip.scss)', () {
    Future<void> pump(WidgetTester tester, CarbonTooltip tooltip) async {
      await tester.pumpWidget(_host(tooltip));
      await tester.pumpAndSettle();
    }

    const Widget trigger = SizedBox.square(key: _edgeTrigger, dimension: 48);
    final Finder label = find.text('Label');

    testWidgets('the standard bubble has 16px padding, a 12px offset and no '
        'shadow (#600, #601)', (WidgetTester tester) async {
      await pump(
        tester,
        const CarbonTooltip(label: 'Label', defaultOpen: true, child: trigger),
      );
      final Rect surface = tester.getRect(popoverSurface(label));
      expect(surface.height, closeTo(52, 0.5));
      expect(tester.getRect(label).left - surface.left, 16);
      expect(
        gapBetween(surface, tester.getRect(find.byKey(_edgeTrigger))),
        closeTo(12, 0.01),
      );
      expect(popoverDecoration(tester, label).boxShadow, isNull);
      expect(
        tester.widget<Text>(label).style?.height,
        CarbonTypeStyles.body01.height,
      );
    });

    for (final CarbonPopoverAlignment align in CarbonPopoverAlignment.values) {
      for (final bool autoAlign in <bool>[false, true]) {
        testWidgets('the icon bubble is compact with its caret attached: '
            '${align.name}, autoAlign=$autoAlign (#535)', (
          WidgetTester tester,
        ) async {
          await pump(
            tester,
            CarbonTooltip.icon(
              label: 'Label',
              align: align,
              autoAlign: autoAlign,
              defaultOpen: true,
              child: trigger,
            ),
          );
          expectIconTooltip(
            tester,
            bubble: label,
            trigger: find.byKey(_edgeTrigger),
          );
          final Rect surface = tester.getRect(popoverSurface(label));
          final Rect caret = tester.getRect(
            find.byWidgetPredicate(
              (Widget widget) =>
                  widget is CustomPaint &&
                  (widget.size == const Size(8, 4) ||
                      widget.size == const Size(4, 8)),
            ),
          );
          expect(gapBetween(surface, caret), closeTo(0, 0.01));
          // Along the edge it touches, the caret stays within the surface.
          final bool vertical =
              align.name.startsWith('top') || align.name.startsWith('bottom');
          expect(
            vertical ? caret.left : caret.top,
            greaterThanOrEqualTo(
              (vertical ? surface.left : surface.top) - 0.01,
            ),
          );
          expect(
            vertical ? caret.right : caret.bottom,
            lessThanOrEqualTo(
              (vertical ? surface.right : surface.bottom) + 0.01,
            ),
          );
        });
      }
    }

    testWidgets('padding replaces the default', (WidgetTester tester) async {
      await pump(
        tester,
        const CarbonTooltip.icon(
          label: 'Label',
          padding: EdgeInsets.all(16),
          defaultOpen: true,
          child: trigger,
        ),
      );
      expect(tester.getSize(popoverSurface(label)).height, closeTo(50, 0.5));
    });
  });

  group('triggerFocused', () {
    testWidgets('opens and closes with the containing control', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<bool> focused = ValueNotifier<bool>(true);
      final ValueNotifier<bool> replacement = ValueNotifier<bool>(false);
      addTearDown(focused.dispose);
      addTearDown(replacement.dispose);
      final List<bool> changes = <bool>[];
      Widget build(ValueNotifier<bool>? source) => Directionality(
        textDirection: TextDirection.ltr,
        child: CarbonTheme(
          data: CarbonThemeData.white,
          child: Overlay.wrap(
            child: Center(
              child: CarbonTooltip(
                label: 'Information',
                triggerFocused: source,
                onOpenChanged: changes.add,
                child: const SizedBox(width: 40, height: 40),
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(build(focused));
      await tester.pumpAndSettle();
      expect(find.text('Information'), findsOneWidget);

      focused.value = false;
      await tester.pumpAndSettle();
      expect(find.text('Information'), findsNothing);
      focused.value = true;
      await tester.pumpAndSettle();
      expect(find.text('Information'), findsOneWidget);
      expect(changes, <bool>[false, true]);

      // A replaced source takes over, and the old one is ignored.
      focused.value = false;
      await tester.pumpWidget(build(replacement));
      focused.value = true;
      await tester.pumpAndSettle();
      expect(find.text('Information'), findsNothing);
      replacement.value = true;
      await tester.pumpAndSettle();
      expect(find.text('Information'), findsOneWidget);
      await tester.pumpWidget(build(null));
      await tester.pumpAndSettle();
      expect(find.text('Information'), findsNothing);
    });
  });

  group('semantics + chrome', () {
    testWidgets('trigger exposes the tooltip label', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          const CarbonTooltip(
            label: 'Help',
            child: SizedBox(width: 40, height: 40),
          ),
        ),
      );
      expect(
        tester
            .getSemantics(find.byType(CarbonTooltip))
            .getSemanticsData()
            .tooltip,
        'Help',
      );
      handle.dispose();
    });

    testWidgets('bubble uses the inverse palette', (WidgetTester tester) async {
      final CarbonThemeData theme = CarbonThemeData.white;
      await tester.pumpWidget(
        _host(
          const CarbonTooltip(
            label: 'Dark',
            defaultOpen: true,
            child: SizedBox(width: 40, height: 40),
          ),
        ),
      );
      await tester.pump();
      final BoxDecoration box =
          tester
                  .widget<DecoratedBox>(
                    find
                        .ancestor(
                          of: find.text('Dark'),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      expect(box.color, theme.backgroundInverse);
      final DefaultTextStyle style = tester.widget<DefaultTextStyle>(
        find
            .ancestor(
              of: find.text('Dark'),
              matching: find.byType(DefaultTextStyle),
            )
            .first,
      );
      expect(style.style.color, theme.textInverse);
    });
  });

  group('a11y (#226)', () {
    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          const CarbonTooltip(
            label: 'Duplicate',
            defaultOpen: true,
            child: SizedBox(width: 48, height: 48),
          ),
        ),
      );
      await tester.pump();
      // CarbonTooltip is hover/focus-only — it adds no tap handler of its
      // own (the trigger is whatever child the caller wraps), so there is
      // no tappable trigger to size-check. The full gate locks that the
      // open bubble introduces no unlabeled or undersized tap targets.
      await expectA11y(tester);
      handle.dispose();
    });
  });

  group('motion (#235)', () {
    // Spec source: `_tooltip.scss` defines no transition or animation — the
    // bubble pops in instantly (the enter/leave delays are hover debounce,
    // not motion), so there is nothing to disable under reduced motion.
    testWidgets('shows instantly after the enter delay, with no fade', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _host(
            const CarbonTooltip(
              label: 'Duplicate',
              child: SizedBox(width: 40, height: 40),
            ),
          ),
        ),
      );
      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();

      await gesture.moveTo(tester.getCenter(find.byType(CarbonTooltip)));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(); // the popover's deferred show renders next frame.
      expect(find.text('Duplicate'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.byType(AnimatedOpacity), findsNothing);
      expect(find.byType(FadeTransition), findsNothing);
    });
  });

  group('goldens', () {
    testWidgets('tooltip bubble across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'tooltip_bubble',
        containsText: true,
        size: const Size(220, 200),
        builder: (BuildContext context) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => const Center(
                child: CarbonTooltip(
                  label: 'Duplicate',
                  defaultOpen: true,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: ColoredBox(color: Color(0xFF8A3FFC)),
                  ),
                ),
              ),
            ),
          ],
        ),
        afterPump: (WidgetTester tester) async {
          await tester.pump();
        },
      );
    });

    testWidgets('start-aligned mirrors in RTL', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'tooltip_bottom_start',
        containsText: true,
        size: const Size(260, 200),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => const Center(
                child: CarbonTooltip(
                  label: 'Duplicate this',
                  defaultOpen: true,
                  align: CarbonPopoverAlignment.bottomStart,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: ColoredBox(color: Color(0xFF8A3FFC)),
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
