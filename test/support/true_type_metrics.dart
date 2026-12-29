// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'dart:typed_data';

/// Reads glyph coverage and horizontal advances straight from TrueType bytes.
///
/// Tests derive expected metrics from the bundled font files with this reader
/// rather than from another `TextPainter`, so a paragraph that silently falls
/// back to a different font cannot agree with itself. It understands the
/// `head`, `hhea` and `hmtx` tables and format 4 (Basic Multilingual Plane)
/// `cmap` subtables, which covers every code point the tests sample.
class TrueTypeMetrics {
  /// Wraps the bytes of a TrueType font file.
  TrueTypeMetrics(this._font);

  final ByteData _font;

  /// The glyph index for [codePoint], or null when the font has no glyph.
  int? glyphFor(int codePoint) {
    final int cmap = _table('cmap');
    for (int record = 0; record < _font.getUint16(cmap + 2); record++) {
      final int subtable = cmap + _font.getUint32(cmap + 8 + record * 8);
      if (_font.getUint16(subtable) != 4) continue;
      final int glyph = _format4Glyph(subtable, codePoint);
      if (glyph != 0) return glyph;
    }
    return null;
  }

  /// The advance width of [codePoint] in ems.
  ///
  /// Throws a [StateError] when the font has no glyph for [codePoint].
  double advanceOf(int codePoint) {
    final int? glyph = glyphFor(codePoint);
    if (glyph == null) {
      throw StateError('No glyph for U+${codePoint.toRadixString(16)}');
    }
    final int longMetrics = _font.getUint16(_table('hhea') + 34);
    final int index = glyph < longMetrics ? glyph : longMetrics - 1;
    return _font.getUint16(_table('hmtx') + index * 4) /
        _font.getUint16(_table('head') + 18);
  }

  int _format4Glyph(int subtable, int codePoint) {
    final int segments = _font.getUint16(subtable + 6) ~/ 2;
    final int ends = subtable + 14;
    final int starts = ends + segments * 2 + 2;
    final int deltas = starts + segments * 2;
    final int rangeOffsets = deltas + segments * 2;
    for (int segment = 0; segment < segments; segment++) {
      final int start = _font.getUint16(starts + segment * 2);
      final int end = _font.getUint16(ends + segment * 2);
      if (codePoint < start || codePoint > end) continue;
      final int delta = _font.getInt16(deltas + segment * 2);
      final int rangeOffsetAt = rangeOffsets + segment * 2;
      final int rangeOffset = _font.getUint16(rangeOffsetAt);
      if (rangeOffset == 0) return (codePoint + delta) & 0xffff;
      final int glyph = _font.getUint16(
        rangeOffsetAt + rangeOffset + (codePoint - start) * 2,
      );
      return glyph == 0 ? 0 : (glyph + delta) & 0xffff;
    }
    return 0;
  }

  int _table(String tag) {
    for (int index = 0; index < _font.getUint16(4); index++) {
      final int entry = 12 + index * 16;
      final String name = String.fromCharCodes(
        Uint8List.sublistView(_font, entry, entry + 4),
      );
      if (name == tag) return _font.getUint32(entry + 8);
    }
    throw StateError('Missing TrueType $tag table');
  }
}
