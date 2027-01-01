// What a painter draws into the written page, and at what size.
@TestOn('vm')
library;

import 'dart:io';

import 'package:bb_web_core/core.dart';
import 'package:bb_web_core/server.dart';
import 'package:test/test.dart';

class Fill extends CustomPainter {
  const Fill();
  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Offset.zero & size,
    Paint()..color = const Color(0xFF102030),
  );
  @override
  bool shouldRepaint(Fill old) => false;
}

class Marks extends CustomPainter {
  const Marks();
  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2, 0)
      ..drawLine(Offset.zero, Offset(0, size.height), Paint()..strokeWidth = 2)
      ..restore()
      ..drawCircle(
        Offset.zero,
        4,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFF000000), Color(0xFFFFFFFF)],
          ).createShader(const Rect.fromLTWH(0, 0, 8, 8)),
      );
    final words = TextPainter(
      text: const TextSpan(text: 'on <the> page'),
      textDirection: TextDirection.ltr,
    )..layout();
    words.paint(canvas, Offset.zero);
  }

  @override
  bool shouldRepaint(Marks old) => false;
}

class Dots extends CustomPainter {
  const Dots();
  @override
  void paint(Canvas canvas, Size size) {
    final dots = Path();
    for (var x = 2.0; x < size.width; x += 8) {
      for (var y = 2.0; y < size.height; y += 8) {
        dots.addOval(Rect.fromCircle(center: Offset(x, y), radius: 1.5));
      }
    }
    canvas.drawPath(dots, Paint()..color = const Color(0xFF102030));
  }

  @override
  bool shouldRepaint(Dots old) => false;
}

String page(Widget child) {
  final file = File(
    '${Directory.systemTemp.createTempSync('bb').path}/index.html',
  );
  writePage(file.path, () => child, title: 't');
  return file.readAsStringSync();
}

String written(Widget child) {
  final html = page(child);
  return html.substring(html.indexOf('<body'));
}

void main() {
  test('a painter is SVG of the size the box above holds it to', () {
    final html = written(
      const SizedBox(
        width: 80,
        height: 40,
        child: CustomPaint(painter: Marks()),
      ),
    );
    expect(
      html,
      contains('viewBox="0 0 80 40" preserveAspectRatio="xMinYMin meet"'),
    );
    expect(html, contains('<g clip-path="url(#'));
    // A move is said by what is drawn, not by a group around it.
    expect(
      html,
      matches(
        RegExp(
          r'<path d="M0 0l0 40" style="fill:none;stroke:[^"]*" transform="translate\(40 0\)"/>',
        ),
      ),
    );
    expect(html, contains('/></g><path'));
    expect(html, contains('<linearGradient'));
    // Words are written by their guessed middle, which the browser keeps.
    expect(
      html,
      matches(
        RegExp(
          r'<text x="[\d.]+" y="[\d.]+" text-anchor="middle" style="font:400 14[\d.]*px sans-serif;fill:#000000">on &lt;the> page</text>',
        ),
      ),
    );
    expect(html, isNot(contains('\u0001')));
  });

  test(
    'a drawing the page holds twice is written once, apart from the page',
    () {
      const one = SizedBox(
        width: 80,
        height: 80,
        child: CustomPaint(painter: Dots()),
      );
      final html = written(const Column(children: [one, one]));
      expect('<use href="#bbs0"/>'.allMatches(html), hasLength(2));
      expect('<g id="bbs0">'.allMatches(html), hasLength(1));
      expect(html, isNot(contains('data-flex')));
    },
  );

  test('only a font that words are written in first is fetched at once', () {
    final html = page(
      const Text(
        'a',
        style: TextStyle(
          fontFamily: 'Bricolage Grotesque',
          fontFamilyFallback: ['Fragment Mono'],
        ),
      ),
    );
    expect(html, contains('href="../fonts/bricolage.woff2" as="font"'));
    expect(html, isNot(contains('fragment-mono.woff2" as="font"')));
    // The names a build declares local stand-ins under, right behind the family.
    expect(
      html,
      contains(
        '"Bricolage Grotesque","Bricolage Grotesque stand-in","Bricolage Grotesque stand-in 2","Fragment Mono"',
      ),
    );
  });

  test('a painter that fills its box with one colour is that background', () {
    final html = written(
      const SizedBox(width: 8, height: 8, child: CustomPaint(painter: Fill())),
    );
    expect(html, isNot(contains('<svg')));
    expect(html, contains('class='));
  });
}
