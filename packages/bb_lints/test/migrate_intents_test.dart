import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:bb_lints/migrate.dart';
import 'package:test/test.dart';

/// Runs the step on statements; a full file passes through unwrapped.
String run(String body) {
  final whole = body.startsWith('void ');
  final source = whole ? body : 'void f() {\n$body}\n';
  final unit = parseString(content: source).unit;
  final out = applyEdits(source, collectIntentEdits(unit, source));
  return whole ? out : out.substring(11, out.length - 2);
}

const todo = '// TODO(bb_ui 0.12):';

void main() {
  // Each case: the call before, and what the step leaves above it.
  final cases = <String, (String, String)>{
    'command control': (
      "  PrimaryButton(label: 'Save', onTap: save);\n",
      '$todo replace `onTap` with `intent:`',
    ),
    'value control': (
      '  Toggle(value: on, onChanged: setOn);\n',
      '$todo replace `onChanged` with `intent: (value) => Intent`',
    ),
    'const call': (
      '  const MenuItem(label: "x", onTap: f);\n',
      '$todo replace `onTap` with `intent:`',
    ),
    'zoom control': (
      '  ZoomControl(zoom: z, onZoomIn: a, onZoomOut: b);\n',
      '$todo replace `onZoomIn` with `zoomIn:` (an Intent); '
          'replace `onZoomOut` with `zoomOut:` (an Intent)',
    ),
    'palette command without intent': (
      "  PaletteCommand(id: 'a', title: 'A');\n",
      '$todo PaletteCommand needs a required `intent:`',
    ),
  };

  cases.forEach((name, c) {
    test('$name gets one TODO above its line, and a second run adds none', () {
      final (source, expected) = c;
      final once = run(source);
      expect(once, startsWith('  $expected'));
      expect(once, endsWith(source));
      expect(once, contains('docs/migration-0.12.md'));
      expect(run(once), once);
    });
  });

  test('calls that are already migrated or not bb_ui are left alone', () {
    const source = '''
void f() {
  PrimaryButton(label: 'Save', intent: save);
  Toggle(value: on, intent: (v) => SetIntent(v));
  PaletteCommand(id: 'a', title: 'A', intent: save);
  TextField(onChanged: g);
  Other(onTap: g);
}
''';
    expect(run(source), source);
  });

  test('a TODO is added per line, indented like the call', () {
    const source = '''
void f() {
  Column(children: [
    PrimaryButton(
      label: 'Save',
      onTap: save,
    ),
  ]);
}
''';
    expect(run(source), contains('      $todo replace `onTap` with `intent:`'));
    expect(
      run(source).indexOf(todo),
      lessThan(run(source).indexOf('      onTap: save')),
    );
  });
}
