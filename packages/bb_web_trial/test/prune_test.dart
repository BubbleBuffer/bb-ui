import 'dart:io';

import 'package:test/test.dart';

import '../tool/prune.dart';

/// What pruning leaves of `lib.dart`, for an app that imports it as [app] does;
/// with [more] files of the library, and of what it leaves of [left].
String pruned(
  String lib,
  String app, {
  String standIn = '',
  Map<String, String> more = const {},
  String left = 'lib/lib.dart',
}) {
  final dir = Directory.systemTemp.createTempSync('prune');
  addTearDown(() => dir.deleteSync(recursive: true));
  void write(String path, String source) => File('${dir.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(source);
  write('lib/lib.dart', lib);
  write('app/app.dart', "import 'package:lib/lib.dart';\n$app");
  write('standin/standin.dart', standIn);
  more.forEach((name, source) => write('lib/$name', source));
  prune(
    packages: {'lib': '${dir.path}/lib', 'app': '${dir.path}/app'},
    roots: {'package:app/app.dart'},
    out: '${dir.path}/out',
    standIn: '${dir.path}/standin',
  );
  return File('${dir.path}/out/$left').readAsStringSync();
}

void main() {
  test('a kept enum keeps all its constants, in order', () {
    final out = pruned(
      "enum Ico { first('a'), second('b'), third('c'); const Ico(this.path); final String path; }",
      'final x = Ico.second.index;',
    );
    expect(out, contains("first('a'), second('b'), third('c');"));
  });

  test('a kept class keeps what its supertypes ask of it', () {
    final out = pruned(
      '''
class Theme extends Extension<Theme> {
  const Theme();
  Theme copyWith() => this;
  Theme lerp(Theme other) => other;
  void unused() {}
}
''',
      'const theme = Theme();',
      standIn: 'abstract class Extension<T> { const Extension(); Extension<T> copyWith(); Extension<T> lerp(covariant T other); }',
    );
    expect(out, contains('copyWith'));
    expect(out, contains('lerp'));
    expect(out, isNot(contains('unused')));
  });

  test('a kept class keeps its overrides of what the stand-in declares, which it may call unnamed', () {
    final out = pruned(
      '''
class Cat with Observer {
  @override
  void resumed() {}
  @override
  void createRenderObject() {}
  void unused() {}
}
''',
      'final cat = Cat();',
      standIn: 'mixin class Observer { void resumed() {} }',
    );
    expect(out, contains('resumed'));
    // Only Flutter has it, and what it names.
    expect(out, isNot(contains('createRenderObject')));
    expect(out, isNot(contains('unused')));
  });

  test('a web part takes the place only of the type it imports', () {
    final files = {
      'all.dart': "export 'menu.dart' show Menu;",
      'menu.dart':
          'class Menu { Widget build(BuildContext context) => Text(1); }',
      'menu.web.dart': "import 'all.dart';\nWidget webMenu(BuildContext context, Menu menu) => Text('');",
    };
    const own = 'class Menu { Widget build(BuildContext context) => Text(2); }';
    const uses =
        "import 'package:lib/menu.dart' as kit; final a = Menu(), b = kit.Menu();";
    expect(pruned(own, uses, more: files), contains('Text(2)'));
    expect(
      pruned(own, uses, more: files, left: 'lib/menu.dart'),
      contains('has a web part'),
    );
  });

  test('a name of a class is not taken for the one outside it', () {
    final out = pruned(
      'int partAt() => 0; int other() => 1;',
      'class Head { int partAt(int x) => x; int f() => partAt(1) + other(); } final x = Head().f();',
    );
    expect(out, contains('other'));
    expect(out, isNot(contains('partAt')));
  });
}
