// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';

Widget _host(Widget child, {double width = 300}) => Directionality(
  textDirection: TextDirection.ltr,
  child: CarbonTheme(
    data: CarbonThemeData.white,
    child: Center(
      child: SizedBox(width: width, child: child),
    ),
  ),
);

Finder _trackBox = find.descendant(
  of: find.byType(CarbonProgressBar),
  matching: find.byType(ColoredBox),
);

/// The status live regions under the pumped tree.
SemanticsFinder _liveRegions() => find.semantics.byPredicate(
  (SemanticsNode node) => node.getSemanticsData().flagsCollection.isLiveRegion,
);

/// The label of the only status live region, or null when there is none.
String? _liveLabel() {
  final List<SemanticsNode> nodes = _liveRegions().evaluate().toList();
  expect(nodes.length, lessThanOrEqualTo(1));
  return nodes.isEmpty ? null : nodes.single.label;
}

void main() {
  final CarbonThemeData theme = CarbonThemeData.white;

  group('spec locks (progress-bar/_progress-bar.scss)', () {
    testWidgets('track heights: big 8px, small 4px; min width 48', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(const CarbonProgressBar(label: 'L', value: 50)),
      );
      expect(tester.getSize(_trackBox.first).height, 8);

      await tester.pumpWidget(
        _host(
          const CarbonProgressBar(
            label: 'L',
            value: 50,
            size: CarbonProgressBarSize.small,
          ),
        ),
      );
      expect(tester.getSize(_trackBox.first).height, 4);
    });

    testWidgets('track reads the contextual borderSubtle token', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(const CarbonProgressBar(label: 'L', value: 50)),
      );
      final ColoredBox track = tester.widget<ColoredBox>(_trackBox.first);
      // At the root layer the contextual border-subtle is borderSubtle00
      // (the documented layer offset — level one would read borderSubtle01).
      expect(track.color, theme.borderSubtle00);
    });

    test('sizes and indeterminate cycle', () {
      expect(CarbonProgressBarSize.big.trackHeight, 8);
      expect(CarbonProgressBarSize.small.trackHeight, 4);
      expect(
        CarbonProgressBar.indeterminateCycle,
        const Duration(milliseconds: 1400),
      );
    });
  });

  group('determinate value', () {
    testWidgets('fraction = value / max, clamped; animates to target', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(const CarbonProgressBar(label: 'L', value: 42)),
      );
      await tester.pumpAndSettle();
      double widthFactor() => tester
          .widget<FractionallySizedBox>(find.byType(FractionallySizedBox))
          .widthFactor!;
      expect(widthFactor(), closeTo(0.42, 0.001));

      // Over-max clamps to 1.
      await tester.pumpWidget(
        _host(const CarbonProgressBar(label: 'L', value: 150)),
      );
      await tester.pumpAndSettle();
      expect(widthFactor(), 1);
    });

    testWidgets('bar color is interactive when active', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(const CarbonProgressBar(label: 'L', value: 42)),
      );
      await tester.pumpAndSettle();
      final ColoredBox bar = tester.widget<ColoredBox>(_trackBox.last);
      expect(bar.color, theme.interactive);
    });
  });

  group('statuses', () {
    testWidgets('finished: full success bar + checkmark icon', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonProgressBar(
            label: 'L',
            value: 10,
            status: CarbonProgressBarStatus.finished,
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Status fills the bar regardless of value.
      expect(
        tester
            .widget<FractionallySizedBox>(find.byType(FractionallySizedBox))
            .widthFactor,
        1,
      );
      expect(
        tester.widget<ColoredBox>(_trackBox.last).color,
        theme.supportSuccess,
      );
      final CarbonIconPainter icon =
          tester
                  .widget<CustomPaint>(
                    find.descendant(
                      of: find.byType(CarbonIcon),
                      matching: find.byType(CustomPaint),
                    ),
                  )
                  .painter!
              as CarbonIconPainter;
      expect(icon.color, theme.supportSuccess);
    });

    testWidgets('error: full error bar, error helper text color', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonProgressBar(
            label: 'L',
            value: 10,
            status: CarbonProgressBarStatus.error,
            helperText: 'Something failed',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<ColoredBox>(_trackBox.last).color,
        theme.supportError,
      );
      final Text helper = tester.widget<Text>(find.text('Something failed'));
      expect(helper.style!.color, theme.textError);
    });

    testWidgets('active helper text uses textSecondary', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonProgressBar(
            label: 'L',
            value: 10,
            helperText: 'Uploading',
          ),
        ),
      );
      expect(
        tester.widget<Text>(find.text('Uploading')).style!.color,
        theme.textSecondary,
      );
    });
  });

  group('indeterminate', () {
    testWidgets('active with no value sweeps; setting a value stops it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CarbonProgressBar(label: 'L')));
      // A painted sweep, not a FractionallySizedBox.
      expect(find.byType(FractionallySizedBox), findsNothing);
      expect(
        find.descendant(
          of: find.byType(CarbonProgressBar),
          matching: find.byType(CustomPaint),
        ),
        findsWidgets,
      );
      await tester.pump(const Duration(milliseconds: 200));
      // The controller is repeating: pumping does not settle.
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpWidget(
        _host(const CarbonProgressBar(label: 'L', value: 30)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FractionallySizedBox), findsOneWidget);
    });
  });

  group('motion (#235)', () {
    // Spec source: `_progress-bar.scss` — the determinate bar transitions
    // `transform $duration-fast-02 motion(standard, productive)`; the
    // indeterminate sweep is the 1400ms `progress-bar-indeterminate`
    // animation (locked in the spec-locks group above).
    testWidgets('spec lock: determinate fill is fast-02 × '
        'standard-productive', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(const CarbonProgressBar(label: 'L', value: 30)),
      );
      final TweenAnimationBuilder<double> fill = tester
          .widget<TweenAnimationBuilder<double>>(
            find.byType(TweenAnimationBuilder<double>),
          );
      expect(fill.duration, CarbonDuration.fast02);
      expect(fill.curve, CarbonEasing.standardProductive);
    });

    testWidgets('reduced motion: determinate value changes apply instantly', (
      WidgetTester tester,
    ) async {
      Widget bar(double value) => MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _host(CarbonProgressBar(label: 'L', value: value)),
      );
      await tester.pumpWidget(bar(30));
      expect(
        tester
            .widget<TweenAnimationBuilder<double>>(
              find.byType(TweenAnimationBuilder<double>),
            )
            .duration,
        Duration.zero,
      );
      await tester.pumpWidget(bar(60));
      await tester.pump();
      expect(
        tester
            .widget<FractionallySizedBox>(find.byType(FractionallySizedBox))
            .widthFactor,
        0.6,
      );
      expect(tester.hasRunningAnimations, isFalse);
    });

    // The sweep is essential motion: per Carbon's motion guidance it
    // communicates that work is still ongoing, so it deliberately keeps
    // running under MediaQueryData.disableAnimations.
    testWidgets('reduced motion: the indeterminate sweep keeps running', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _host(const CarbonProgressBar(label: 'L')),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.hasRunningAnimations, isTrue);
    });
  });

  // ProgressBar.tsx @ v11.123.0 caps the reported value at 0 on error and at
  // max when finished (:93-97), sets aria-invalid on error (:170) and
  // describes the bar with its helper text (:172).
  group('semantics (#455)', () {
    for (final (
          String name,
          CarbonProgressBar bar,
          String value,
          SemanticsValidationResult validation,
        )
        in <(String, CarbonProgressBar, String, SemanticsValidationResult)>[
          (
            'active determinate',
            const CarbonProgressBar(
              label: 'Upload',
              value: 42,
              helperText: '42 of 100 MB',
            ),
            '42%',
            SemanticsValidationResult.none,
          ),
          (
            'indeterminate',
            const CarbonProgressBar(
              label: 'Upload',
              helperText: '42 of 100 MB',
            ),
            '',
            SemanticsValidationResult.none,
          ),
          (
            'finished',
            const CarbonProgressBar(
              label: 'Upload',
              value: 10,
              status: CarbonProgressBarStatus.finished,
              helperText: '42 of 100 MB',
            ),
            '100%',
            SemanticsValidationResult.none,
          ),
          (
            'error',
            const CarbonProgressBar(
              label: 'Upload',
              value: 40,
              status: CarbonProgressBarStatus.error,
              helperText: '42 of 100 MB',
            ),
            '0%',
            SemanticsValidationResult.invalid,
          ),
        ]) {
      testWidgets('$name: label, value, hint and validation result', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(_host(bar));
        expect(
          tester.getSemantics(find.bySemanticsLabel('Upload')),
          isSemantics(
            label: 'Upload',
            value: value,
            hint: '42 of 100 MB',
            validationResult: validation,
          ),
        );
        // The helper text is the hint, not a second node read after it.
        expect(find.semantics.byLabel('42 of 100 MB'), findsNothing);
        expect(_liveRegions(), findsNothing);
        handle.dispose();
      });
    }

    testWidgets('an error never reports the full bar it draws', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      for (final double? value in <double?>[null, 0, 40, 100, 150]) {
        await tester.pumpWidget(
          _host(
            CarbonProgressBar(
              label: 'Upload',
              value: value,
              status: CarbonProgressBarStatus.error,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<FractionallySizedBox>(find.byType(FractionallySizedBox))
              .widthFactor,
          1,
        );
        expect(
          tester.getSemantics(find.bySemanticsLabel('Upload')),
          isSemantics(
            label: 'Upload',
            value: '0%',
            validationResult: SemanticsValidationResult.invalid,
          ),
          reason: 'value: $value',
        );
      }
      handle.dispose();
    });

    testWidgets('without helper text there is no hint', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      for (final String? helperText in <String?>[null, '']) {
        await tester.pumpWidget(
          _host(
            CarbonProgressBar(
              label: 'Upload',
              value: 42,
              helperText: helperText,
            ),
          ),
        );
        expect(
          tester.getSemantics(find.bySemanticsLabel('Upload')),
          isSemantics(label: 'Upload', value: '42%', hint: ''),
        );
      }
      handle.dispose();
    });
  });

  // Upstream's polite live region sits inside the helper text and reads
  // Done, Error or Loading (ProgressBar.tsx:178-189). Flutter announces a
  // live region whenever its label changes, so the label history below is
  // exactly what assistive technology hears.
  group('status announcements (#455)', () {
    Widget bar(
      CarbonProgressBarStatus status, {
      String? helperText = 'Uploading files',
      double value = 40,
    }) => _host(
      CarbonProgressBar(
        label: 'Upload',
        value: value,
        status: status,
        helperText: helperText,
      ),
    );

    for (final (CarbonProgressBarStatus status, String word)
        in <(CarbonProgressBarStatus, String)>[
          (CarbonProgressBarStatus.error, 'Error'),
          (CarbonProgressBarStatus.finished, 'Done'),
        ]) {
      testWidgets('active → ${status.name} announces $word once', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        final List<String?> heard = <String?>[];
        Future<void> pump(Widget widget) async {
          await tester.pumpWidget(widget);
          final String? label = _liveLabel();
          if (heard.isEmpty || heard.last != label) {
            heard.add(label);
          }
        }

        await pump(bar(CarbonProgressBarStatus.active));
        await pump(bar(status));
        // Later rebuilds, value and helper changes keep the same label, so
        // nothing is announced again.
        await pump(bar(status));
        await pump(bar(status, value: 80));
        await pump(bar(status, helperText: 'Upload complete'));
        await tester.pumpAndSettle();

        expect(heard, <String?>[null, word]);
        expect(_liveRegions(), findsOneWidget);
        expect(
          _liveRegions().evaluate().single,
          isSemantics(label: word, isLiveRegion: true),
        );
        // The live region is the only channel: no imperative announcement
        // doubles it.
        expect(tester.takeAnnouncements(), isEmpty);
        handle.dispose();
      });
    }

    testWidgets('returning to active announces Loading', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(bar(CarbonProgressBarStatus.error));
      expect(_liveRegions(), findsNothing);
      await tester.pumpWidget(bar(CarbonProgressBarStatus.active));
      expect(_liveLabel(), 'Loading');
      await tester.pumpWidget(bar(CarbonProgressBarStatus.finished));
      expect(_liveLabel(), 'Done');
      handle.dispose();
    });

    testWidgets('mounting in any status announces nothing', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      for (final CarbonProgressBarStatus status
          in CarbonProgressBarStatus.values) {
        await tester.pumpWidget(bar(status));
        expect(_liveRegions(), findsNothing, reason: status.name);
        await tester.pumpWidget(const SizedBox.shrink());
      }
      handle.dispose();
    });

    testWidgets('no helper text, no announcement', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      for (final String? helperText in <String?>[null, '']) {
        await tester.pumpWidget(
          bar(CarbonProgressBarStatus.active, helperText: helperText),
        );
        await tester.pumpWidget(
          bar(CarbonProgressBarStatus.error, helperText: helperText),
        );
        expect(_liveRegions(), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
      }
      handle.dispose();
    });

    testWidgets('restoring the helper text does not replay the status', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(bar(CarbonProgressBarStatus.active));
      await tester.pumpWidget(bar(CarbonProgressBarStatus.error));
      expect(_liveLabel(), 'Error');
      await tester.pumpWidget(
        bar(CarbonProgressBarStatus.error, helperText: null),
      );
      expect(_liveRegions(), findsNothing);
      await tester.pumpWidget(bar(CarbonProgressBarStatus.error));
      expect(_liveRegions(), findsNothing);
      // A status that changes as the helper text appears is not announced
      // either, as upstream inserts its live region already filled.
      await tester.pumpWidget(
        bar(CarbonProgressBarStatus.active, helperText: null),
      );
      await tester.pumpWidget(bar(CarbonProgressBarStatus.finished));
      expect(_liveRegions(), findsNothing);
      handle.dispose();
    });

    testWidgets('status labels are overridable for localization', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      Widget localized(CarbonProgressBarStatus status) => _host(
        CarbonProgressBar(
          label: 'Téléversement',
          value: 40,
          status: status,
          helperText: '40 Mo sur 100 Mo',
          activeStatusLabel: 'Chargement',
          finishedStatusLabel: 'Terminé',
          errorStatusLabel: 'Erreur',
        ),
      );
      await tester.pumpWidget(localized(CarbonProgressBarStatus.active));
      await tester.pumpWidget(localized(CarbonProgressBarStatus.error));
      expect(_liveLabel(), 'Erreur');
      await tester.pumpWidget(localized(CarbonProgressBarStatus.finished));
      expect(_liveLabel(), 'Terminé');
      await tester.pumpWidget(localized(CarbonProgressBarStatus.active));
      expect(_liveLabel(), 'Chargement');
      handle.dispose();
    });
  });

  // Progress bars own no tap target, so both guideline axes apply in full.
  group('guidelines (#226, #455)', () {
    for (final TextDirection direction in TextDirection.values) {
      for (final bool highContrast in <bool>[false, true]) {
        testWidgets('every status, ${direction.name}, '
            'highContrast: $highContrast', (WidgetTester tester) async {
          final SemanticsHandle handle = tester.ensureSemantics();
          // Each step changes the status, so the finished and error steps
          // also carry the live region.
          for (final (CarbonProgressBarStatus status, double? value)
              in <(CarbonProgressBarStatus, double?)>[
                (CarbonProgressBarStatus.active, 42),
                (CarbonProgressBarStatus.active, null),
                (CarbonProgressBarStatus.finished, 100),
                (CarbonProgressBarStatus.error, 40),
              ]) {
            await tester.pumpWidget(
              MediaQuery(
                data: MediaQueryData(highContrast: highContrast),
                child: Directionality(
                  textDirection: direction,
                  child: CarbonTheme(
                    data: theme,
                    child: Center(
                      child: SizedBox(
                        width: 300,
                        child: CarbonProgressBar(
                          label: 'Upload',
                          value: value,
                          status: status,
                          helperText: 'Uploading files',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            // High contrast inks the track border token.
            expect(
              tester.widget<ColoredBox>(_trackBox.first).color,
              (highContrast ? CarbonThemeData.highContrast(theme) : theme)
                  .borderSubtle00,
            );
            await expectA11y(tester);
          }
          handle.dispose();
        });
      }
    }
  });

  testWidgets('progress bar states across themes', (WidgetTester tester) async {
    await expectThemeGoldens(
      tester,
      name: 'progress_bar',
      // Direction-sensitive geometry (#227): mirrored fill / side
      // accent / overlay side re-snapshots under RTL.
      directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
      containsText: true,
      size: const Size(320, 240),
      builder: (BuildContext context) => const Center(
        child: SizedBox(
          width: 280,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              CarbonProgressBar(
                label: 'Determinate',
                value: 65,
                helperText: '65%',
              ),
              SizedBox(height: 16),
              CarbonProgressBar(
                label: 'Finished',
                value: 100,
                status: CarbonProgressBarStatus.finished,
              ),
              SizedBox(height: 16),
              CarbonProgressBar(
                label: 'Error',
                value: 40,
                status: CarbonProgressBarStatus.error,
                helperText: 'Upload failed',
              ),
              SizedBox(height: 16),
              CarbonProgressBar(
                label: 'Small',
                value: 30,
                size: CarbonProgressBarSize.small,
              ),
            ],
          ),
        ),
      ),
    );
  });

  testWidgets('progress bar types and indeterminate across themes', (
    WidgetTester tester,
  ) async {
    // 350ms = 25% of the 1400ms indeterminate cycle: a deterministic stripe
    // position (the determinate bars have settled by then).
    await expectThemeGoldens(
      tester,
      name: 'progress_bar_types',
      containsText: true,
      size: const Size(320, 220),
      pumpBeforeSnapshot: const Duration(milliseconds: 350),
      builder: (BuildContext context) => const Center(
        child: SizedBox(
          width: 280,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              CarbonProgressBar(label: 'Indeterminate'),
              SizedBox(height: 16),
              CarbonProgressBar(
                label: 'Inline',
                value: 60,
                type: CarbonProgressBarType.inline,
              ),
              SizedBox(height: 16),
              CarbonProgressBar(
                label: 'Indented',
                value: 45,
                type: CarbonProgressBarType.indented,
                helperText: 'Indented helper',
              ),
            ],
          ),
        ),
      ),
    );
  });
}
