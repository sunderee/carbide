// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

/// Checks that the bundled IBM Plex Sans covers code points added in v3.6.
///
/// VM-only: under `flutter test --platform chrome` the `rootBundle.load`
/// future for a font asset never completes (#271), and Chrome widget tests
/// render with a placeholder font regardless. Web font rendering in a
/// consuming app is covered by
/// `example/integration_test/font_resolution_test.dart`.
@TestOn('vm')
library;

import 'package:carbide/carbide.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/true_type_metrics.dart';

/// A sample of the code points IBM Plex Sans v3.6 added (#442).
///
/// None of them is in Plex Sans v3.5, so before the update they rendered from
/// a fallback font.
const List<int> _addedInVersion36 = <int>[
  // Manat, lari, som, Saudi riyal and the other new currency signs.
  0x20BC, 0x20BE, 0x20C0, 0x20C1, 0x20C3, 0x20C4,
  // Double vertical line, double exclamation mark, overline, double question
  // mark and two-em dash.
  0x2016, 0x203C, 0x203E, 0x2047, 0x2E3A,
  // Transliteration letters with a dot below.
  0x1E0C, 0x1E63,
];

/// Thai ko kai, which Plex Sans does not cover.
const int _uncovered = 0x0E01;

const Map<String, FontWeight> _sansAssets = <String, FontWeight>{
  'fonts/IBMPlexSans-Light.ttf': FontWeight.w300,
  'fonts/IBMPlexSans-Regular.ttf': FontWeight.w400,
  'fonts/IBMPlexSans-SemiBold.ttf': FontWeight.w600,
};

/// Large enough that one font unit is 0.2px: the Serif fallback differs from
/// Sans by a single unit for some samples, which the tolerance still rejects.
const double _fontSize = 200;

String _label(int codePoint) =>
    'U+${codePoint.toRadixString(16).toUpperCase().padLeft(4, '0')}';

void main() {
  final Map<String, TrueTypeMetrics> fonts = <String, TrueTypeMetrics>{};

  setUpAll(() async {
    for (final String asset in _sansAssets.keys) {
      fonts[asset] = TrueTypeMetrics(await rootBundle.load(asset));
    }
  });

  for (final MapEntry<String, FontWeight>(key: asset, value: weight)
      in _sansAssets.entries) {
    test('$asset covers the sampled v3.6 code points', () {
      final TrueTypeMetrics font = fonts[asset]!;
      expect(font.glyphFor(_uncovered), isNull);
      for (final int codePoint in _addedInVersion36) {
        expect(
          font.glyphFor(codePoint),
          isNotNull,
          reason: '$asset must cover ${_label(codePoint)}',
        );
      }
    });

    testWidgets('$asset renders the sampled v3.6 code points', (
      WidgetTester tester,
    ) async {
      final TrueTypeMetrics font = fonts[asset]!;
      final TextStyle style = CarbonTypeStyles.body01.copyWith(
        fontSize: _fontSize,
        fontWeight: weight,
        letterSpacing: 0,
      );
      for (final int codePoint in _addedInVersion36) {
        final String glyph = String.fromCharCode(codePoint);
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(child: Text(glyph, style: style)),
          ),
        );
        expect(
          tester.getSize(find.text(glyph)).width,
          closeTo(font.advanceOf(codePoint) * _fontSize, 0.05),
          reason:
              '${_label(codePoint)} must use the $asset advance, not a '
              'fallback font',
        );
      }
    });
  }
}
