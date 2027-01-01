// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/painted_paths.dart';

Widget _host(Widget child, {CarbonThemeData? theme}) => Directionality(
  textDirection: TextDirection.ltr,
  child: CarbonTheme(
    data: theme ?? CarbonThemeData.white,
    child: Align(alignment: Alignment.topLeft, child: child),
  ),
);

/// The paths of a [CarbonIconIndicator]'s icon, in paint order.
///
/// A foreground painter draws after its child, so those paths come last.
List<PaintedPath> _iconPaths(WidgetTester tester) {
  final List<PaintedPath> background = <PaintedPath>[];
  final List<PaintedPath> foreground = <PaintedPath>[];
  for (final Element element
      in find
          .descendant(
            of: find.byType(CarbonIconIndicator),
            matching: find.byType(CustomPaint),
          )
          .evaluate()) {
    final CustomPaint paint = element.widget as CustomPaint;
    final Size size = element.size!;
    if (paint.painter case final CustomPainter painter) {
      background.addAll(paintedPaths(painter, size));
    }
    if (paint.foregroundPainter case final CustomPainter painter) {
      foreground.insertAll(0, paintedPaths(painter, size));
    }
  }
  return <PaintedPath>[...background, ...foreground];
}

void main() {
  group('badge indicator', () {
    testWidgets('renders a dot when no count is given', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CarbonBadgeIndicator()));
      final Container dot = tester.widget<Container>(
        find.descendant(
          of: find.byType(CarbonBadgeIndicator),
          matching: find.byType(Container),
        ),
      );
      final BoxDecoration decoration = dot.decoration! as BoxDecoration;
      expect(decoration.shape, BoxShape.circle);
      expect(decoration.color, CarbonThemeData.white.supportError);
      expect(find.text('1'), findsNothing);
    });

    testWidgets('shows a count and caps it at 999+', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CarbonBadgeIndicator(count: 5)));
      expect(find.text('5'), findsOneWidget);

      await tester.pumpWidget(_host(const CarbonBadgeIndicator(count: 4000)));
      expect(find.text('999+'), findsOneWidget);
    });

    testWidgets('semantics: the dot reads New, counts read the capped text', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(const CarbonBadgeIndicator()));
      expect(find.bySemanticsLabel('New'), findsOneWidget);

      await tester.pumpWidget(_host(const CarbonBadgeIndicator(count: 1000)));
      expect(find.bySemanticsLabel('999+'), findsOneWidget);
      handle.dispose();
    });
  });

  group('icon indicator', () {
    testWidgets('renders the kind icon, colour, and label', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonIconIndicator(
            kind: CarbonIconIndicatorKind.failed,
            label: 'Failed',
          ),
        ),
      );
      final CarbonIcon icon = tester.widget<CarbonIcon>(
        find.byType(CarbonIcon),
      );
      expect(icon.icon, CarbonIcons.errorFilled);
      expect(icon.color, CarbonColors.red60); // light theme: status-red = red60
      expect(icon.size, 16);
      expect(find.text('Failed'), findsOneWidget);
    });

    testWidgets('status colour steps down on dark themes', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonIconIndicator(
            kind: CarbonIconIndicatorKind.succeeded,
            label: 'Succeeded',
          ),
          theme: CarbonThemeData.gray100,
        ),
      );
      final CarbonIcon icon = tester.widget<CarbonIcon>(
        find.byType(CarbonIcon),
      );
      // status-green is green50 on light, green40 on dark.
      expect(icon.color, CarbonColors.green40);
    });

    testWidgets('the 20px size uses body-compact-02', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonIconIndicator(
            kind: CarbonIconIndicatorKind.normal,
            label: 'Normal',
            size: 20,
          ),
        ),
      );
      expect(tester.widget<CarbonIcon>(find.byType(CarbonIcon)).size, 20);
      expect(
        tester.widget<Text>(find.text('Normal')).style!.fontSize,
        CarbonTypeStyles.bodyCompact02.fontSize,
      );
    });

    // Carbon v11.123.0 (472442bb88ab) _icon-indicator.scss:45-59. The points
    // are the middle of the bar and of the dot, in the 32px artwork.
    for (final (
          CarbonIconIndicatorKind kind,
          Offset bar,
          Offset dot,
          Color fill,
        )
        in <(CarbonIconIndicatorKind, Offset, Offset, Color)>[
          (
            CarbonIconIndicatorKind.cautionMajor,
            const Offset(16, 10.5),
            const Offset(16, 18.5),
            CarbonColors.orange40,
          ),
          (
            CarbonIconIndicatorKind.cautionMinor,
            const Offset(16, 16.5),
            const Offset(16, 24.5),
            CarbonColors.yellow30,
          ),
        ]) {
      void expectBlackMark(WidgetTester tester, Color fill) {
        final List<PaintedPath> paths = _iconPaths(tester);
        expect(paths.map((PaintedPath painted) => painted.color), <Color>[
          fill,
          fill,
          CarbonColors.black,
        ]);
        for (final Offset point in <Offset>[bar, dot]) {
          expect(paths.last.path.contains(point), isTrue);
          for (final PaintedPath painted in paths.take(2)) {
            expect(painted.path.contains(point), isFalse);
          }
        }
      }

      for (final CarbonThemeVariant variant in CarbonThemeVariant.values) {
        testWidgets('${kind.name} has a black mark (${variant.label})', (
          WidgetTester tester,
        ) async {
          for (final double size in <double>[16, 20]) {
            await tester.pumpWidget(
              _host(
                CarbonIconIndicator(kind: kind, label: 'Status', size: size),
                theme: variant.theme,
              ),
            );
            expectBlackMark(tester, fill);
            for (final Element element
                in find
                    .descendant(
                      of: find.byType(CarbonIconIndicator),
                      matching: find.byType(CustomPaint),
                    )
                    .evaluate()) {
              expect(element.size, Size.square(size));
            }
          }
        });
      }

      testWidgets('${kind.name} keeps its black mark with custom colors', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _host(
            CarbonIconIndicator(kind: kind, label: 'Status'),
            theme: CarbonThemeData.white.copyWith(
              statusOrange: CarbonColors.purple50,
              statusYellow: CarbonColors.purple50,
            ),
          ),
        );
        expectBlackMark(tester, CarbonColors.purple50);
      });
    }

    testWidgets('the other kinds paint only their icon, in one color', (
      WidgetTester tester,
    ) async {
      for (final CarbonIconIndicatorKind kind
          in CarbonIconIndicatorKind.values) {
        if (kind == CarbonIconIndicatorKind.cautionMajor ||
            kind == CarbonIconIndicatorKind.cautionMinor) {
          continue;
        }
        await tester.pumpWidget(
          _host(CarbonIconIndicator(kind: kind, label: kind.name)),
        );
        final CarbonIcon icon = tester.widget<CarbonIcon>(
          find.byType(CarbonIcon),
        );
        final List<PaintedPath> paths = _iconPaths(tester);
        expect(
          paths,
          hasLength(kind.icon.artworkFor(16).shapes.length),
          reason: kind.name,
        );
        expect(
          paths.map((PaintedPath painted) => painted.color),
          everyElement(icon.color),
          reason: kind.name,
        );
      }
    });

    test('rejects icon sizes other than 16 or 20', () {
      expect(
        () => CarbonIconIndicator(
          kind: CarbonIconIndicatorKind.normal,
          label: 'Normal',
          size: 18,
        ),
        throwsAssertionError,
      );
    });
  });

  group('shape indicator', () {
    testWidgets('renders a distinct shape, colour, and label', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonShapeIndicator(
            kind: CarbonShapeIndicatorKind.stable,
            label: 'Stable',
          ),
        ),
      );
      final CarbonIcon icon = tester.widget<CarbonIcon>(
        find.byType(CarbonIcon),
      );
      expect(icon.icon, CarbonIcons.circleFill);
      expect(icon.color, CarbonColors.green50);
      expect(find.text('Stable'), findsOneWidget);
    });

    // Carbon v11.123.0 (472442bb88ab) _shape-indicator.scss:53-75. The points
    // tell the outline ring from the inner shape, so swapped indexes fail.
    for (final (
          CarbonShapeIndicatorKind kind,
          int outlineIndex,
          Offset onOutline,
          Color fill,
          Color lightOutline,
        )
        in <(CarbonShapeIndicatorKind, int, Offset, Color, Color)>[
          (
            CarbonShapeIndicatorKind.medium,
            0,
            const Offset(8, 1.7),
            CarbonColors.orange40,
            CarbonColors.orange60,
          ),
          (
            CarbonShapeIndicatorKind.low,
            1,
            const Offset(3.5, 8),
            CarbonColors.yellow30,
            CarbonColors.yellow60,
          ),
          (
            CarbonShapeIndicatorKind.cautious,
            0,
            const Offset(8, 12.5),
            CarbonColors.yellow30,
            CarbonColors.yellow60,
          ),
        ]) {
      for (final CarbonThemeVariant variant in CarbonThemeVariant.values) {
        testWidgets('${kind.name} per-path colors (${variant.label})', (
          WidgetTester tester,
        ) async {
          await tester.pumpWidget(
            _host(
              CarbonShapeIndicator(kind: kind, label: kind.name),
              theme: variant.theme,
            ),
          );
          final List<PaintedPath> paths = paintedPathsOf(
            tester,
            find.byType(CarbonShapeIndicator),
          );
          expect(paths, hasLength(2));
          final PaintedPath outline = paths[outlineIndex];
          final PaintedPath inner = paths[1 - outlineIndex];
          final bool isLight = variant.theme.brightness == Brightness.light;
          expect(outline.color, isLight ? lightOutline : fill);
          expect(inner.color, fill);

          const Offset center = Offset(8, 9);
          expect(outline.path.contains(onOutline), isTrue);
          expect(outline.path.contains(center), isFalse);
          expect(inner.path.contains(onOutline), isFalse);
          expect(inner.path.contains(center), isTrue);
        });
      }
    }

    testWidgets('kinds that share an outlined shape stay in one color', (
      WidgetTester tester,
    ) async {
      for (final (CarbonShapeIndicatorKind kind, Color color)
          in <(CarbonShapeIndicatorKind, Color)>[
            (CarbonShapeIndicatorKind.high, CarbonColors.red60),
            (CarbonShapeIndicatorKind.undefined, CarbonColors.purple60),
            (CarbonShapeIndicatorKind.informative, CarbonColors.blue70),
          ]) {
        await tester.pumpWidget(
          _host(CarbonShapeIndicator(kind: kind, label: kind.name)),
        );
        expect(
          paintedPathsOf(
            tester,
            find.byType(CarbonShapeIndicator),
          ).map((PaintedPath painted) => painted.color),
          <Color>[color, color],
          reason: kind.name,
        );
      }
    });

    testWidgets('failed and draft use different shapes', (
      WidgetTester tester,
    ) async {
      expect(
        CarbonShapeIndicatorKind.failed.shape,
        isNot(CarbonShapeIndicatorKind.draft.shape),
      );
    });

    testWidgets('the 14px text size uses body-compact-01; others rejected', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonShapeIndicator(
            kind: CarbonShapeIndicatorKind.draft,
            label: 'Draft',
            textSize: 14,
          ),
        ),
      );
      expect(
        tester.widget<Text>(find.text('Draft')).style!.fontSize,
        CarbonTypeStyles.bodyCompact01.fontSize,
      );
      expect(
        () => CarbonShapeIndicator(
          kind: CarbonShapeIndicatorKind.draft,
          label: 'Draft',
          textSize: 13,
        ),
        throwsAssertionError,
      );
    });
  });

  group('semantics (#226)', () {
    testWidgets('icon and shape indicators expose their status as a '
        'semantic label', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      // Status conveyed by shape + label is the whole point of these
      // indicators; the label must therefore reach assistive technology.
      await tester.pumpWidget(
        _host(
          const CarbonIconIndicator(
            kind: CarbonIconIndicatorKind.failed,
            label: 'Failed',
          ),
        ),
      );
      expect(find.bySemanticsLabel('Failed'), findsOneWidget);

      await tester.pumpWidget(
        _host(
          const CarbonShapeIndicator(
            kind: CarbonShapeIndicatorKind.stable,
            label: 'Stable',
          ),
        ),
      );
      expect(find.bySemanticsLabel('Stable'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('outlined shapes are decorative and meet the guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      for (final CarbonShapeIndicatorKind kind in <CarbonShapeIndicatorKind>[
        CarbonShapeIndicatorKind.medium,
        CarbonShapeIndicatorKind.low,
        CarbonShapeIndicatorKind.cautious,
      ]) {
        await tester.pumpWidget(
          _host(CarbonShapeIndicator(kind: kind, label: 'Status')),
        );
        expect(find.bySemanticsLabel('Status'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(CarbonShapeIndicator),
            matching: find.byType(ExcludeSemantics),
          ),
          findsOneWidget,
        );
        await expectA11y(tester);
      }
      handle.dispose();
    });
  });

  group('goldens', () {
    Widget column(List<Widget> rows) => Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final Widget r in rows)
            Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: r),
        ],
      ),
    );

    testWidgets('icon indicators', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'icon_indicator',
        containsText: true,
        // Chrome draws placeholder glyphs about 1em wide, so leave room.
        size: const Size(300, 280),
        builder: (BuildContext context) => column(const <Widget>[
          CarbonIconIndicator(
            kind: CarbonIconIndicatorKind.failed,
            label: 'Failed',
          ),
          CarbonIconIndicator(
            kind: CarbonIconIndicatorKind.succeeded,
            label: 'Succeeded',
          ),
          CarbonIconIndicator(
            kind: CarbonIconIndicatorKind.inProgress,
            label: 'In progress',
          ),
          CarbonIconIndicator(
            kind: CarbonIconIndicatorKind.pending,
            label: 'Pending',
          ),
          CarbonIconIndicator(
            kind: CarbonIconIndicatorKind.cautionMajor,
            label: 'Caution major',
          ),
          CarbonIconIndicator(
            kind: CarbonIconIndicatorKind.cautionMinor,
            label: 'Caution minor',
          ),
          CarbonIconIndicator(
            kind: CarbonIconIndicatorKind.cautionMajor,
            label: 'Caution major',
            size: 20,
          ),
          CarbonIconIndicator(
            kind: CarbonIconIndicatorKind.cautionMinor,
            label: 'Caution minor',
            size: 20,
          ),
        ]),
      );
    });

    testWidgets('shape indicators', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'shape_indicator',
        containsText: true,
        size: const Size(200, 160),
        builder: (BuildContext context) => column(const <Widget>[
          CarbonShapeIndicator(
            kind: CarbonShapeIndicatorKind.critical,
            label: 'Critical',
          ),
          CarbonShapeIndicator(
            kind: CarbonShapeIndicatorKind.medium,
            label: 'Medium',
          ),
          CarbonShapeIndicator(
            kind: CarbonShapeIndicatorKind.low,
            label: 'Low',
          ),
          CarbonShapeIndicator(
            kind: CarbonShapeIndicatorKind.cautious,
            label: 'Cautious',
          ),
          CarbonShapeIndicator(
            kind: CarbonShapeIndicatorKind.stable,
            label: 'Stable',
          ),
        ]),
      );
    });

    testWidgets('badge indicators', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'badge_indicator',
        containsText: true,
        size: const Size(120, 80),
        builder: (BuildContext context) => column(const <Widget>[
          CarbonBadgeIndicator(),
          CarbonBadgeIndicator(count: 8),
          CarbonBadgeIndicator(count: 4000),
        ]),
      );
    });
  });
}
