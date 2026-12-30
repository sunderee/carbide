// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'dart:typed_data';

/// Reads glyph coverage, horizontal advances and ink extents straight from
/// TrueType bytes.
///
/// Tests derive expected metrics from the bundled font files with this reader
/// rather than from another `TextPainter`, so a paragraph that silently falls
/// back to a different font cannot agree with itself. It understands the
/// `head`, `hhea`, `hmtx`, `loca` and `glyf` tables and format 4 (Basic
/// Multilingual Plane) `cmap` subtables, which covers every code point the
/// tests sample.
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

  /// The horizontal ink extent of [codePoint]'s outline in ems, measured from
  /// the glyph origin, or null when the glyph draws nothing.
  ///
  /// Reads the outline bounding box from the `glyf` table, so a box laid out
  /// from advances can be narrowed to the pixels a glyph actually paints.
  /// Throws a [StateError] when the font has no glyph for [codePoint].
  ({double start, double end})? inkExtentOf(int codePoint) {
    final int? glyph = glyphFor(codePoint);
    if (glyph == null) {
      throw StateError('No glyph for U+${codePoint.toRadixString(16)}');
    }
    final int head = _table('head');
    final bool longOffsets = _font.getInt16(head + 50) == 1;
    final int loca = _table('loca');
    int offset(int index) => longOffsets
        ? _font.getUint32(loca + index * 4)
        : _font.getUint16(loca + index * 2) * 2;
    if (offset(glyph) == offset(glyph + 1)) return null;
    final int outline = _table('glyf') + offset(glyph);
    final int unitsPerEm = _font.getUint16(head + 18);
    return (
      start: _font.getInt16(outline + 2) / unitsPerEm,
      end: _font.getInt16(outline + 6) / unitsPerEm,
    );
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
