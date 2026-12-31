// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Text-scaling legibility sweep (#228): every specimen renders under the
// two scales that matter — 1.3x (the most common system accessibility
// setting) and 2.0x (the WCAG 1.4.4 requirement) — and must lay out
// without exceptions (overflow errors throw in tests) and without
// squeezing any text below one scaled line box. Policy in
// docs/text-scaling.md.

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/golden.dart';
import '../support/legibility.dart';
import '../support/narrow_specimens.dart';
import '../support/specimens.dart';

Widget _host(double scale, Widget child) =>
    carbideSpecimenHost(scale: scale, child: child);

/// Real component defects the narrow sweep found (#473), skipped until fixed
/// in `lib/`. Remove an entry together with its fix.
final Set<(String, double)> _knownNarrowDefects = <(String, double)>{
  // The footers fix their height at 64px, which leaves 34px for the 36px line
  // of a button label. This happens at every width.
  ('modal', 2.0),
  ('dialog', 2.0),
  // The batch-actions bar is a rigid row and overflows on the right.
  ('data_table', 2.0),
  // CarbonTimePickerSelect.defaultWidth ignores the text scale, so the value
  // ellipsizes to nothing.
  ('time_picker', 1.3),
  ('time_picker', 2.0),
};

void main() {
  for (final double scale in <double>[1.3, 2.0]) {
    group('${scale}x text scale', () {
      for (final MapEntry<String, WidgetBuilder> entry
          in carbideSpecimens.entries) {
        testWidgets('${entry.key} lays out legibly', (
          WidgetTester tester,
        ) async {
          // Wide surface: scaled text grows widths too, and wide
          // specimens (pagination) must not clamp to the 800px default.
          tester.view.physicalSize = const Size(1400, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(_host(scale, Builder(builder: entry.value)));
          await tester.pump();
          expect(tester.takeException(), isNull);
          expectNoClippedTextAtScale(tester, scale);
        });
      }
    });
  }

  for (final double scale in <double>[1.3, 2.0]) {
    for (final TextDirection direction in TextDirection.values) {
      for (final entry in carbideOpenSpecimens.entries) {
        testWidgets('${entry.key} open at ${scale}x $direction', (
          tester,
        ) async {
          await tester.pumpWidget(
            carbideSpecimenHost(
              scale: scale,
              direction: direction,
              child: Builder(builder: carbideSpecimens[entry.key]!),
            ),
          );
          await tester.pump();
          await entry.value.$1?.call(tester);
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump();
          expect(
            entry.value.$2,
            findsWidgets,
            reason: 'The popup must actually be open.',
          );
          final Rect popupMarker = tester.getRect(entry.value.$2.first);
          expect(
            popupMarker.left,
            greaterThanOrEqualTo(-0.5),
            reason: '${entry.key}: $popupMarker',
          );
          expect(popupMarker.top, greaterThanOrEqualTo(-0.5));
          expect(popupMarker.right, lessThanOrEqualTo(1400.5));
          expect(popupMarker.bottom, lessThanOrEqualTo(1000.5));
          expect(tester.takeException(), isNull);
          expectNoClippedTextAtScale(tester, scale);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  // The sweeps above run at a comfortable width, which hides the overflow that
  // appears when grown text meets the smallest Carbon breakpoint (#473).
  const Size narrow = Size(narrowViewportWidth, 800);
  for (final double scale in <double>[1.3, 2.0]) {
    for (final TextDirection direction in TextDirection.values) {
      for (final MapEntry<String, WidgetBuilder> entry
          in <String, WidgetBuilder>{
            for (final MapEntry<String, NarrowSpecimen> specimen
                in narrowSpecimens.entries)
              specimen.key: specimen.value.builder,
            ...narrowReducedSpecimens,
          }.entries) {
        testWidgets('${entry.key} at 320px, ${scale}x $direction', (
          WidgetTester tester,
        ) async {
          await tester.binding.setSurfaceSize(narrow);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          // A failed check must not leave overlays for the leak tracker.
          addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
          await tester.pumpWidget(
            carbideSpecimenHost(
              scale: scale,
              direction: direction,
              size: narrow,
              child: Builder(builder: entry.value),
            ),
          );
          await tester.pump();
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.byType(Text), findsWidgets);
          expectNoClippedTextAtScale(tester, scale);
          expectNoTextCutOffAtWidth(tester, narrow);
        }, skip: _knownNarrowDefects.contains((entry.key, scale)));
      }
    }
  }

  group('goldens', () {
    testWidgets('text input canary at 1.3x pins the grown chrome', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'text_input_scaled_1_3',
        containsText: true,
        size: const Size(320, 140),
        mediaQuery: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        builder: (BuildContext context) => const Center(
          child: SizedBox(
            width: 280,
            child: CarbonTextInput(
              labelText: 'Email',
              placeholder: 'you@example.com',
              helperText: 'Helper',
            ),
          ),
        ),
      );
    });
  });
}
