// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kPressTimeout;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/legibility.dart';
import '../../support/overlay_entries.dart';

/// OverlayPortal needs an Overlay ancestor; TapRegion needs a surface.
Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: TapRegionSurface(
    child: CarbonTheme(
      data: CarbonThemeData.white,
      child: Overlay(
        initialEntries: <OverlayEntry>[
          managedOverlayEntry(
            builder: (BuildContext context) => Stack(
              children: <Widget>[
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                  ),
                ),
                Center(child: child),
              ],
            ),
          ),
        ],
      ),
    ),
  ),
);

/// Records text written to the system clipboard during a test.
void _mockClipboard(WidgetTester tester, void Function(String?) onSet) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall call) async {
      if (call.method == 'Clipboard.setData') {
        onSet((call.arguments as Map<Object?, Object?>)['text'] as String?);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
}

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('layout / spec-lock', () {
    testWidgets('default size is 40px (md); sm 32; lg 48', (
      WidgetTester tester,
    ) async {
      // One pump: re-pumping a host with an Overlay does not swap its entry.
      await tester.pumpWidget(
        _host(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              CarbonCopyButton(
                key: ValueKey<String>('sm'),
                size: CarbonCopySize.sm,
              ),
              CarbonCopyButton(key: ValueKey<String>('md')),
              CarbonCopyButton(
                key: ValueKey<String>('lg'),
                size: CarbonCopySize.lg,
              ),
            ],
          ),
        ),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey<String>('sm'))),
        const Size(32, 32),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey<String>('md'))),
        const Size(40, 40),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey<String>('lg'))),
        const Size(48, 48),
      );
    });

    testWidgets('disabling during a press ends the press', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
      addTearDown(enabled.dispose);
      await tester.pumpWidget(
        _host(
          ValueListenableBuilder<bool>(
            valueListenable: enabled,
            builder: (_, bool value, _) =>
                CarbonCopyButton(value: 'token', enabled: value),
          ),
        ),
      );
      Color fill() => tester
          .widget<ColoredBox>(
            find
                .descendant(
                  of: find.byType(CarbonCopyButton),
                  matching: find.byType(ColoredBox),
                )
                .first,
          )
          .color;
      final TestGesture touch = await tester.startGesture(
        tester.getCenter(find.byType(CarbonCopyButton)),
      );
      await tester.pump(kPressTimeout);
      expect(fill(), CarbonThemeData.white.layerActive01);

      enabled.value = false;
      await tester.pump();
      expect(tester.takeException(), isNull);
      await touch.up();

      enabled.value = true;
      await tester.pump();
      expect(fill(), CarbonThemeData.white.layer01);
    });

    testWidgets('rest fill is the contextual layer token', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CarbonCopyButton()));
      final ColoredBox surface = tester.widget<ColoredBox>(
        find.descendant(
          of: find.byType(CarbonCopy),
          matching: find.byType(ColoredBox),
        ),
      );
      // Root sits on layer 0 → layer01.
      expect(surface.color, CarbonThemeData.white.layer01);
    });

    testWidgets('renders the Copy icon, icon-primary when enabled', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CarbonCopyButton()));
      final CarbonIcon icon = tester.widget<CarbonIcon>(
        find.byType(CarbonIcon),
      );
      expect(icon.icon, CarbonIcons.copy);
      expect(icon.color, CarbonThemeData.white.iconPrimary);
    });

    testWidgets('disabled tints the icon icon-disabled', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CarbonCopyButton(enabled: false)));
      final CarbonIcon icon = tester.widget<CarbonIcon>(
        find.byType(CarbonIcon),
      );
      expect(icon.color, CarbonThemeData.white.iconDisabled);
    });

    testWidgets('focus ring is a 2px outline, shown only on focus', (
      WidgetTester tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(_host(CarbonCopyButton(focusNode: node)));

      CarbonFocusRing ring() =>
          tester.widget<CarbonFocusRing>(find.byType(CarbonFocusRing));
      expect(ring().thickness, 2);
      expect(ring().visible, isFalse);

      node.requestFocus();
      await tester.pumpAndSettle();
      expect(ring().visible, isTrue);
    });
  });

  group('copy + feedback', () {
    testWidgets('tap copies the value and calls onCopy', (
      WidgetTester tester,
    ) async {
      String? copied;
      bool called = false;
      _mockClipboard(tester, (String? value) => copied = value);

      await tester.pumpWidget(
        _host(
          CarbonCopyButton(value: 'token-value', onCopy: () => called = true),
        ),
      );
      await tester.tap(find.byType(CarbonCopyButton));
      await tester.pump();

      expect(copied, 'token-value');
      expect(called, isTrue);

      // Flush the pending feedback timer.
      await tester.pump(const Duration(milliseconds: 2100));
    });

    testWidgets(
      'tap shows the feedback bubble, which fades after the timeout',
      (WidgetTester tester) async {
        await tester.pumpWidget(_host(const CarbonCopyButton()));
        expect(find.text('Copied!'), findsNothing);

        await tester.tap(find.byType(CarbonCopyButton));
        await tester.pumpAndSettle();
        expect(find.text('Copied!'), findsOneWidget);
        expectTextNotClipped(tester, find.text('Copied!'));

        await tester.pump(const Duration(milliseconds: 2100));
        await tester.pumpAndSettle();
        expect(find.text('Copied!'), findsNothing);
      },
    );

    testWidgets('a custom feedback message is shown', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(const CarbonCopyButton(feedback: 'Copied to clipboard')),
      );
      await tester.tap(find.byType(CarbonCopyButton));
      await tester.pumpAndSettle();
      expect(find.text('Copied to clipboard'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2100));
    });

    testWidgets('Enter and Space activate the button', (
      WidgetTester tester,
    ) async {
      for (final LogicalKeyboardKey key in <LogicalKeyboardKey>[
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.space,
      ]) {
        final FocusNode node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpWidget(_host(CarbonCopyButton(focusNode: node)));
        node.requestFocus();
        await tester.pump();

        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(find.text('Copied!'), findsOneWidget, reason: '$key activates');

        await tester.pump(const Duration(milliseconds: 2100));
      }
    });

    testWidgets('Escape dismisses the feedback', (WidgetTester tester) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(_host(CarbonCopyButton(focusNode: node)));
      node.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Copied!'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Copied!'), findsNothing);
    });

    testWidgets('disabled does not activate', (WidgetTester tester) async {
      bool called = false;
      await tester.pumpWidget(
        _host(CarbonCopyButton(enabled: false, onCopy: () => called = true)),
      );
      await tester.tap(find.byType(CarbonCopyButton));
      await tester.pumpAndSettle();
      expect(called, isFalse);
      expect(find.text('Copied!'), findsNothing);
    });
  });

  group('resting tooltip', () {
    testWidgets('hover shows the icon description', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CarbonCopyButton()));
      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      await gesture.moveTo(tester.getCenter(find.byType(CarbonCopyButton)));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(find.text('Copy to clipboard'), findsOneWidget);
    });

    testWidgets('disabling while hovered ends the hover', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
      addTearDown(enabled.dispose);
      await tester.pumpWidget(
        _host(
          ValueListenableBuilder<bool>(
            valueListenable: enabled,
            builder: (_, bool value, _) => CarbonCopyButton(enabled: value),
          ),
        ),
      );
      final Finder button = find.byType(CarbonCopyButton);
      final Finder tooltip = find.text('Copy to clipboard');
      Color fill() => tester
          .widget<ColoredBox>(
            find
                .descendant(of: button, matching: find.byType(ColoredBox))
                .first,
          )
          .color;
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);

      // Once with the tooltip open, once within the 100ms hover delay.
      for (final int hoverMs in <int>[150, 50]) {
        await mouse.moveTo(tester.getCenter(button));
        await tester.pump(Duration(milliseconds: hoverMs));
        await tester.pump();
        expect(tooltip, hoverMs > 100 ? findsOneWidget : findsNothing);

        enabled.value = false;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
        expect(tooltip, findsNothing);

        await mouse.moveTo(Offset.zero);
        await tester.pump();
        enabled.value = true;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(tooltip, findsNothing);
        expect(fill(), CarbonThemeData.white.layer01);
      }

      // Enabling it under a resting mouse starts the hover again.
      enabled.value = false;
      await tester.pump();
      await mouse.moveTo(tester.getCenter(button));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tooltip, findsNothing);
      enabled.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(tooltip, findsOneWidget);
      expect(fill(), CarbonThemeData.white.layerHover01);
    });

    testWidgets('disabling while focused closes the tooltip and the ring', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
      addTearDown(enabled.dispose);
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _host(
          ValueListenableBuilder<bool>(
            valueListenable: enabled,
            builder: (_, bool value, _) =>
                CarbonCopyButton(enabled: value, focusNode: node),
          ),
        ),
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(find.text('Copy to clipboard'), findsOneWidget);

      enabled.value = false;
      await tester.pump();
      expect(
        tester.widget<CarbonFocusRing>(find.byType(CarbonFocusRing)).visible,
        isFalse,
      );
      await tester.pumpAndSettle();
      expect(find.text('Copy to clipboard'), findsNothing);
    });

    testWidgets('keyboard focus shows the icon description', (
      WidgetTester tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(_host(CarbonCopyButton(focusNode: node)));
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(find.text('Copy to clipboard'), findsOneWidget);
    });
  });

  group('semantics', () {
    testWidgets(
      'copy owns semantics focus while borrowed nodes remain reusable',
      (WidgetTester tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        final FocusNode first = FocusNode(), second = FocusNode();
        final ValueNotifier<FocusNode> active = ValueNotifier<FocusNode>(first);
        try {
          await tester.pumpWidget(
            _host(
              ValueListenableBuilder<FocusNode>(
                valueListenable: active,
                builder: (_, FocusNode focus, _) => CarbonCopyButton(
                  iconDescription: 'Copy borrowed value',
                  focusNode: focus,
                ),
              ),
            ),
          );
          SemanticsData data() => tester
              .getSemantics(find.bySemanticsLabel('Copy borrowed value'))
              .getSemanticsData();
          expect(data().flagsCollection.isFocused.toBoolOrNull(), isFalse);
          expect(data().hasAction(SemanticsAction.focus), isTrue);
          first.requestFocus();
          await tester.pumpAndSettle();
          expect(first.hasPrimaryFocus, isTrue);
          active.value = second;
          await tester.pumpAndSettle();
          second.requestFocus();
          await tester.pumpAndSettle();
          expect(second.hasPrimaryFocus, isTrue);
          expect(first.hasPrimaryFocus, isFalse);
          await tester.pumpWidget(const SizedBox.shrink());
          // Disposing the copy region must not dispose either caller-owned node.
          first.addListener(() {});
          second.addListener(() {});
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          active.dispose();
          first.dispose();
          second.dispose();
          handle.dispose();
        }
      },
    );

    testWidgets('is a labelled button with a tap action', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(const CarbonCopyButton()));

      expect(find.bySemanticsLabel('Copy to clipboard'), findsOneWidget);
      final SemanticsData data = tester
          .getSemantics(find.bySemanticsLabel('Copy to clipboard'))
          .getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });

    testWidgets('label reflects the feedback after activation', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(const CarbonCopyButton()));
      await tester.tap(find.byType(CarbonCopyButton));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Copied!'), findsOneWidget);
      handle.dispose();
      await tester.pump(const Duration(milliseconds: 2100));
    });

    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      // `_host`'s tap-outside backdrop is itself an unlabelled tap target,
      // so pump the same shell without the backdrop.
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TapRegionSurface(
            child: CarbonTheme(
              data: CarbonThemeData.white,
              child: Overlay(
                initialEntries: <OverlayEntry>[
                  managedOverlayEntry(
                    builder: (BuildContext context) =>
                        const Center(child: CarbonCopyButton()),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      // The default md button is a 40px square (CarbonCopySize.md; upstream
      // the copy button fills its 40px single-line snippet row —
      // `_code-snippet.scss` `block-size: $spacing-08`), so the 48dp android
      // guideline is unattainable at the default size.
      // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/code-snippet/_code-snippet.scss
      await expectA11y(tester, tapTargets: false);
      handle.dispose();
    });
  });

  group('goldens', () {
    Widget overlaid(Widget child) => Overlay(
      initialEntries: <OverlayEntry>[
        managedOverlayEntry(
          builder: (BuildContext context) => Center(child: child),
        ),
      ],
    );

    testWidgets('copy button at rest (layer 0)', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'copy_button',
        size: const Size(96, 96),
        builder: (BuildContext context) => overlaid(const CarbonCopyButton()),
      );
    });

    testWidgets('copy button at rest (layer 1)', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'copy_button_layer1',
        size: const Size(96, 96),
        builder: (BuildContext context) =>
            overlaid(const CarbonLayer(child: CarbonCopyButton())),
      );
    });

    testWidgets('copy button focus ring', (WidgetTester tester) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await expectThemeGoldens(
        tester,
        name: 'copy_button_focus',
        size: const Size(96, 96),
        builder: (BuildContext context) =>
            overlaid(CarbonCopyButton(focusNode: node)),
        afterPump: (WidgetTester tester) async {
          node.requestFocus();
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('copy button feedback bubble', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'copy_button_feedback',
        containsText: true,
        size: const Size(160, 140),
        builder: (BuildContext context) => overlaid(const CarbonCopyButton()),
        afterPump: (WidgetTester tester) async {
          await tester.tap(find.byType(CarbonCopyButton));
          await tester.pumpAndSettle();
        },
      );
      // Flush the last variant's pending feedback timer.
      await tester.pump(const Duration(milliseconds: 2100));
    });
  });
}
