// The islands of a written page, through writePage as a build uses it.
@TestOn('vm')
library;

import 'dart:io';

import 'package:bb_web_core/core.dart';
import 'package:bb_web_core/server.dart';
import 'package:test/test.dart';

class Level extends InheritedWidget {
  const Level(this.level, {super.key, required super.child});
  final int level;
  @override
  bool updateShouldNotify(Level old) => old.level != level;
}

Widget reads(BuildContext context) =>
    Text('level ${context.dependOnInheritedWidgetOfExactType<Level>()?.level}');

Widget column(BuildContext context) => const Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [Text('a line')],
);

class Placed extends StatelessWidget {
  const Placed({super.key});
  @override
  Widget build(BuildContext context) => const Positioned.fill(child: Text('a'));
}

Widget looks(BuildContext context) =>
    Text('${context.findAncestorWidgetOfExactType<Level>()?.level}');

String write(Widget Function() page) {
  final folder = Directory.systemTemp.createTempSync('islands');
  addTearDown(() => folder.deleteSync(recursive: true));
  writePage('${folder.path}/page.html', page, title: 'a', script: 'main.js');
  return File('${folder.path}/page.html').readAsStringSync();
}

void main() {
  setUpAll(() {
    island('reads', reads);
    island('column', column);
    island('looks', looks);
  });

  test('a page marks its islands and loads the script', () {
    final html = write(
      () => const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Builder(builder: column),
          Builder(builder: column),
        ],
      ),
    );
    expect(
      html,
      contains(
        'data-island="column" data-island-at="0" data-island-css="width:100%"',
      ),
    );
    expect(html, contains('data-island-at="1"'));
    expect(html, contains('<link rel="preload" href="main.js" as="script"'));
  });

  test('a length that grows with the width is written as a part of it', () {
    // Within another box, which tries widths of its own.
    final html = write(
      () => LayoutBuilder(
        builder: (context, _) => LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: ((box.maxWidth - 192) / 8).floorToDouble(),
            children: const [Text('a'), Text('b')],
          ),
        ),
      ),
    );
    expect(html, contains('column-gap:calc(12.5cqw + -'));
    // The box is what the part is of, and the script still builds it for its width.
    expect(html, contains('container:'));
    expect(html, contains('data-widths=""'));
    expect(html, isNot(contains('@container')));
    expect(html, isNot(contains(RegExp(r'column-gap:-?\d'))));
  });

  test('a page without an island has no script', () {
    expect(write(() => const Text('words')), isNot(contains('<script')));
  });

  test('what an island reads from above it is written into its mark', () {
    expect(
      () => write(() => const Level(3, child: Builder(builder: reads))),
      _naming('webEncodeLevel'),
    );
    scope<Level>(
      'Level',
      (level) => '${level.level}',
      (words, child) => Level(int.parse(words), child: child),
    );
    expect(
      write(() => const Level(3, child: Builder(builder: reads))),
      contains('data-scope-level="3"'),
    );
    expect(
      () => write(() => const Level(3, child: Builder(builder: looks))),
      _naming('looks for Level'),
    );
  });

  test('a stack whose children are placed by their own widgets is tall', () {
    // In a column of two, where the box is not one that fills the window.
    final html = write(
      () => const Column(
        children: [
          Text('above'),
          SizedBox(
            height: 200,
            child: Padding(
              padding: EdgeInsets.all(1),
              child: Stack(children: [Placed()]),
            ),
          ),
        ],
      ),
    );
    final stack = RegExp('class="([^"]*)" data-stack').firstMatch(html)![1]!;
    expect(RegExp('\\.$stack\\{[^}]*flex-grow:1').hasMatch(html), isTrue);
  });

  test('a stretching column in a loose stack takes its width', () {
    final html = write(
      () => const Stack(
        children: [
          Visibility(
            visible: true,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [Text('a line')],
            ),
          ),
        ],
      ),
    );
    final classes = RegExp('<div id="app"><div [^>]*><div class="([^"]*)"')
        .firstMatch(html)![1]!;
    expect(RegExp('\\.$classes\\{[^}]*width:100%').hasMatch(html), isTrue);
  });
}

Matcher _naming(String words) => throwsA(
  isA<UnsupportedError>().having(
    (e) => '${e.message}',
    'message',
    contains(words),
  ),
);
