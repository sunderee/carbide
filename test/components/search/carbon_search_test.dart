// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kPressTimeout;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/legibility.dart';
import '../../support/overlay_entries.dart';
import '../../support/popover_surface.dart';

/// The collapsed magnifier's tooltip needs an [Overlay], as in any app.
///
/// An [Overlay] reads its initial entries once, so a different [child]
/// remounts it rather than leaving the first child on screen.
Widget _host(
  Widget child, {
  CarbonThemeData? theme,
  TextDirection direction = TextDirection.ltr,
  MediaQueryData? mediaQuery,
}) {
  final Widget host = Directionality(
    textDirection: direction,
    child: CarbonTheme(
      data: theme ?? CarbonThemeData.white,
      child: Overlay(
        key: ObjectKey(child),
        initialEntries: <OverlayEntry>[
          managedOverlayEntry(
            builder: (BuildContext context) =>
                Center(child: SizedBox(width: 320, child: child)),
          ),
        ],
      ),
    ),
  );
  return mediaQuery == null ? host : MediaQuery(data: mediaQuery, child: host);
}

double _clearOpacity(WidgetTester tester) =>
    tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;

/// The collapsed magnifier's square fill.
final Finder _magnifier = find
    .ancestor(of: find.byType(CarbonIcon), matching: find.byType(ColoredBox))
    .first;

Color? _magnifierFill(WidgetTester tester) =>
    tester.widget<ColoredBox>(_magnifier).color;

Color? _magnifierIconColor(WidgetTester tester) =>
    tester.widget<CarbonIcon>(find.byType(CarbonIcon)).color;

/// Moves a mouse onto the collapsed magnifier.
Future<TestGesture> _hoverMagnifier(WidgetTester tester) async {
  final TestGesture gesture = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  await gesture.addPointer(location: Offset.zero);
  addTearDown(gesture.removePointer);
  await tester.pump();
  await gesture.moveTo(tester.getCenter(_magnifier));
  await tester.pump();
  return gesture;
}

/// Waits out the tooltip's 100ms hover delay and its deferred overlay show.
Future<void> _settleTooltip(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 120));
  await tester.pump();
}

/// Gives the collapsed magnifier keyboard focus, without advancing time.
///
/// Three frames: the focus change lands after the first, the tooltip opens
/// in the second, and the popover's deferred overlay shows in the third.
Future<void> _focusMagnifier(WidgetTester tester) async {
  Focus.of(tester.element(find.byType(CarbonIcon))).requestFocus();
  for (int frame = 0; frame < 3; frame++) {
    await tester.pump();
  }
}

/// Every label and tooltip a screen reader would visit, in order.
List<String> _announcements(WidgetTester tester) => <String>[
  for (final SemanticsNode node
      in tester.semantics.simulatedAccessibilityTraversal())
    for (final String text in <String>[node.label, node.tooltip])
      if (text.isNotEmpty) text,
];

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('anatomy', () {
    testWidgets('magnifier + placeholder; field height per size', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CarbonSearch()));
      expect(find.text('Search'), findsOneWidget); // placeholder
      expect(find.byType(EditableText), findsOneWidget);
      // search + (hidden) close icon.
      expect(find.byType(CarbonIcon), findsNWidgets(2));

      final double height = tester
          .getSize(
            find
                .ancestor(
                  of: find.byType(EditableText),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          )
          .height;
      expect(height, 40);

      await tester.pumpWidget(
        _host(const CarbonSearch(size: CarbonFieldSize.sm)),
      );
      expect(
        tester
            .getSize(
              find
                  .ancestor(
                    of: find.byType(EditableText),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .height,
        32,
      );
    });
  });

  group('clear button', () {
    testWidgets('hidden when empty, shown with content; clears on tap', (
      WidgetTester tester,
    ) async {
      int cleared = 0;
      String? last;
      await tester.pumpWidget(
        _host(
          CarbonSearch(
            initialValue: 'query',
            onChanged: (String v) => last = v,
            onClear: () => cleared++,
          ),
        ),
      );
      expect(_clearOpacity(tester), 1);

      // Tap the clear (last) icon.
      await tester.tap(find.byType(CarbonIcon).last);
      await tester.pump();
      expect(cleared, 1);
      expect(last, '');
      expect(_clearOpacity(tester), 0);
      // Placeholder returns once empty.
      expect(find.text('Search'), findsOneWidget);
    });

    testWidgets('typing reports the query', (WidgetTester tester) async {
      String? last;
      await tester.pumpWidget(
        _host(CarbonSearch(onChanged: (String v) => last = v)),
      );
      await tester.enterText(find.byType(EditableText), 'flutter');
      await tester.pump();
      expect(last, 'flutter');
      expect(_clearOpacity(tester), 1);
    });
  });

  group('CarbonExpandableSearch', () {
    testWidgets('collapsed is a magnifier button; tap expands to a field', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CarbonExpandableSearch()));
      // Collapsed: no text field, just the magnifier button.
      expect(find.byType(EditableText), findsNothing);
      expect(find.byType(CarbonIcon), findsOneWidget);

      await tester.tap(find.byType(CarbonIcon));
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsOneWidget);
    });

    testWidgets('collapses on blur when empty', (WidgetTester tester) async {
      await tester.pumpWidget(_host(const CarbonExpandableSearch()));
      await tester.tap(find.byType(CarbonIcon));
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsOneWidget);

      // Remove focus while empty → collapses.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsNothing);
    });

    testWidgets('exposes an expand button label', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(const CarbonExpandableSearch()));
      expect(find.bySemanticsLabel('Expand search'), findsOneWidget);
      handle.dispose();
    });
  });

  group('keyboard (#231)', () {
    // Upstream: documentation/carbon-website/src/pages/components/search/
    // accessibility.mdx — users "press Enter to submit their text as a
    // search term, or they can press Esc to clear it"; for the expandable
    // variant "the user activates the icon-only button to reveal and put
    // focus into the search input". The Escape-collapse detail comes from
    // documentation/carbon/packages/react/src/components/ExpandableSearch/
    // ExpandableSearch.tsx (handleKeyDown collapses when empty).

    testWidgets('Escape clears the query and reports the change', (
      WidgetTester tester,
    ) async {
      final TextEditingController controller = TextEditingController(
        text: 'query',
      );
      addTearDown(controller.dispose);
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      String? last;
      int cleared = 0;
      await tester.pumpWidget(
        _host(
          CarbonSearch(
            controller: controller,
            focusNode: node,
            onChanged: (String v) => last = v,
            onClear: () => cleared++,
          ),
        ),
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(controller.text, isEmpty);
      expect(last, '');
      expect(cleared, 1);
      // The field keeps focus after clearing (Search.tsx clearInput).
      expect(node.hasFocus, isTrue);
    });

    testWidgets('Enter on the focused magnifier expands and moves focus '
        'into the field', (WidgetTester tester) async {
      await tester.pumpWidget(_host(const CarbonExpandableSearch()));
      Focus.of(tester.element(find.byType(CarbonIcon))).requestFocus();
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsOneWidget);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
    });

    testWidgets('Space on the focused magnifier expands too', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CarbonExpandableSearch()));
      Focus.of(tester.element(find.byType(CarbonIcon))).requestFocus();
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsOneWidget);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
    });

    testWidgets('Escape collapses the expanded empty search', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CarbonExpandableSearch()));
      await tester.tap(find.byType(CarbonIcon));
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsNothing);
      // Focus lands on the magnifier button (Search.tsx focuses the
      // expand button on Escape).
      expect(
        Focus.of(tester.element(find.byType(CarbonIcon))).hasPrimaryFocus,
        isTrue,
      );
    });
  });

  group('fluid + semantics', () {
    testWidgets('fluid puts the label inside a 64px box', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(const CarbonSearch(labelText: 'Find', fluid: true)),
      );
      expect(find.text('Find'), findsOneWidget);
      final double height = tester
          .getSize(
            find
                .ancestor(
                  of: find.byType(EditableText),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          )
          .height;
      expect(height, 64);
    });

    testWidgets('exposes a search text field with its label', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(const CarbonSearch(labelText: 'Find')));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Find')),
        isSemantics(label: 'Find', isTextField: true),
      );
      handle.dispose();
    });

    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      // An initial value keeps the clear button visible for the sweep.
      await tester.pumpWidget(
        _host(const CarbonSearch(labelText: 'Find', initialValue: 'query')),
      );
      await tester.pumpAndSettle();
      // The md field and its clear button are 40px (`_search.scss`
      // `layout.use('size', $default: 'md')` sizing `block-size:
      // layout.size('height')`), so the 48dp android guideline is
      // unattainable at the default size.
      // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/search/_search.scss
      await expectA11y(tester, tapTargets: false);
      handle.dispose();
    });
  });

  // Upstream at the v11.123.0 pin: `_search.scss` lines 383-420 (hover
  // `$background-hover`, active `$background-selected`, icon `$icon-primary`,
  // `$icon-secondary` once expanded) and `Search.tsx` lines 291-302 (a
  // "Search" tooltip around the collapsed, enabled magnifier, placed by
  // `tooltipAlignment`, default `top`).
  group('collapsed magnifier (#458)', () {
    group('states and tokens', () {
      for (final CarbonThemeVariant variant in CarbonThemeVariant.values) {
        final CarbonThemeData theme = variant.theme;
        testWidgets('idle, hover and pressed fills: ${variant.label}', (
          WidgetTester tester,
        ) async {
          await tester.pumpWidget(
            _host(const CarbonExpandableSearch(), theme: theme),
          );
          expect(_magnifierFill(tester), const Color(0x00000000));
          expect(_magnifierIconColor(tester), theme.iconPrimary);

          final TestGesture mouse = await _hoverMagnifier(tester);
          expect(_magnifierFill(tester), theme.backgroundHover);
          expect(_magnifierIconColor(tester), theme.iconPrimary);

          // Pressed wins over hover, as `:active` follows `:hover` upstream.
          await mouse.down(tester.getCenter(_magnifier));
          await tester.pump();
          expect(_magnifierFill(tester), theme.backgroundSelected);
          expect(_magnifierIconColor(tester), theme.iconPrimary);
          await mouse.up();
          await tester.pumpAndSettle();
        });
      }

      testWidgets('touch tap-down fills with background-selected', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(_host(const CarbonExpandableSearch()));
        final TestGesture touch = await tester.startGesture(
          tester.getCenter(_magnifier),
        );
        await tester.pump(kPressTimeout);
        expect(
          _magnifierFill(tester),
          CarbonThemeData.white.backgroundSelected,
        );
        await touch.up();
        await tester.pumpAndSettle();
        expect(find.byType(EditableText), findsOneWidget);
      });

      testWidgets(
        'disabled keeps icon-disabled with no hover or pressed fill',
        (WidgetTester tester) async {
          await tester.pumpWidget(
            _host(const CarbonExpandableSearch(disabled: true)),
          );
          expect(
            _magnifierIconColor(tester),
            CarbonThemeData.white.iconDisabled,
          );

          final TestGesture mouse = await _hoverMagnifier(tester);
          expect(_magnifierFill(tester), const Color(0x00000000));
          await mouse.down(tester.getCenter(_magnifier));
          await tester.pump(kPressTimeout);
          expect(_magnifierFill(tester), const Color(0x00000000));
          expect(
            _magnifierIconColor(tester),
            CarbonThemeData.white.iconDisabled,
          );
          await mouse.up();
          await tester.pump();
          expect(find.byType(EditableText), findsNothing);
        },
      );
    });

    group('tooltip', () {
      testWidgets('hover shows "Search" above the button by default', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(_host(const CarbonExpandableSearch()));
        await _hoverMagnifier(tester);
        expect(find.text('Search'), findsNothing);
        await _settleTooltip(tester);

        expect(find.text('Search'), findsOneWidget);
        final Rect bubble = tester.getRect(find.text('Search'));
        final Rect button = tester.getRect(_magnifier);
        expect(bubble.bottom, lessThan(button.top));
        expect(bubble.center.dx, moreOrLessEquals(button.center.dx));
        expectIconTooltip(
          tester,
          bubble: find.text('Search'),
          trigger: _magnifier,
        );
      });

      testWidgets('keyboard focus shows the tooltip immediately', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(_host(const CarbonExpandableSearch()));
        await _focusMagnifier(tester);
        expect(find.text('Search'), findsOneWidget);

        // Escape hides the tooltip without collapsing or moving focus. The
        // popover hides its overlay on the frame after the tooltip closes.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump();
        expect(find.text('Search'), findsNothing);
        expect(find.byType(EditableText), findsNothing);
        expect(
          Focus.of(tester.element(find.byType(CarbonIcon))).hasPrimaryFocus,
          isTrue,
        );
      });

      testWidgets('label and alignment are configurable; autoAlign stays off', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _host(
            const CarbonExpandableSearch(
              tooltipLabel: 'Suchen',
              tooltipAlignment: CarbonPopoverAlignment.bottom,
            ),
          ),
        );
        final CarbonTooltip tooltip = tester.widget<CarbonTooltip>(
          find.byType(CarbonTooltip),
        );
        expect(tooltip.align, CarbonPopoverAlignment.bottom);
        expect(tooltip.autoAlign, isFalse);

        await _focusMagnifier(tester);
        expect(find.text('Suchen'), findsOneWidget);
        expect(
          tester.getRect(find.text('Suchen')).top,
          greaterThan(tester.getRect(_magnifier).bottom),
        );
      });

      testWidgets('no tooltip while disabled', (WidgetTester tester) async {
        await tester.pumpWidget(
          _host(const CarbonExpandableSearch(disabled: true)),
        );
        expect(find.byType(CarbonTooltip), findsNothing);
        await _hoverMagnifier(tester);
        await _settleTooltip(tester);
        expect(find.text('Search'), findsNothing);
      });

      testWidgets('no tooltip while read-only', (WidgetTester tester) async {
        await tester.pumpWidget(
          _host(const CarbonExpandableSearch(readOnly: true)),
        );
        expect(find.byType(EditableText), findsOneWidget);
        expect(find.byType(CarbonTooltip), findsNothing);
      });

      testWidgets('no tooltip once expanded', (WidgetTester tester) async {
        await tester.pumpWidget(
          _host(const CarbonExpandableSearch(placeholder: 'Find')),
        );
        final TestGesture mouse = await _hoverMagnifier(tester);
        await _settleTooltip(tester);
        expect(find.text('Search'), findsOneWidget);

        await mouse.down(tester.getCenter(_magnifier));
        await mouse.up();
        await tester.pump();
        expect(find.byType(EditableText), findsOneWidget);
        expect(find.byType(CarbonTooltip), findsNothing);
        expect(find.text('Search'), findsNothing);

        // Hovering the expanded field still shows no tooltip.
        await mouse.moveTo(tester.getCenter(find.byType(EditableText)));
        await _settleTooltip(tester);
        expect(find.text('Search'), findsNothing);
      });
    });

    group('semantics', () {
      testWidgets('the button announces one name, tooltip open or not', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(_host(const CarbonExpandableSearch()));
        expect(_announcements(tester), <String>['Expand search']);

        await _focusMagnifier(tester);
        expect(find.text('Search'), findsOneWidget);
        expect(_announcements(tester), <String>['Expand search']);
        expect(
          tester.getSemantics(find.bySemanticsLabel('Expand search')),
          isSemantics(
            label: 'Expand search',
            tooltip: '',
            isButton: true,
            isEnabled: true,
            isFocused: true,
            hasTapAction: true,
          ),
        );
        handle.dispose();
      });

      testWidgets('meets the full guidelines at lg: collapsed, tooltip open '
          'and expanded', (WidgetTester tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _host(const CarbonExpandableSearch(size: CarbonFieldSize.lg)),
        );
        await expectA11y(tester);

        await _focusMagnifier(tester);
        expect(find.text('Search'), findsOneWidget);
        await expectA11y(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byType(EditableText), findsOneWidget);
        await expectA11y(tester);
        handle.dispose();
      });

      testWidgets('keeps labeled targets at md: collapsed, tooltip open and '
          'expanded', (WidgetTester tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        // The md magnifier and field are 40px square (`_search.scss`
        // `layout.use('size', $default: 'md')` sizing the expandable
        // magnifier with `layout.size('height')`), so the 48dp android
        // guideline is unattainable at the default size.
        // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/search/_search.scss
        Future<void> expectLabeledTargets() =>
            expectA11y(tester, tapTargets: false);

        await tester.pumpWidget(_host(const CarbonExpandableSearch()));
        await expectLabeledTargets();

        await _focusMagnifier(tester);
        expect(find.text('Search'), findsOneWidget);
        await expectLabeledTargets();

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byType(EditableText), findsOneWidget);
        await expectLabeledTargets();
        handle.dispose();
      });
    });

    group('layout', () {
      testWidgets('RTL centers the tooltip above and mirrors start alignment', (
        WidgetTester tester,
      ) async {
        // Loose constraints keep the collapsed button at its 40px square.
        Widget startAligned(CarbonExpandableSearch search) =>
            Align(alignment: AlignmentDirectional.centerStart, child: search);
        await tester.pumpWidget(
          _host(
            startAligned(const CarbonExpandableSearch()),
            direction: TextDirection.rtl,
          ),
        );
        // The collapsed button sits at the start (right) edge in RTL.
        final Rect row = tester.getRect(
          find
              .ancestor(
                of: find.byType(CarbonExpandableSearch),
                matching: find.byType(Align),
              )
              .first,
        );
        expect(tester.getRect(_magnifier).right, row.right);
        expect(tester.getRect(_magnifier).width, 40);
        await _focusMagnifier(tester);
        Rect bubble = tester.getRect(find.text('Search'));
        Rect button = tester.getRect(_magnifier);
        expect(bubble.bottom, lessThan(button.top));
        expect(bubble.center.dx, moreOrLessEquals(button.center.dx));

        await tester.pumpWidget(
          _host(
            startAligned(
              const CarbonExpandableSearch(
                tooltipAlignment: CarbonPopoverAlignment.topStart,
              ),
            ),
            direction: TextDirection.rtl,
          ),
        );
        await _focusMagnifier(tester);
        bubble = tester.getRect(find.text('Search'));
        button = tester.getRect(_magnifier);
        // The bubble's start edge (its right, in RTL) meets the button's.
        // The label sits inside the bubble's `$spacing-05` padding.
        expect(
          bubble.right,
          moreOrLessEquals(button.right - CarbonSpacing.spacing05),
        );
        expect(bubble.left, lessThan(button.left));
      });

      for (final double scale in <double>[1.3, 2.0]) {
        testWidgets('tooltip open at ${scale}x text scale', (
          WidgetTester tester,
        ) async {
          await tester.pumpWidget(
            _host(
              const CarbonExpandableSearch(),
              mediaQuery: MediaQueryData(textScaler: TextScaler.linear(scale)),
            ),
          );
          await _focusMagnifier(tester);
          expect(find.text('Search'), findsOneWidget);
          expect(tester.takeException(), isNull);
          expectNoClippedTextAtScale(tester, scale);
          expect(
            tester.getRect(find.text('Search')).bottom,
            lessThan(tester.getRect(_magnifier).top),
          );
        });
      }
    });

    group('motion (#235)', () {
      // `_tooltip.scss` and the expandable magnifier rules in `_search.scss`
      // define no transition: the fill and the bubble change instantly, and
      // the tooltip delays are hover debounce rather than motion.
      testWidgets('reduced motion shows the tooltip with no transition', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _host(
            const CarbonExpandableSearch(),
            mediaQuery: const MediaQueryData(disableAnimations: true),
          ),
        );
        await _hoverMagnifier(tester);
        expect(_magnifierFill(tester), CarbonThemeData.white.backgroundHover);
        await _settleTooltip(tester);
        expect(find.text('Search'), findsOneWidget);
        expect(tester.hasRunningAnimations, isFalse);
        expect(find.byType(AnimatedOpacity), findsNothing);
        expect(find.byType(FadeTransition), findsNothing);
      });
    });
  });

  group('goldens', () {
    testWidgets('states + expandable across themes', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'search_states',
        containsText: true,
        size: const Size(340, 220),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => const Center(
          child: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                CarbonSearch(),
                SizedBox(height: 12),
                CarbonSearch(initialValue: 'Carbon'),
                SizedBox(height: 12),
                CarbonSearch(disabled: true, initialValue: 'Disabled'),
                SizedBox(height: 12),
                CarbonExpandableSearch(),
              ],
            ),
          ),
        ),
      );
    });

    testWidgets('hovered collapsed magnifier with its tooltip open', (
      WidgetTester tester,
    ) async {
      // One stationary mouse hovers each theme's freshly mounted button.
      TestGesture? mouse;
      addTearDown(() async => mouse?.removePointer());
      await expectThemeGoldens(
        tester,
        name: 'search_expandable_tooltip',
        containsText: true,
        size: const Size(160, 140),
        builder: (BuildContext context) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => const Align(
                alignment: Alignment(0, 0.6),
                child: CarbonExpandableSearch(),
              ),
            ),
          ],
        ),
        afterPump: (WidgetTester tester) async {
          final Offset center = tester.getCenter(_magnifier);
          if (mouse == null) {
            mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
            await mouse!.addPointer(location: Offset.zero);
          }
          await mouse!.moveTo(center);
          await tester.pump();
          await _settleTooltip(tester);
          expect(find.text('Search'), findsOneWidget);
        },
      );
    });
  });
}
