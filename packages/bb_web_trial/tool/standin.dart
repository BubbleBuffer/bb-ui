// Stand-ins for the web fonts: local fonts set to the size and the line box of
// the real one, so that no line moves when it arrives. Each @font-face of a
// page gets two more of its own, named as the font stacks of bb_web_core name
// them: "<family> stand-in" and "<family> stand-in 2".

import 'dart:typed_data';

import 'package:brotli/brotli.dart';

/// The text the widths are compared over.
const _text =
    'The notes live in one place, where you can find them again. A small tool keeps up with long '
    'conversations, and the desktop follows you to your phone. Press a button to see what happens; '
    'nothing here needs an account. I like to build things that are fast, plain and easy to read, '
    'and then I use them every day. Questions about the cats go to Bubbles, who is in charge of 2026.';

/// A local font by the names `local()` finds it under, and its mean advance per
/// em over [_text], measured from its file.
typedef _Local = ({
  List<String> regular,
  List<String> bold,
  double width,
  double boldWidth,
});

/// Fonts of one metric each, as few as a system lacks none of both.
const List<_Local> _sans = [
  (
    regular: ['Arial', 'Liberation Sans', 'Helvetica'],
    bold: ['Arial Bold', 'Liberation Sans Bold', 'Helvetica Bold'],
    width: .44161,
    boldWidth: .47475,
  ),
  (
    regular: ['Roboto', 'Roboto Regular'],
    bold: ['Roboto Bold'],
    width: .43872,
    boldWidth: .44567,
  ),
];
const List<_Local> _mono = [
  (
    regular: ['Consolas'],
    bold: ['Consolas Bold'],
    width: .5498,
    boldWidth: .5498,
  ),
  (
    regular: ['Menlo Regular', 'Roboto Mono', 'Liberation Mono'],
    bold: ['Menlo Bold', 'Roboto Mono Bold', 'Liberation Mono Bold'],
    width: .601,
    boldWidth: .601,
  ),
];

/// The weights one face stands in for, and the one its width is measured at.
const _weights = [
  (1, 300, 200),
  (301, 550, 400),
  (551, 750, 700),
  (751, 1000, 800),
];

final _faces = RegExp(
  r'(?:@font-face\{font-family:"[^"]+";src:url\([^)]+\);font-weight:[\d ]+\}\s*)+',
);
final _face = RegExp(
  r'@font-face\{font-family:"([^"]+)";src:url\(([^)]+)\);font-weight:([\d ]+)\}',
);

/// [html] with the stand-ins of its fonts behind their faces. [read] gives the
/// file a face names.
String withStandIns(
  String html,
  Uint8List Function(String address) read,
) => html.replaceFirstMapped(
  _faces,
  (all) =>
      '${all[0]!.trimRight()}\n${[for (final m in _face.allMatches(all[0]!)) standIns(m[1]!, m[3]!, FontMetrics(read(m[2]!)))].join('\n')}\n',
);

/// The stand-ins of the [family] in [font], whose face says [weights].
String standIns(String family, String weights, FontMetrics font) {
  final span = weights.trim().split(' ').map(int.parse).toList();
  final varies = span.first != span.last;
  final mono = font.fixedWidth;
  final range = font.unicodeRange;
  final out = <String>[];
  for (final (i, local) in (mono ? _mono : _sans).indexed) {
    // (from, to, bold, size) with neighbours of nearly one size made one.
    final faces = <(int, int, bool, double)>[];
    for (final (from, to, at) in varies ? _weights : [(1, 1000, span.first)]) {
      if (varies && (to < span.first || from > span.last)) continue;
      final bold = varies && at > 550;
      final size =
          font.meanAdvance(_text, at.clamp(span.first, span.last)) /
          (bold ? local.boldWidth : local.width);
      if (faces.lastOrNull case (final start, _, final was, final near)
          when was == bold && (near - size).abs() < .01) {
        faces.last = (start, to, bold, near);
      } else {
        faces.add((faces.isEmpty ? 1 : from, to, bold, size));
      }
    }
    if (faces.isEmpty) continue;
    faces.last = (faces.last.$1, 1000, faces.last.$3, faces.last.$4);
    for (final (from, to, bold, size) in faces) {
      String percent(double v) => '${(v * 100).toStringAsFixed(2)}%';
      out.add(
        '@font-face{font-family:"$family stand-in${i == 0 ? '' : ' ${i + 1}'}";'
        'src:${(bold ? local.bold : local.regular).map((n) => 'local("$n")').join(',')};'
        'font-weight:$from $to;size-adjust:${percent(size)};'
        // The overrides are scaled along by size-adjust.
        'ascent-override:${percent(font.ascent / size)};descent-override:${percent(font.descent / size)};'
        'line-gap-override:${percent(font.lineGap / size)};unicode-range:$range}',
      );
    }
  }
  return out.join('\n');
}

/// What a stand-in needs of a font file, a TTF or a WOFF2.
class FontMetrics {
  FontMetrics(Uint8List file) : _tables = _read(file) {
    final head = _table('head'), hhea = _table('hhea'), os2 = _tables['OS/2'];
    _em = head.getUint16(18);
    // As browsers do: the typographic box where the font asks for it.
    final typo = os2 != null && os2.getUint16(62) & 128 != 0;
    ascent = (typo ? os2.getInt16(68) : hhea.getInt16(4)) / _em;
    descent = (typo ? os2.getInt16(70) : hhea.getInt16(6)).abs() / _em;
    lineGap = (typo ? os2.getInt16(72) : hhea.getInt16(8)) / _em;
    _readCmap();
  }

  final Map<String, ByteData> _tables;
  late final int _em;
  late final double ascent, descent, lineGap;
  final _glyphs = <int, int>{};

  ByteData _table(String tag) =>
      _tables[tag] ?? (throw FormatException('a font without $tag'));

  bool get fixedWidth =>
      {for (final c in 'il.mWM0 '.runes) _advance(_glyphs[c] ?? 0)}.length == 1;

  /// The characters the font has, so that the stand-in takes no other from
  /// what comes after it in a stack.
  String get unicodeRange {
    final codes = _glyphs.keys.toList()..sort();
    final ranges = <String>[];
    String hex(int c) => c.toRadixString(16).toUpperCase();
    for (var i = 0; i < codes.length; i++) {
      final from = codes[i];
      while (i + 1 < codes.length && codes[i + 1] == codes[i] + 1) {
        i++;
      }
      ranges.add(
        codes[i] == from ? 'U+${hex(from)}' : 'U+${hex(from)}-${hex(codes[i])}',
      );
    }
    return ranges.join(',');
  }

  /// The mean advance per em of [text] at [weight].
  double meanAdvance(String text, int weight) {
    final delta = _deltas(weight);
    var sum = 0.0;
    for (final c in text.runes) {
      final glyph = _glyphs[c] ?? 0;
      sum += _advance(glyph) + delta(glyph);
    }
    return sum / text.runes.length / _em;
  }

  int _advance(int glyph) {
    final count = _table('hhea').getUint16(34);
    return _table('hmtx').getUint16(4 * (glyph < count ? glyph : count - 1));
  }

  void _readCmap() {
    final cmap = _table('cmap');
    int? best, format;
    for (var i = 0; i < cmap.getUint16(2); i++) {
      final platform = cmap.getUint16(4 + i * 8),
          at = cmap.getUint32(8 + i * 8);
      final kind = cmap.getUint16(at);
      // Unicode tables only; the one of all planes before that of the first.
      if ((platform == 0 || platform == 3) &&
          (kind == 12 || (kind == 4 && format != 12)))
        (best, format) = (at, kind);
    }
    if (best == null)
      throw const FormatException('a font without a Unicode cmap');
    if (format == 12) {
      for (var i = 0; i < cmap.getUint32(best + 12); i++) {
        final at = best + 16 + i * 12;
        final from = cmap.getUint32(at),
            to = cmap.getUint32(at + 4),
            glyph = cmap.getUint32(at + 8);
        for (var c = from; c <= to; c++) {
          _glyphs[c] = glyph + c - from;
        }
      }
      return;
    }
    final segments = cmap.getUint16(best + 6) ~/ 2;
    final ends = best + 14,
        starts = ends + segments * 2 + 2,
        deltas = starts + segments * 2,
        offsets = deltas + segments * 2;
    for (var s = 0; s < segments; s++) {
      final from = cmap.getUint16(starts + s * 2),
          to = cmap.getUint16(ends + s * 2);
      final delta = cmap.getUint16(deltas + s * 2),
          offset = cmap.getUint16(offsets + s * 2);
      for (var c = from; c <= to && c < 0xFFFF; c++) {
        var glyph = offset == 0
            ? c
            : cmap.getUint16(offsets + s * 2 + offset + (c - from) * 2);
        if (offset == 0 || glyph != 0) glyph = (glyph + delta) & 0xFFFF;
        if (glyph != 0) _glyphs[c] = glyph;
      }
    }
  }

  /// What [weight] adds to each glyph's advance, from the tables of a variable
  /// font: fvar and avar say where the weight lies, HVAR what that changes.
  double Function(int glyph) _deltas(int weight) {
    final fvar = _tables['fvar'], hvar = _tables['HVAR'];
    if (fvar == null || hvar == null) return (_) => 0;
    final axes = fvar.getUint16(8),
        first = fvar.getUint16(4),
        size = fvar.getUint16(10);
    final at = List<double>.filled(axes, 0);
    for (var a = 0; a < axes; a++) {
      final record = first + a * size;
      if (fvar.getUint32(record) != 0x77676874) continue; // wght
      final least = fvar.getInt32(record + 4) / 65536,
          usual = fvar.getInt32(record + 8) / 65536,
          most = fvar.getInt32(record + 12) / 65536;
      final v = weight.toDouble().clamp(least, most);
      at[a] = v == usual
          ? 0
          : (v < usual
                ? (v - usual) / (usual - least)
                : (v - usual) / (most - usual));
      at[a] = _bent(a, at[a]);
    }
    double fixed(int offset) => hvar.getInt16(offset) / 16384;
    final store = hvar.getUint32(4), map = hvar.getUint32(8);
    final regions = store + hvar.getUint32(store + 2);
    final scalars = [
      for (var r = 0; r < hvar.getUint16(regions + 2); r++)
        [
          for (var a = 0; a < axes; a++)
            () {
              final o = regions + 4 + (r * axes + a) * 6;
              final start = fixed(o),
                  peak = fixed(o + 2),
                  end = fixed(o + 4),
                  v = at[a];
              if (peak == 0 || v == peak) return 1.0;
              if (v <= start || v >= end) return 0.0;
              return v < peak
                  ? (v - start) / (peak - start)
                  : (end - v) / (end - peak);
            }(),
        ].fold(1.0, (a, b) => a * b),
    ];
    return (glyph) {
      var outer = 0, inner = glyph;
      if (map != 0) {
        final format = hvar.getUint8(map), entry = hvar.getUint8(map + 1);
        final count = format == 0
            ? hvar.getUint16(map + 2)
            : hvar.getUint32(map + 2);
        final wide = ((entry >> 4) & 3) + 1, low = (entry & 15) + 1;
        var o =
            map +
            (format == 0 ? 4 : 6) +
            (glyph < count ? glyph : count - 1) * wide;
        var value = 0;
        for (var i = 0; i < wide; i++) {
          value = value << 8 | hvar.getUint8(o++);
        }
        (outer, inner) = (value >> low, value & ((1 << low) - 1));
      }
      final data = store + hvar.getUint32(store + 8 + outer * 4);
      final words = hvar.getUint16(data + 2), count = hvar.getUint16(data + 4);
      final long = words & 0x8000 != 0, big = words & 0x7FFF;
      final (wideSize, narrowSize) = long ? (4, 2) : (2, 1);
      var o =
          data +
          6 +
          count * 2 +
          inner * (big * wideSize + (count - big) * narrowSize);
      var sum = 0.0;
      for (var i = 0; i < count; i++) {
        final bytes = i < big ? wideSize : narrowSize;
        final value = switch (bytes) {
          4 => hvar.getInt32(o),
          2 => hvar.getInt16(o),
          _ => hvar.getInt8(o),
        };
        o += bytes;
        sum += value * scalars[hvar.getUint16(data + 6 + i * 2)];
      }
      return sum;
    };
  }

  /// [value] on axis [axis] as avar maps it.
  double _bent(int axis, double value) {
    final avar = _tables['avar'];
    if (avar == null) return value;
    var o = 8;
    for (var a = 0; a < axis; a++) {
      o += 2 + avar.getUint16(o) * 4;
    }
    final count = avar.getUint16(o);
    double from(int i) => avar.getInt16(o + 2 + i * 4) / 16384;
    double to(int i) => avar.getInt16(o + 4 + i * 4) / 16384;
    for (var i = 1; i < count; i++) {
      if (value <= from(i))
        return to(i - 1) +
            (value - from(i - 1)) *
                (to(i) - to(i - 1)) /
                (from(i) - from(i - 1));
    }
    return value;
  }

  /// The tables of [file] by their tags.
  static Map<String, ByteData> _read(Uint8List file) {
    final data = ByteData.sublistView(file);
    String tag(int at) => String.fromCharCodes(file, at, at + 4);
    if (tag(0) != 'wOF2') {
      return {
        for (var i = 0; i < data.getUint16(4); i++)
          tag(12 + i * 16): ByteData.sublistView(
            file,
            data.getUint32(20 + i * 16),
            data.getUint32(20 + i * 16) + data.getUint32(24 + i * 16),
          ),
      };
    }
    const known = [
      'cmap',
      'head',
      'hhea',
      'hmtx',
      'maxp',
      'name',
      'OS/2',
      'post',
      'cvt ',
      'fpgm',
      'glyf',
      'loca',
      'prep',
      'CFF ',
      'VORG',
      'EBDT', //
      'EBLC',
      'gasp',
      'hdmx',
      'kern',
      'LTSH',
      'PCLT',
      'VDMX',
      'vhea',
      'vmtx',
      'BASE',
      'GDEF',
      'GPOS',
      'GSUB',
      'EBSC',
      'JSTF',
      'MATH',
      'CBDT',
      'CBLC',
      'COLR',
      'CPAL',
      'SVG ',
      'sbix',
      'acnt',
      'avar',
      'bdat',
      'bloc',
      'bsln',
      'cvar',
      'fdsc',
      'feat',
      'fmtx',
      'fvar',
      'gvar',
      'hsty',
      'just',
      'lcar',
      'mort',
      'morx',
      'opbd',
      'prop',
      'trak',
      'Zapf',
      'Silf',
      'Glat',
      'Gloc',
      'Feat',
      'Sill',
    ];
    var at = 48;
    int length() {
      var v = 0, byte = 0;
      do {
        byte = file[at++];
        v = v << 7 | byte & 127;
      } while (byte & 128 != 0);
      return v;
    }

    final entries = <(String, int)>[];
    for (var i = 0; i < data.getUint16(12); i++) {
      final flags = file[at++];
      var name = flags & 63;
      final String table;
      if (name == 63) {
        table = tag(at);
        at += 4;
      } else {
        table = known[name];
      }
      var size = length();
      // glyf and loca are stored in another form unless version 3; the others only if a version is named.
      final version = flags >> 6;
      if (table == 'glyf' || table == 'loca' ? version != 3 : version != 0)
        size = length();
      if (table == 'hmtx' && version != 0)
        throw const FormatException('a WOFF2 with a rewritten hmtx');
      entries.add((table, size));
    }
    final whole = Uint8List.fromList(
      brotli.decode(Uint8List.sublistView(file, at, at + data.getUint32(20))),
    );
    var from = 0;
    return {
      for (final (table, size) in entries)
        table: ByteData.sublistView(whole, from, from += size),
    };
  }
}
