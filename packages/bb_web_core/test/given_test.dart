// What a node is given from outside holds in each of its looks.
@TestOn('vm')
library;

import 'dart:io';

import 'package:bb_web_core/core.dart';
import 'package:bb_web_core/server.dart';
import 'package:test/test.dart';

void main() {
  test('a width the parent gives holds in a state too', () {
    Widget control({bool hover = false}) =>
        Dom(tag: 'button', fill: true, css: {'color': hover ? 'red' : 'blue'});
    final folder = Directory.systemTemp.createTempSync('given');
    addTearDown(() => folder.deleteSync(recursive: true));
    writePage(
      '${folder.path}/page.html',
      () => Align(
        child: States(
          rest: control,
          states: {':hover': () => control(hover: true)},
        ),
      ),
      title: 'a',
    );
    final html = File('${folder.path}/page.html').readAsStringSync();
    expect(html, contains('width:100%'));
    expect(html, isNot(contains('width:unset')));
  });

  test('a tint is blended over a ground by its alpha once', () {
    const tint = Color.css(0x24de945f, 'var(--tint)');
    const ground = Color.css(0xff101010, 'var(--ground)');
    // CSS's color-mix weighs a colour by the alpha its name carries, too.
    expect(
      Color.alphaBlend(tint, ground).css,
      contains('rgb(from var(--tint) r g b / 1) 14.'),
    );
  });
}
