// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Carbon v11.123.0):
//   styles/scss/components/content-switcher/_content-switcher.scss
//   themes/tokens/themes/{white,g10,g90,g100}/content-switcher.tokens.json

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/legibility.dart';

const List<CarbonSwitch> _named = <CarbonSwitch>[
  CarbonSwitch(text: 'One'),
  CarbonSwitch(text: 'Two'),
  CarbonSwitch(text: 'Three'),
];

final Map<String, CarbonThemeData> _themes = <String, CarbonThemeData>{
  'white': CarbonThemeData.white,
  'g10': CarbonThemeData.gray10,
  'g90': CarbonThemeData.gray90,
  'g100': CarbonThemeData.gray100,
};

/// [_named], or its icon-only counterpart, with [disabled] indices.
List<CarbonSwitch> _segments({
  bool iconOnly = false,
  Set<int> disabled = const <int>{},
}) => <CarbonSwitch>[
  for (final (int i, CarbonSwitch segment) in _named.indexed)
    CarbonSwitch(
      text: iconOnly ? null : segment.text,
      icon: iconOnly ? CarbonIcons.list : null,
      semanticLabel: segment.text,
      disabled: disabled.contains(i),
    ),
];

/// A 300px group, so three named segments are 100px each.
Future<void> _pump(
  WidgetTester tester, {
  List<CarbonSwitch> switches = _named,
  int? selected = 1,
  ValueChanged<int>? onChanged,
  CarbonThemeData? theme,
  CarbonFieldSize size = CarbonFieldSize.md,
  TextDirection direction = TextDirection.ltr,
  int level = CarbonLayer.minLevel,
  bool lowContrast = true,
  MediaQueryData media = const MediaQueryData(),
}) => tester.pumpWidget(
  MediaQuery(
    data: media,
    child: Directionality(
      textDirection: direction,
      child: CarbonTheme(
        data: theme ?? CarbonThemeData.white,
        child: CarbonLayer(
          level: level,
          child: Center(
            child: SizedBox(
              width: 300,
              child: Align(
                child: CarbonContentSwitcher(
                  lowContrast: lowContrast,
                  switches: switches,
                  selectedIndex: selected,
                  onChanged: onChanged ?? (_) {},
                  size: size,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

/// The painted surface of segment [index].
Finder _surface(int index) => find
    .descendant(
      of: find.byType(MouseRegion).at(index),
      matching: find.byType(CustomPaint),
    )
    .first;

FocusNode _node(WidgetTester tester, int index) =>
    Focus.of(tester.element(find.byType(AnimatedDefaultTextStyle).at(index)));

Future<TestGesture> _mouse(WidgetTester tester) async {
  final TestGesture mouse = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  return mouse;
}

Future<void> _hover(WidgetTester tester, TestGesture mouse, int index) async {
  await mouse.moveTo(tester.getCenter(find.byType(MouseRegion).at(index)));
  await tester.pumpAndSettle();
}

BoxDecoration _group(WidgetTester tester) =>
    tester
            .widget<DecoratedBox>(
              find
                  .descendant(
                    of: find.byType(CarbonContentSwitcher),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration
        as BoxDecoration;

TextStyle _style(WidgetTester tester, String label) =>
    tester.widget<Text>(find.text(label)).style!;

Color _iconColor(WidgetTester tester, int index) =>
    tester.widget<CarbonIcon>(find.byType(CarbonIcon).at(index)).color!;

RRect _rounded(Rect rect, double radius) =>
    RRect.fromRectAndRadius(rect, Radius.circular(radius));

/// The [width] outline of a selected or focused segment.
PaintPattern _outline(Rect box, Color color, double width) => paints
  ..drrect(
    outer: _rounded(box, 4),
    inner: _rounded(box.deflate(width), 4 - width),
    color: color,
  );

PaintPattern _divider(Color color, {double left = 0, double height = 40}) =>
    paints
      ..rect(rect: Rect.fromLTWH(left, (height - 16) / 2, 1, 16), color: color);

/// Neither a fill nor a divider.
final Matcher _noRects = paintsExactlyCountTimes(#drawRect, 0);

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  testWidgets('the default stays high contrast', (WidgetTester tester) async {
    expect(const CarbonContentSwitcher(switches: _named).lowContrast, isFalse);
    await _pump(tester, lowContrast: false);
    expect(_group(tester).color, isNull);
    expect(
      (_group(tester).border! as Border).top.color,
      CarbonThemeData.white.borderInverse,
    );
    expect(_style(tester, 'Two').color, CarbonThemeData.white.textInverse);
    expect(_style(tester, 'Two').fontWeight, FontWeight.w400);
  });

  group('tokens', () {
    test('dark fills keep their 0, 12% and 24% alpha', () {
      for (final CarbonThemeData theme in <CarbonThemeData>[
        CarbonThemeData.gray90,
        CarbonThemeData.gray100,
      ]) {
        expect(theme.contentSwitcherBackground.a, 0);
        expect(theme.contentSwitcherBackgroundHover.a, closeTo(.12, .001));
        expect(theme.contentSwitcherSelected.a, closeTo(.24, .001));
      }
    });

    for (final MapEntry(key: String name, value: CarbonThemeData theme)
        in _themes.entries) {
      testWidgets('container, hover and selected fills on $name', (
        WidgetTester tester,
      ) async {
        await _pump(tester, theme: theme);
        expect(_group(tester).color, theme.contentSwitcherBackground);
        expect(_group(tester).borderRadius, BorderRadius.circular(4));
        expect(
          (_group(tester).border! as Border).top,
          BorderSide(color: theme.borderStrong01),
        );
        const Rect box = Rect.fromLTWH(0, 0, 100, 40);
        expect(
          _surface(1),
          paints
            ..rrect(
              rrect: _rounded(box, 4),
              color: theme.contentSwitcherSelected,
            )
            ..drrect(color: theme.borderInverse),
        );
        expect(_surface(0), _noRects);

        await _hover(tester, await _mouse(tester), 0);
        expect(
          _surface(0),
          paints
            ..rect(rect: box, color: theme.contentSwitcherBackgroundHover)
            ..drrect(color: theme.borderStrong01),
        );
        expect(_style(tester, 'One').color, theme.textPrimary);
      });
    }

    testWidgets('custom theme fields reach the fills', (
      WidgetTester tester,
    ) async {
      final CarbonThemeData theme = CarbonThemeData.white.copyWith(
        contentSwitcherBackground: CarbonColors.purple20,
        contentSwitcherBackgroundHover: CarbonColors.purple30,
        contentSwitcherSelected: CarbonColors.purple10,
      );
      await _pump(tester, theme: theme);
      expect(_group(tester).color, CarbonColors.purple20);
      expect(_surface(1), paints..rrect(color: CarbonColors.purple10));
      await _hover(tester, await _mouse(tester), 0);
      expect(_surface(0), paints..rect(color: CarbonColors.purple30));
    });

    testWidgets('borders follow the contextual layer', (
      WidgetTester tester,
    ) async {
      final CarbonThemeData theme = CarbonThemeData.gray90;
      for (int level = 0; level <= CarbonLayer.maxLevel; level++) {
        await _pump(tester, theme: theme, level: level, selected: 0);
        final Color strong = CarbonLayerTokens.resolve(
          theme,
          level,
        ).borderStrong;
        expect((_group(tester).border! as Border).top.color, strong);
        expect(_surface(2), _divider(strong));
      }
    });
  });

  group('geometry', () {
    for (final TextDirection direction in TextDirection.values) {
      testWidgets('edges and dividers mirror, $direction', (
        WidgetTester tester,
      ) async {
        // The first segment closes the start of the group and the last segment
        // closes its end.
        await _pump(tester, direction: direction);
        final bool ltr = direction == TextDirection.ltr;
        PaintPattern edge({required bool left}) => paints
          ..drrect(
            outer: RRect.fromLTRBAndCorners(
              0,
              0,
              100,
              40,
              topLeft: Radius.circular(left ? 4 : 0),
              bottomLeft: Radius.circular(left ? 4 : 0),
              topRight: Radius.circular(left ? 0 : 4),
              bottomRight: Radius.circular(left ? 0 : 4),
            ),
            inner: RRect.fromLTRBAndCorners(
              left ? 1 : 0,
              1,
              left ? 100 : 99,
              39,
              topLeft: Radius.circular(left ? 3 : 0),
              bottomLeft: Radius.circular(left ? 3 : 0),
              topRight: Radius.circular(left ? 0 : 3),
              bottomRight: Radius.circular(left ? 0 : 3),
            ),
            color: CarbonThemeData.white.borderStrong01,
          );
        expect(_surface(0), edge(left: ltr));
        expect(_surface(2), edge(left: !ltr));

        await _pump(tester, selected: 0, direction: direction);
        expect(
          _surface(2),
          _divider(CarbonThemeData.white.borderStrong01, left: ltr ? 0 : 99),
        );
      });
    }

    for (final CarbonFieldSize size in <CarbonFieldSize>[
      CarbonFieldSize.sm,
      CarbonFieldSize.md,
      CarbonFieldSize.lg,
    ]) {
      for (final bool iconOnly in <bool>[false, true]) {
        testWidgets('${size.name} iconOnly=$iconOnly has equal segments', (
          WidgetTester tester,
        ) async {
          final Finder group = find.byType(CarbonContentSwitcher);
          final List<CarbonSwitch> switches = _segments(iconOnly: iconOnly);
          await _pump(tester, size: size, switches: switches, selected: 0);
          // Dividers overlay the segments, so they take no width.
          final Size segment = Size(iconOnly ? 48 : 100, size.height);
          expect(tester.getSize(group), Size(segment.width * 3, size.height));
          for (int i = 0; i < 3; i++) {
            expect(tester.getSize(_surface(i)), segment);
          }
          final Rect box = Offset.zero & segment;
          expect(
            _surface(0),
            _outline(box, CarbonThemeData.white.borderInverse, 1),
          );
          expect(
            _surface(2),
            _divider(CarbonThemeData.white.borderStrong01, height: size.height),
          );
        });
      }
    }
  });

  group('states', () {
    final CarbonThemeData theme = CarbonThemeData.gray100;

    testWidgets('label styles: secondary, semibold primary and disabled', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        theme: theme,
        switches: _segments(disabled: <int>{2}),
      );
      expect(_style(tester, 'One').color, theme.textSecondary);
      expect(_style(tester, 'One').fontWeight, FontWeight.w400);
      expect(
        _style(tester, 'Two'),
        CarbonTypeStyles.headingCompact01.copyWith(color: theme.textPrimary),
      );
      expect(_style(tester, 'Three').color, theme.textDisabled);
    });

    testWidgets('icon-only colors: secondary, primary and disabled', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        theme: theme,
        switches: _segments(iconOnly: true, disabled: <int>{2}),
      );
      expect(_iconColor(tester, 0), theme.iconSecondary);
      expect(_iconColor(tester, 1), theme.iconPrimary);
      expect(_iconColor(tester, 2), theme.iconDisabled);
      final TestGesture mouse = await _mouse(tester);
      await _hover(tester, mouse, 0);
      expect(_iconColor(tester, 0), theme.iconPrimary);
      await _hover(tester, mouse, 2);
      expect(_iconColor(tester, 2), theme.iconDisabled);
    });

    testWidgets('focus emphasizes the icon of a named segment only', (
      WidgetTester tester,
    ) async {
      for (final bool iconOnly in <bool>[false, true]) {
        await _pump(
          tester,
          theme: theme,
          switches: <CarbonSwitch>[
            CarbonSwitch(
              text: iconOnly ? null : 'List',
              icon: CarbonIcons.list,
              semanticLabel: 'List',
            ),
            const CarbonSwitch(icon: CarbonIcons.grid, semanticLabel: 'Grid'),
          ],
        );
        _node(tester, 0).requestFocus();
        await tester.pumpAndSettle();
        expect(
          _iconColor(tester, 0),
          iconOnly ? theme.iconSecondary : theme.iconPrimary,
        );
      }
    });

    testWidgets('disabled segments take the disabled border', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        theme: theme,
        selected: 0,
        switches: _segments(disabled: <int>{2}),
      );
      expect(
        (_group(tester).border! as Border).top.color,
        theme.borderDisabled,
      );
      // An enabled segment keeps its own strong edge; the group outline alone
      // closes the disabled end.
      expect(_surface(1), paints..drrect(color: theme.borderStrong01));
      expect(
        _surface(2),
        paints
          ..drrect(
            inner: RRect.fromLTRBAndCorners(
              0,
              1,
              100,
              39,
              topRight: const Radius.circular(3),
              bottomRight: const Radius.circular(3),
            ),
            color: theme.borderDisabled,
          )
          ..rect(color: theme.borderDisabled),
      );

      await _pump(
        tester,
        theme: theme,
        switches: _segments(disabled: <int>{0, 1, 2}),
      );
      expect(
        _surface(1),
        paints
          ..rrect(color: theme.contentSwitcherSelected)
          ..drrect(color: theme.borderDisabled),
      );
      expect(_style(tester, 'Two').color, theme.textDisabled);
    });

    testWidgets('a disabled segment ignores hover', (
      WidgetTester tester,
    ) async {
      await _pump(tester, selected: 0, switches: _segments(disabled: {1}));
      await _hover(tester, await _mouse(tester), 1);
      expect(_surface(1), paintsExactlyCountTimes(#drawRect, 1));
      expect(_style(tester, 'Two').color, CarbonThemeData.white.textDisabled);
    });

    testWidgets('focus replaces the outline with a 2px ring', (
      WidgetTester tester,
    ) async {
      await _pump(tester, theme: theme);
      const Rect box = Rect.fromLTWH(0, 0, 100, 40);
      for (final int index in <int>[0, 1]) {
        _node(tester, index).requestFocus();
        await tester.pumpAndSettle();
        expect(_surface(index), _outline(box, theme.focus, 2));
        // No focus-inset stroke, unlike the default variant.
        expect(_surface(index), paintsExactlyCountTimes(#drawDRRect, 1));
      }
    });

    testWidgets('selection, hover and focus hide adjacent dividers', (
      WidgetTester tester,
    ) async {
      final PaintPattern divider = _divider(
        CarbonThemeData.white.borderStrong01,
      );
      await _pump(tester);
      expect(_surface(0), _noRects);
      expect(_surface(2), _noRects);

      await _pump(tester, selected: 0);
      expect(_surface(2), divider);
      final TestGesture mouse = await _mouse(tester);
      await _hover(tester, mouse, 1);
      expect(_surface(2), _noRects);
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(_surface(2), divider);
      _node(tester, 1).requestFocus();
      await tester.pumpAndSettle();
      expect(_surface(2), _noRects);
      _node(tester, 2).requestFocus();
      await tester.pumpAndSettle();
      expect(_surface(2), _noRects);
    });

    testWidgets('a disabled divider follows a selection in text groups only', (
      WidgetTester tester,
    ) async {
      for (final bool iconOnly in <bool>[false, true]) {
        await _pump(
          tester,
          switches: _segments(iconOnly: iconOnly, disabled: <int>{2}),
        );
        expect(
          _surface(2),
          iconOnly ? _noRects : _divider(CarbonThemeData.white.borderDisabled),
        );
      }
    });

    testWidgets('an adjacent hover shows behind the rounded corners', (
      WidgetTester tester,
    ) async {
      await _pump(tester, theme: theme);
      expect(_surface(1), paintsExactlyCountTimes(#clipPath, 0));
      await _hover(tester, await _mouse(tester), 2);
      expect(
        _surface(1),
        paints
          ..clipPath()
          ..rect(color: theme.contentSwitcherBackgroundHover)
          ..rect(color: theme.borderStrong01)
          ..rrect(color: theme.contentSwitcherSelected),
      );
    });

    testWidgets('removing the hovered segment clears its hover', (
      WidgetTester tester,
    ) async {
      await _pump(tester, selected: 0);
      await _hover(tester, await _mouse(tester), 2);
      await _pump(tester, selected: 0, switches: _named.sublist(0, 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('hover does not scroll the group back to the focus', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: CarbonTheme(
            data: theme,
            child: Center(
              child: SizedBox(
                width: 160,
                child: CarbonContentSwitcher(
                  lowContrast: true,
                  switches: _named,
                  selectedIndex: 0,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      _node(tester, 0).requestFocus();
      await tester.pumpAndSettle();
      final ScrollPosition position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      expect(position.maxScrollExtent, greaterThan(0));
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      await _hover(tester, await _mouse(tester), 2);
      expect(position.pixels, position.maxScrollExtent);
    });
  });

  group('behavior', () {
    testWidgets('selection stays controlled', (WidgetTester tester) async {
      final List<int> changes = <int>[];
      await _pump(tester, onChanged: changes.add);
      await tester.tap(find.text('Three'));
      await tester.pumpAndSettle();
      expect(changes, <int>[2]);
      expect(_style(tester, 'Two').fontWeight, FontWeight.w600);
      expect(_style(tester, 'Three').fontWeight, FontWeight.w400);
    });

    for (final TextDirection direction in TextDirection.values) {
      testWidgets('arrows, Home and End rove past disabled, $direction', (
        WidgetTester tester,
      ) async {
        final List<int> changes = <int>[];
        await _pump(
          tester,
          selected: null,
          onChanged: changes.add,
          direction: direction,
          switches: _segments(disabled: <int>{1}),
        );
        _node(tester, 0).requestFocus();
        await tester.pump();
        final bool ltr = direction == TextDirection.ltr;
        for (final LogicalKeyboardKey key in <LogicalKeyboardKey>[
          ltr ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft,
          LogicalKeyboardKey.home,
          LogicalKeyboardKey.end,
          ltr ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight,
        ]) {
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
          expect(_node(tester, changes.last).hasPrimaryFocus, isTrue);
        }
        expect(changes, <int>[2, 0, 2, 0]);
      });
    }

    testWidgets('icon-only segments keep one accessible name and state', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await _pump(
        tester,
        size: CarbonFieldSize.lg,
        switches: _segments(iconOnly: true, disabled: <int>{2}),
      );
      for (final (int i, CarbonSwitch segment) in _named.indexed) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(segment.text!)),
          isSemantics(
            label: segment.text,
            isButton: true,
            isInMutuallyExclusiveGroup: true,
            hasSelectedState: true,
            isSelected: i == 1,
            hasEnabledState: true,
            isEnabled: i != 2,
            hasTapAction: i != 2,
          ),
        );
      }
      await expectA11y(tester);
      handle.dispose();
    });

    testWidgets('switching variants keeps focus', (WidgetTester tester) async {
      await _pump(tester, lowContrast: false);
      final FocusNode node = _node(tester, 1)..requestFocus();
      await tester.pumpAndSettle();
      await _pump(tester);
      await tester.pumpAndSettle();
      expect(node.hasPrimaryFocus, isTrue);
      expect(_surface(1), paints..drrect(color: CarbonThemeData.white.focus));
    });

    testWidgets('reduced motion restyles on the next frame', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        selected: null,
        media: const MediaQueryData(disableAnimations: true),
      );
      expect(
        tester
            .widget<AnimatedDefaultTextStyle>(
              find.byType(AnimatedDefaultTextStyle).first,
            )
            .duration,
        Duration.zero,
      );
      await tester.tap(find.text('Three'));
      await tester.pump();
      expect(
        _surface(2),
        paints..rrect(color: CarbonThemeData.white.contentSwitcherSelected),
      );
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('contrast', () {
    for (final MapEntry(key: String name, value: CarbonThemeData base)
        in _themes.entries) {
      for (final bool highContrast in <bool>[false, true]) {
        for (int level = 0; level <= CarbonLayer.maxLevel; level++) {
          // Gray 90's third layer is below Carbon's own text floor
          // (test/theme/contrast_test.dart); the docs exclude it.
          if (name == 'g90' && level == CarbonLayer.maxLevel) continue;
          testWidgets('$name layer $level highContrast=$highContrast', (
            WidgetTester tester,
          ) async {
            await _pump(
              tester,
              theme: base,
              level: level,
              media: MediaQueryData(highContrast: highContrast),
            );
            final BuildContext context = tester.element(_surface(0));
            final CarbonThemeData theme = CarbonTheme.of(context);
            final Color border = (_group(tester).border! as Border).top.color;
            if (highContrast) {
              // Both outlines take the boundary ink, not the mid-gray
              // borderInverse token (#486).
              expect(border, theme.borderStrong01);
              expect(_surface(1), paints..drrect(color: theme.borderStrong01));
            }
            final Set<Color> surfaces = <Color>{
              CarbonLayer.of(context).layer,
              if (level == 0) theme.background,
            };
            for (final Color surface in surfaces) {
              final Color track = Color.alphaBlend(
                theme.contentSwitcherBackground,
                surface,
              );
              for (final (Color text, Color fill) in <(Color, Color)>[
                (_style(tester, 'One').color!, track),
                (theme.textPrimary, theme.contentSwitcherBackgroundHover),
                (_style(tester, 'Two').color!, theme.contentSwitcherSelected),
              ]) {
                expect(
                  wcagContrastRatio(text, Color.alphaBlend(fill, track)),
                  greaterThanOrEqualTo(4.5),
                );
              }
              expect(
                wcagContrastRatio(border, surface),
                greaterThanOrEqualTo(3),
              );
              expect(
                wcagContrastRatio(theme.focus, track),
                greaterThanOrEqualTo(3),
              );
            }
          });
        }
      }
    }
  });

  group('scaling', () {
    for (final double width in <double>[160, 320]) {
      for (final double scale in <double>[1.3, 2]) {
        for (final TextDirection direction in TextDirection.values) {
          testWidgets('stays legible at $width/$scale/$direction', (
            WidgetTester tester,
          ) async {
            await tester.pumpWidget(
              MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: Directionality(
                  textDirection: direction,
                  child: CarbonTheme(
                    data: CarbonThemeData.white,
                    child: Center(
                      child: SizedBox(
                        width: width,
                        child: const CarbonContentSwitcher(
                          lowContrast: true,
                          switches: _named,
                          selectedIndex: 2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expectNoClippedTextAtScale(tester, scale);
            final Rect group = tester.getRect(
              find.byType(CarbonContentSwitcher),
            );
            final Rect selected = tester.getRect(_surface(2));
            expect(selected.height, greaterThan(40));
            expect(selected.left, greaterThanOrEqualTo(group.left - .1));
            expect(selected.right, lessThanOrEqualTo(group.right + .1));
          });
        }
      }
    }
  });

  group('goldens', () {
    for (final bool highContrast in <bool>[false, true]) {
      testWidgets('low-contrast states, highContrast=$highContrast', (
        WidgetTester tester,
      ) async {
        final TestGesture mouse = await _mouse(tester);
        await expectThemeGoldens(
          tester,
          name:
              'content_switcher_low_contrast'
              '${highContrast ? '_high_contrast' : ''}',
          size: const Size(620, 330),
          containsText: true,
          strict: true,
          directions: TextDirection.values.toSet(),
          mediaQuery: MediaQueryData(
            highContrast: highContrast,
            disableAnimations: true,
          ),
          builder: (_) => const _GoldenStates(),
          afterPump: (WidgetTester tester) async {
            // Row two is hovered at its start; row three holds the focus.
            _node(tester, 6).requestFocus();
            await mouse.moveTo(Offset.zero);
            await tester.pump();
            await _hover(tester, mouse, 3);
          },
        );
      });
    }

    testWidgets('narrow 2x text', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'content_switcher_low_contrast_scaled',
        size: const Size(200, 90),
        containsText: true,
        directions: TextDirection.values.toSet(),
        mediaQuery: const MediaQueryData(textScaler: TextScaler.linear(2)),
        builder: (_) => const Padding(
          padding: EdgeInsets.all(16),
          child: CarbonContentSwitcher(
            lowContrast: true,
            switches: _named,
            selectedIndex: 1,
          ),
        ),
      );
    });
  });
}

/// Every resting state, one hovered group and one focused group.
class _GoldenStates extends StatelessWidget {
  const _GoldenStates();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 24,
      children: <Widget>[
        SizedBox(
          width: 300,
          child: Column(
            spacing: 10,
            children: <Widget>[
              _switcher(selected: 0, size: CarbonFieldSize.sm),
              _switcher(selected: 1),
              _switcher(selected: 1),
              _switcher(selected: 0, size: CarbonFieldSize.lg),
              _switcher(selected: 1, disabled: <int>{2}),
              _switcher(selected: 1, disabled: <int>{0, 1, 2}),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: <Widget>[
            _switcher(selected: 0, size: CarbonFieldSize.sm, iconOnly: true),
            _switcher(selected: 1, iconOnly: true),
            _switcher(selected: 0, size: CarbonFieldSize.lg, iconOnly: true),
            _switcher(selected: 1, disabled: <int>{2}, iconOnly: true),
            _switcher(selected: 1, disabled: <int>{0, 1, 2}, iconOnly: true),
            const SizedBox(
              width: 250,
              child: CarbonContentSwitcher(
                lowContrast: true,
                switches: <CarbonSwitch>[
                  CarbonSwitch(text: 'List', icon: CarbonIcons.list),
                  CarbonSwitch(text: 'Grid', icon: CarbonIcons.grid),
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _switcher({
    required int selected,
    CarbonFieldSize size = CarbonFieldSize.md,
    Set<int> disabled = const <int>{},
    bool iconOnly = false,
  }) => CarbonContentSwitcher(
    lowContrast: true,
    size: size,
    selectedIndex: selected,
    onChanged: (_) {},
    switches: _segments(iconOnly: iconOnly, disabled: disabled),
  );
}
