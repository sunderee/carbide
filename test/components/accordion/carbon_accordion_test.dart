// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/specimens.dart';
import '../../support/tab_traversal.dart';

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: CarbonTheme(
    data: CarbonThemeData.white,
    child: Center(child: SizedBox(width: 360, child: child)),
  ),
);

double _bodyFactor(WidgetTester tester, String body) => tester
    .widget<Align>(
      find.ancestor(of: find.text(body), matching: find.byType(Align)).first,
    )
    .heightFactor!;

/// Renders the accordion under [_flushHost] and returns a pixel reader.
///
/// Reading pixels rather than paint calls also proves the paint order: a
/// hovered row has to cover the rules its neighbours draw.
Future<Color Function(double x, double y)> _capture(WidgetTester tester) async {
  final RenderRepaintBoundary boundary = tester.renderObject(
    find.byKey(_boundaryKey),
  );
  late final ByteData bytes;
  late final int width;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage();
    width = image.width;
    bytes = (await image.toByteData())!;
    image.dispose();
  });
  return (double x, double y) {
    final int offset = (y.floor() * width + x.floor()) * 4;
    return Color.fromARGB(
      bytes.getUint8(offset + 3),
      bytes.getUint8(offset),
      bytes.getUint8(offset + 1),
      bytes.getUint8(offset + 2),
    );
  };
}

const Key _boundaryKey = ValueKey<String>('accordion-pixels');

/// Draws [child] 360px wide, 10px below the top of the boundary.
Widget _flushHost(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: CarbonTheme(
    data: CarbonThemeData.white,
    child: Align(
      alignment: Alignment.topLeft,
      child: RepaintBoundary(
        key: _boundaryKey,
        child: ColoredBox(
          color: CarbonThemeData.white.background,
          child: SizedBox(
            width: 360,
            height: 300,
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

Future<void> _hover(WidgetTester tester, String title) async {
  final TestGesture mouse = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: tester.getCenter(find.text(title)));
  await tester.pumpAndSettle();
}

void main() {
  final CarbonThemeData theme = CarbonThemeData.white;

  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('motion', () {
    testWidgets('spec tokens match _accordion.scss', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonAccordion(
            children: <Widget>[
              CarbonAccordionItem(title: 'A', child: Text('Body')),
            ],
          ),
        ),
      );
      // `__arrow`: all $duration-fast-02 motion(standard, productive).
      final AnimatedRotation chevron = tester.widget(
        find.byType(AnimatedRotation),
      );
      expect(chevron.duration, CarbonDuration.fast02);
      expect(chevron.curve, CarbonEasing.standardProductive);
      // `__heading:hover`: background motion(standard, productive)
      // $duration-fast-02.
      final AnimatedContainer header = tester.widget(
        find.byType(AnimatedContainer),
      );
      expect(header.duration, CarbonDuration.fast02);
      expect(header.curve, CarbonEasing.standardProductive);
      // `__wrapper`: all $duration-fast-02 motion(entrance, productive).
      final TweenAnimationBuilder<double> fold = tester.widget(
        find.byType(TweenAnimationBuilder<double>),
      );
      expect(fold.duration, CarbonDuration.fast02);
      expect(fold.curve, CarbonEasing.entranceProductive);
    });

    testWidgets('reduced motion opens instantly', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: CarbonAccordion(
              children: <Widget>[
                CarbonAccordionItem(title: 'A', child: Text('Body')),
              ],
            ),
          ),
        ),
      );
      expect(
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).duration,
        Duration.zero,
      );
      expect(
        tester
            .widget<TweenAnimationBuilder<double>>(
              find.byType(TweenAnimationBuilder<double>),
            )
            .duration,
        Duration.zero,
      );
      // The body fold is fully open on the next frame.
      await tester.tap(find.text('A'));
      await tester.pump();
      await tester.pump();
      expect(_bodyFactor(tester, 'Body'), 1);
    });
  });

  group('toggle', () {
    testWidgets('tapping the title expands and collapses the body', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonAccordion(
            children: <Widget>[
              CarbonAccordionItem(title: 'Section', child: Text('Body')),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_bodyFactor(tester, 'Body'), 0);
      await tester.tap(find.text('Section'));
      await tester.pumpAndSettle();
      expect(_bodyFactor(tester, 'Body'), 1);
      await tester.tap(find.text('Section'));
      await tester.pumpAndSettle();
      expect(_bodyFactor(tester, 'Body'), 0);
    });

    testWidgets('initiallyOpen starts expanded', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          const CarbonAccordion(
            children: <Widget>[
              CarbonAccordionItem(
                title: 'Section',
                initiallyOpen: true,
                child: Text('Body'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_bodyFactor(tester, 'Body'), 1);
    });

    testWidgets('Enter toggles via the keyboard', (WidgetTester tester) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _host(
          CarbonAccordion(
            children: <Widget>[
              CarbonAccordionItem(
                title: 'Section',
                focusNode: node,
                child: const Text('Body'),
              ),
            ],
          ),
        ),
      );
      node.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_bodyFactor(tester, 'Body'), 1);
    });

    testWidgets('items are independent (multiple open)', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonAccordion(
            children: <Widget>[
              CarbonAccordionItem(title: 'One', child: Text('Body one')),
              CarbonAccordionItem(title: 'Two', child: Text('Body two')),
            ],
          ),
        ),
      );
      await tester.tap(find.text('One'));
      await tester.tap(find.text('Two'));
      await tester.pumpAndSettle();
      expect(_bodyFactor(tester, 'Body one'), 1);
      expect(_bodyFactor(tester, 'Body two'), 1);
    });

    testWidgets('disabled item does not toggle', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          const CarbonAccordion(
            children: <Widget>[
              CarbonAccordionItem(
                title: 'Section',
                disabled: true,
                child: Text('Body'),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Section'));
      await tester.pumpAndSettle();
      expect(_bodyFactor(tester, 'Body'), 0);
      expect(
        tester.widget<Text>(find.text('Section')).style!.color,
        theme.textDisabled,
      );
    });
  });

  group('keyboard', () {
    testWidgets('Space opens and closes the focused item', (
      WidgetTester tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      final List<bool> changes = <bool>[];
      await tester.pumpWidget(
        _host(
          CarbonAccordion(
            children: <Widget>[
              CarbonAccordionItem(
                title: 'Section',
                focusNode: node,
                onOpenChanged: changes.add,
                child: const Text('Body'),
              ),
            ],
          ),
        ),
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.space);
      expect(_bodyFactor(tester, 'Body'), 1);
      await pressKey(tester, LogicalKeyboardKey.space);
      expect(_bodyFactor(tester, 'Body'), 0);
      expect(changes, <bool>[true, false]);
      expect(node.hasPrimaryFocus, isTrue);
    });

    testWidgets('Tab skips a disabled item', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          tabTraversal(
            const CarbonAccordion(
              children: <Widget>[
                CarbonAccordionItem(
                  title: 'Disabled',
                  disabled: true,
                  child: Text('Hidden'),
                ),
                CarbonAccordionItem(title: 'Enabled', child: Text('Body')),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.tab);
      await pressKey(tester, LogicalKeyboardKey.space);
      expect(_bodyFactor(tester, 'Hidden'), 0);
      expect(_bodyFactor(tester, 'Body'), 1);
    });
  });

  group('size and align', () {
    Widget accordion({
      CarbonFieldSize size = CarbonFieldSize.md,
      CarbonAccordionAlign align = CarbonAccordionAlign.end,
      TextDirection direction = TextDirection.ltr,
    }) => _host(
      Directionality(
        textDirection: direction,
        child: CarbonAccordion(
          size: size,
          align: align,
          children: const <Widget>[
            CarbonAccordionItem(title: 'Section', child: Text('Body')),
          ],
        ),
      ),
    );

    // `_accordion.scss` maps sm/md/lg to the 32/40/48px layout sizes.
    for (final (CarbonFieldSize size, double height)
        in <(CarbonFieldSize, double)>[
          (CarbonFieldSize.sm, 32),
          (CarbonFieldSize.md, 40),
          (CarbonFieldSize.lg, 48),
        ]) {
      testWidgets('${size.name} title row is ${height.toInt()}px', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(accordion(size: size));
        expect(tester.getSize(find.byType(AnimatedContainer)).height, height);
      });
    }

    test('xs is rejected', () {
      expect(
        () => CarbonAccordion(
          size: CarbonFieldSize.xs,
          children: const <Widget>[],
        ),
        throwsAssertionError,
      );
    });

    for (final TextDirection direction in TextDirection.values) {
      for (final CarbonAccordionAlign align in CarbonAccordionAlign.values) {
        testWidgets('${align.name} places the chevron in ${direction.name}', (
          WidgetTester tester,
        ) async {
          await tester.pumpWidget(
            accordion(align: align, direction: direction),
          );
          final Rect row = tester.getRect(find.byType(AnimatedContainer));
          final Rect chevron = tester.getRect(find.byType(CarbonIcon));
          final Rect title = tester.getRect(find.text('Section'));
          final bool left =
              (align == CarbonAccordionAlign.start) ==
              (direction == TextDirection.ltr);
          // The chevron keeps the 16px row inset on its own side.
          if (left) {
            expect(chevron.left - row.left, CarbonSpacing.spacing05);
            expect(title.left, greaterThanOrEqualTo(chevron.right));
          } else {
            expect(row.right - chevron.right, CarbonSpacing.spacing05);
            expect(title.right, lessThanOrEqualTo(chevron.left));
          }
        });
      }
    }
  });

  group('flush', () {
    final Color rule = theme.borderSubtle00;
    final Color page = theme.background;
    final Color hover = theme.layerHover01;

    CarbonAccordion accordion({
      bool flush = true,
      CarbonAccordionAlign align = CarbonAccordionAlign.end,
      bool secondDisabled = false,
      FocusNode? secondFocusNode,
    }) => CarbonAccordion(
      flush: flush,
      align: align,
      children: <Widget>[
        const CarbonAccordionItem(title: 'One', child: Text('Body one')),
        CarbonAccordionItem(
          title: 'Two',
          disabled: secondDisabled,
          focusNode: secondFocusNode,
          child: const Text('Body two'),
        ),
        const CarbonAccordionItem(title: 'Three', child: Text('Body three')),
      ],
    );

    test('is off by default', () {
      expect(const CarbonAccordion(children: <Widget>[]).flush, isFalse);
      expect(const CarbonAccordionSkeleton().flush, isFalse);
    });

    testWidgets('insets every rule and closes the list', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_flushHost(accordion()));
      final Color Function(double, double) pixel = await _capture(tester);
      // Four 1px rules around three 40px title rows.
      expect(tester.getSize(find.byType(CarbonAccordion)).height, 124);
      for (final double y in <double>[10, 51, 92, 133]) {
        expect(pixel(15, y), page, reason: 'y=$y start inset');
        expect(pixel(16, y), rule, reason: 'y=$y start');
        expect(pixel(343, y), rule, reason: 'y=$y end');
        expect(pixel(344, y), page, reason: 'y=$y end inset');
      }
    });

    testWidgets('off keeps full-width rules', (WidgetTester tester) async {
      await tester.pumpWidget(_flushHost(accordion(flush: false)));
      final Color Function(double, double) pixel = await _capture(tester);
      for (final double y in <double>[10, 50, 90]) {
        expect(pixel(0, y), rule, reason: 'y=$y');
        expect(pixel(359, y), rule, reason: 'y=$y');
      }
    });

    testWidgets('has no effect when aligned to the start', (
      WidgetTester tester,
    ) async {
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      Future<(Size, Uint8List)> render({required bool flush}) async {
        await tester.pumpWidget(
          _flushHost(
            accordion(flush: flush, align: CarbonAccordionAlign.start),
          ),
        );
        await mouse.moveTo(tester.getCenter(find.text('Two')));
        await tester.pumpAndSettle();
        late final Uint8List pixels;
        await tester.runAsync(() async {
          final ui.Image image = await tester
              .renderObject<RenderRepaintBoundary>(find.byKey(_boundaryKey))
              .toImage();
          pixels = (await image.toByteData())!.buffer.asUint8List();
          image.dispose();
        });
        return (tester.getSize(find.byType(CarbonAccordion)), pixels);
      }

      final (Size plainSize, Uint8List plain) = await render(flush: false);
      await tester.pumpWidget(const SizedBox());
      final (Size flushSize, Uint8List flushed) = await render(flush: true);
      expect(flushSize, plainSize);
      expect(flushed, plain);
    });

    testWidgets('a hovered row covers the rules on both sides', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_flushHost(accordion()));
      await _hover(tester, 'Two');
      final Color Function(double, double) pixel = await _capture(tester);
      for (final double x in <double>[0, 16, 180, 343, 359]) {
        expect(pixel(x, 51), hover, reason: 'x=$x above');
        expect(pixel(x, 92), hover, reason: 'x=$x below');
      }
      // The outer rules are untouched.
      expect(pixel(180, 10), rule);
      expect(pixel(180, 133), rule);
    });

    testWidgets('a hovered focused row leaves the rules visible', (
      WidgetTester tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(_flushHost(accordion(secondFocusNode: node)));
      node.requestFocus();
      await _hover(tester, 'Two');
      final Color Function(double, double) pixel = await _capture(tester);
      for (final double y in <double>[51, 92]) {
        expect(pixel(0, y), page, reason: 'y=$y inset');
        expect(pixel(180, y), rule, reason: 'y=$y rule');
      }
    });

    testWidgets('a hovered disabled row leaves the rules visible', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_flushHost(accordion(secondDisabled: true)));
      await _hover(tester, 'Two');
      final Color Function(double, double) pixel = await _capture(tester);
      for (final double y in <double>[51, 92]) {
        expect(pixel(0, y), page, reason: 'y=$y inset');
        expect(pixel(180, y), rule, reason: 'y=$y rule');
      }
    });

    testWidgets('the hover lines follow the fill and reduced motion', (
      WidgetTester tester,
    ) async {
      final Finder lines = find.byType(TweenAnimationBuilder<Color?>);
      await tester.pumpWidget(_flushHost(accordion()));
      final TweenAnimationBuilder<Color?> animated = tester.widget(lines.first);
      expect(animated.duration, CarbonDuration.fast02);
      expect(animated.curve, CarbonEasing.standardProductive);

      await tester.pumpWidget(
        _flushHost(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: accordion(),
          ),
        ),
      );
      expect(
        tester.widget<TweenAnimationBuilder<Color?>>(lines.first).duration,
        Duration.zero,
      );
    });

    testWidgets('switching flush keeps an open item open', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_flushHost(accordion(flush: false)));
      await tester.tap(find.text('Two'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_flushHost(accordion()));
      await tester.pumpAndSettle();
      expect(_bodyFactor(tester, 'Body two'), 1);
    });

    testWidgets('an empty flush accordion takes no space', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _flushHost(const CarbonAccordion(flush: true, children: <Widget>[])),
      );
      expect(tester.getSize(find.byType(CarbonAccordion)).height, 0);
    });

    testWidgets('the skeleton matches the loaded accordion', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _flushHost(const CarbonAccordionSkeleton(count: 3, flush: true)),
      );
      final Color Function(double, double) pixel = await _capture(tester);
      expect(tester.getSize(find.byType(CarbonAccordionSkeleton)).height, 124);
      for (final double y in <double>[10, 51, 92, 133]) {
        expect(pixel(15, y), page, reason: 'y=$y start inset');
        expect(pixel(16, y), rule, reason: 'y=$y start');
        expect(pixel(343, y), rule, reason: 'y=$y end');
        expect(pixel(344, y), page, reason: 'y=$y end inset');
      }
      final Rect bar = tester.getRect(find.byType(CarbonSkeleton).first);
      expect(bar.left, CarbonSpacing.spacing05);

      await tester.pumpWidget(
        _flushHost(const CarbonAccordionSkeleton(count: 0, flush: true)),
      );
      expect(tester.getSize(find.byType(CarbonAccordionSkeleton)).height, 0);
    });
  });

  group('controlled', () {
    testWidgets('open + onOpenChanged are honoured', (
      WidgetTester tester,
    ) async {
      bool? changed;
      await tester.pumpWidget(
        _host(
          CarbonAccordion(
            children: <Widget>[
              CarbonAccordionItem(
                title: 'Section',
                open: false,
                onOpenChanged: (bool v) => changed = v,
                child: const Text('Body'),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Section'));
      await tester.pumpAndSettle();
      expect(changed, isTrue);
      // Controlled: stays closed until the parent flips `open`.
      expect(_bodyFactor(tester, 'Body'), 0);
    });
  });

  group('semantics', () {
    testWidgets('header is a button exposing expanded state', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          const CarbonAccordion(
            children: <Widget>[
              CarbonAccordionItem(
                title: 'Section',
                initiallyOpen: true,
                child: Text('Body'),
              ),
            ],
          ),
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Section')),
        isSemantics(label: 'Section', isButton: true, isExpanded: true),
      );
      handle.dispose();
    });

    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      // The md header is 40px (_accordion.scss layout.use('size',
      // $default: 'md')) — below the 48dp android guideline, so pump the
      // real lg (48px) variant instead.
      await tester.pumpWidget(
        _host(
          const CarbonAccordion(
            size: CarbonFieldSize.lg,
            children: <Widget>[
              CarbonAccordionItem(title: 'Section', child: Text('Body')),
            ],
          ),
        ),
      );
      await expectA11y(tester);
      handle.dispose();
    });
  });

  group('goldens', () {
    testWidgets('accordion across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'accordion',
        containsText: true,
        size: const Size(360, 260),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => const Center(
          child: SizedBox(
            width: 320,
            child: CarbonAccordion(
              children: <Widget>[
                CarbonAccordionItem(
                  title: 'Getting started',
                  initiallyOpen: true,
                  child: Text('A short description of how to begin.'),
                ),
                CarbonAccordionItem(
                  title: 'Configuration',
                  child: Text('Hidden body.'),
                ),
                CarbonAccordionItem(
                  title: 'Unavailable',
                  disabled: true,
                  child: Text('Hidden body.'),
                ),
              ],
            ),
          ),
        ),
        afterPump: (WidgetTester tester) async {
          await tester.pumpAndSettle();
        },
      );
    });
  });

  group('flush goldens', () {
    testWidgets('flush accordion with a hovered row across themes', (
      WidgetTester tester,
    ) async {
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await expectThemeGoldens(
        tester,
        name: 'accordion_flush',
        containsText: true,
        size: const Size(360, 260),
        builder: (BuildContext context) => const Center(
          child: SizedBox(
            width: 320,
            child: CarbonAccordion(
              flush: true,
              children: <Widget>[
                CarbonAccordionItem(
                  title: 'Getting started',
                  initiallyOpen: true,
                  child: Text('A short description of how to begin.'),
                ),
                CarbonAccordionItem(
                  title: 'Configuration',
                  child: Text('Hidden body.'),
                ),
                CarbonAccordionItem(
                  title: 'Unavailable',
                  disabled: true,
                  child: Text('Hidden body.'),
                ),
              ],
            ),
          ),
        ),
        afterPump: (WidgetTester tester) async {
          await tester.pumpAndSettle();
          await mouse.moveTo(tester.getCenter(find.text('Configuration')));
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('flush skeleton across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'accordion_flush_skeleton',
        size: const Size(360, 180),
        builder: (BuildContext context) => const Center(
          child: SizedBox(
            width: 320,
            child: CarbonAccordionSkeleton(count: 3, flush: true),
          ),
        ),
      );
    });
  });

  group('reading order', () {
    for (final TextDirection direction in TextDirection.values) {
      testWidgets('each heading precedes its open body, ${direction.name}', (
        tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          carbideSpecimenHost(
            direction: direction,
            child: const SizedBox(
              width: 360,
              child: CarbonAccordion(
                children: <Widget>[
                  CarbonAccordionItem(
                    title: 'First',
                    initiallyOpen: true,
                    child: Text('First body'),
                  ),
                  CarbonAccordionItem(
                    title: 'Second',
                    child: Text('Second body'),
                  ),
                  CarbonAccordionItem(
                    title: 'Third',
                    initiallyOpen: true,
                    child: Text('Third body'),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(traversalLabels(tester), <String>[
          'First',
          'First body',
          'Second',
          'Third',
          'Third body',
        ]);
        handle.dispose();
      });
    }
  });
}
