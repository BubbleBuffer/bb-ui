import 'dart:typed_data';

import 'package:test/test.dart';

import '../tool/standin.dart';

/// A TTF of two glyphs: every character 'a' to 'z' and the space, half an em wide.
Uint8List _font() {
  Uint8List table(int size, Map<int, int> words) {
    final data = ByteData(size);
    words.forEach((at, v) => data.setUint16(at, v & 0xFFFF));
    return data.buffer.asUint8List();
  }

  final tables = {
    'head': table(54, {18: 1000}),
    'hhea': table(36, {4: 900, 6: -300, 8: 0, 34: 1}),
    'hmtx': table(4, {0: 500}),
    // One segment of 'a'..'z', and the last one a format 4 table ends with.
    'cmap': table(44, {
      2: 1,
      4: 3,
      6: 1,
      10: 12,
      12: 4,
      18: 4,
      26: 0x7A,
      28: 0xFFFF,
      32: 0x61,
      34: 0xFFFF,
      36: -0x60,
      38: 1,
    }),
  };
  final file = BytesBuilder();
  final head = ByteData(12 + tables.length * 16)..setUint16(4, tables.length);
  var at = head.lengthInBytes;
  for (final (i, MapEntry(key: tag, value: data)) in tables.entries.indexed) {
    for (var c = 0; c < 4; c++) {
      head.setUint8(12 + i * 16 + c, tag.codeUnitAt(c));
    }
    head
      ..setUint32(20 + i * 16, at)
      ..setUint32(24 + i * 16, data.length);
    at += data.length;
  }
  file.add(head.buffer.asUint8List());
  tables.values.forEach(file.add);
  return file.takeBytes();
}

void main() {
  test('each face gets stand-ins of its width and line box, for its own characters', () {
    final html = withStandIns(
      '<style>\n@font-face{font-family:"One";src:url(fonts/one.ttf);font-weight:400}\n@layer r{}',
      (address) {
        expect(address, 'fonts/one.ttf');
        return _font();
      },
    );
    // Behind the real face, one per group of local fonts; a font of one width gets those of one width.
    expect(
      html,
      matches(
        RegExp(
          r'font-weight:400\}\n@font-face\{font-family:"One stand-in";src:local\("Consolas"\)',
        ),
      ),
    );
    expect(html, contains('"One stand-in 2";src:local("Menlo Regular")'));
    // .5 em against Consolas' .5498; the line box told before that scaling.
    expect(
      html,
      contains(
        'size-adjust:90.94%;ascent-override:98.96%;descent-override:32.99%;line-gap-override:0.00%',
      ),
    );
    expect(html, contains('unicode-range:U+61-7A}'));
    expect(html, endsWith('@layer r{}'));
  });
}
