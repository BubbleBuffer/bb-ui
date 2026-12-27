import 'dart:convert';
import 'dart:io';

import 'package:bb_lints/migrate.dart';
import 'package:test/test.dart';

/// The parts of bb_ui before 0.38 that the step looks at.
const _kit = '''
class Size { const Size(this.height); final double height; }
enum ControlSize { md(32), xl(44); const ControlSize(this.height); final double height; }
class Intent { const Intent(); }
class PrimaryButton { const PrimaryButton({Object? key, String? label, Intent? intent, ControlSize? size}); }
class SecondaryButton { const SecondaryButton({String? label, Intent? intent, bool danger = false}); final bool danger = false; }
class OutlineButton { const OutlineButton({String? label, Intent? intent, bool danger = false}); }
class DialogButton { const DialogButton({String? label, Intent? intent, int? color, bool filled = false, double? height}); }
class TextBtn { const TextBtn(String label, {Intent? intent, ControlSize? size}); }
class IconBtn { const IconBtn(int icon, {Intent? intent, ControlSize? size}); }
class SettingsField { const SettingsField({Object? controller, String? label}); }
class ObscuredField { const ObscuredField({Object? controller, String? placeholder}); }
class AppColors {
  const AppColors({this.accentText = 0, this.accentInk = 0, this.seam = 0, this.rail = 0});
  final int accentText, accentInk, seam, rail;
}
class BbTheme { final accentInk = 0, onAccent = 0, seam = 0, rail = 0; }
''';

/// A project with a file per entry of [files], on a stand-in bb_ui.
Future<(Map<String, String>, List<String>)> migrateFiles(
  Map<String, String> files, {
  AccentNames? accentInk,
}) async {
  final dir = Directory.systemTemp.createTempSync('bb_controls');
  addTearDown(() => dir.deleteSync(recursive: true));
  File write(String path, String text) => File('${dir.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);
  write('kit/lib/bb_ui.dart', _kit);
  write(
    'app/.dart_tool/package_config.json',
    jsonEncode({
      'configVersion': 2,
      'packages': [
        for (final (name, root) in [('app', '../'), ('bb_ui', '../../kit/')])
          {
            'name': name,
            'rootUri': root,
            'packageUri': 'lib/',
            'languageVersion': '3.10',
          },
      ],
    }),
  );
  files.forEach((name, text) => write('app/$name', text));
  final said = <String>[];
  await migrate(
    '${dir.path}/app',
    MigrateOptions(
      tokens: false,
      intents: false,
      imports: false,
      accentInk: accentInk,
      report: said.add,
    ),
  );
  return (
    {
      for (final name in files.keys)
        name: File('${dir.path}/app/$name').readAsStringSync(),
    },
    said,
  );
}

const _head = "import 'package:bb_ui/bb_ui.dart';\n";

/// Runs the step over [body], one line for each entry, and returns the lines.
Future<List<String>> run(List<String> body, {String head = ''}) async {
  final source = '$_head$head${body.join('\n')}\n';
  final (files, _) = await migrateFiles({'lib/a.dart': source});
  final text = files['lib/a.dart']!;
  // A second run changes nothing.
  final (again, _) = await migrateFiles({'lib/a.dart': text});
  expect(again['lib/a.dart'], text);
  return text.substring('$_head$head'.length).trimRight().split('\n');
}

const _todo = '// TODO(bb_ui 0.38): ';
const _see = '. See docs/migration-0.38.md in bb-ui.';

void main() {
  test('each deleted control becomes its replacement', () async {
    const cases = {
      "final a1 = PrimaryButton(label: 'x', intent: i, size: ControlSize.md);": "final a1 = Button.primary(label: 'x', intent: i, size: ControlSize.md);",
      "const a2 = SecondaryButton(label: 'x');":
          "const a2 = Button.secondary(label: 'x');",
      "final a3 = SecondaryButton(label: 'x', danger: true);":
          "final a3 = Button.danger(label: 'x');",
      "final a4 = OutlineButton(danger: false, label: 'x');":
          "final a4 = Button.secondary(label: 'x');",
      "final a5 = OutlineButton(label: 'x', danger: on);": "final a5 = Button(label: 'x', tone: on ? ButtonTone.danger : ButtonTone.neutral);",
      "final b1 = DialogButton(label: 'x', color: 1);":
          "final b1 = Button.secondary(label: 'x', expand: true);",
      "final b2 = DialogButton(label: 'x', filled: true, height: 40);": "final b2 = Button.primary(label: 'x', size: ControlSize.lg, expand: true);",
      "final b3 = DialogButton(label: 'x', filled: true, color: 1, height: ControlSize.xl.height);": "final b3 = Button.destructive(label: 'x', size: ControlSize.xl, expand: true);",
      "final b4 = DialogButton(label: 'x', filled: true, color: on ? 1 : null);": "final b4 = Button(label: 'x', tone: on ? ButtonTone.danger : ButtonTone.accent, fill: true, outline: false, expand: true);",
      "final b5 = DialogButton(label: 'x', filled: on);": "final b5 = Button(label: 'x', fill: on, outline: !on, tone: on ? ButtonTone.accent : ButtonTone.neutral, expand: true);",
      "final b6 = DialogButton(label: 'x', color: 1, filled: true);":
          "final b6 = Button.destructive(label: 'x', expand: true);",
      "final b7 = DialogButton(label: 'x', filled: true, height: on ? ControlSize.md.height : null);": "final b7 = Button.primary(label: 'x', size: on ? ControlSize.md : null, expand: true);",
      "final c1 = TextBtn('x', intent: i);":
          "final c1 = Button.quiet(label: 'x', intent: i);",
      'final c2 = IconBtn(1, intent: i);':
          'final c2 = Button.icon(1, intent: i);',
      "final d1 = SettingsField(label: 'x');": "final d1 = Field(label: 'x');",
      'final d2 = ObscuredField(controller: i);': "final d2 = Field(controller: i, obscured: true, placeholder: 'Passphrase');",
      'final e1 = <Type>[TextBtn, SettingsField];':
          'final e1 = <Type>[Button, Field];',
      // Nested calls are rewritten inside and out.
      "final f1 = SettingsField(controller: IconBtn(1, intent: i));":
          'final f1 = Field(controller: Button.icon(1, intent: i));',
    };
    const head = 'const i = Intent();\nbool on = true;\n';
    expect(await run([...cases.keys], head: head), [...cases.values]);
  });

  test('what the step cannot decide gets one TODO', () async {
    expect(
      await run([
        "final a = DialogButton(label: 'x', height: h);",
        "final b = PrimaryButton(label: 'x', onTap: h);",
        'final c = find.byType(IconBtn);',
        'final d = SecondaryButton().danger;',
      ], head: 'final h = 3.0;\n'),
      [
        '${_todo}give `size:` the ControlSize nearest to `h`$_see',
        "final a = Button.secondary(label: 'x', expand: true);",
        '$_todo`Button` has no `onTap` (was `PrimaryButton`)$_see',
        "final b = PrimaryButton(label: 'x', onTap: h);",
        '${_todo}this finds every `Button` now, not only a former `IconBtn`$_see',
        'final c = find.byType(Button);',
        '$_todo`Button` has no `danger`; compare its `tone`, `fill` or `size`$_see',
        'final d = Button.secondary().danger;',
      ],
    );
  });

  test('a class of the app is left alone, and so is a taken name', () async {
    const own = 'class IconBtn { IconBtn(int i); }\nfinal a = IconBtn(1);\n';
    final (files, _) = await migrateFiles({
      'lib/own.dart': own,
      'lib/field.dart': 'class Field {}\n',
      'lib/a.dart':
          "$_head import 'field.dart';\nfinal f = Field();\nfinal a = SettingsField();\n",
    });
    expect(files['lib/own.dart'], own);
    expect(files['lib/a.dart'], contains('final a = SettingsField();'));
    expect(files['lib/a.dart'], contains("bb_ui's `Field`"));
  });

  test('names shown are shown once and in order', () async {
    final (files, _) = await migrateFiles({
      'lib/a.dart':
          "import 'package:bb_ui/bb_ui.dart'\n"
          "    show ControlSize, Intent, PrimaryButton, TextBtn;\n",
    });
    expect(
      files['lib/a.dart'],
      "import 'package:bb_ui/bb_ui.dart'\n"
      "    show Button, ControlSize, Intent;\n",
    );
  });

  test('a test for a type is not repeated', () async {
    expect(
      await run([
        'bool a(w) => w is PrimaryButton || w is int || w is TextBtn;',
        'bool b(w) => w is! IconBtn && w is! TextBtn && w is! SettingsField;',
        'bool c(v, w) => v is IconBtn || w is IconBtn || w is! IconBtn;',
        'int d(w) => switch (w) { PrimaryButton() || TextBtn() => 1, _ => 0 };',
      ]),
      [
        'bool a(w) => w is Button || w is int;',
        'bool b(w) => w is! Button && w is! Field;',
        'bool c(v, w) => v is Button || w is Button || w is! Button;',
        'int d(w) => switch (w) { Button() => 1, _ => 0 };',
      ],
    );
  });

  group('the colours', () {
    const text = '${_head}int a(AppColors c) => c.accentText;\n';
    const fill =
        '${_head}int b(AppColors c) => c.accentInk + c.seam + c.rail;\n';
    const chat = '${_head}int c(BbTheme t) => t.accentInk + t.seam + t.rail;\n';

    test('are renamed on AppColors only, once for the whole project', () async {
      final (once, _) = await migrateFiles({
        'lib/a.dart': text,
        'lib/b.dart': fill,
        'test/c.dart': chat,
      });
      expect(once['lib/a.dart'], contains('c.accentInk;'));
      expect(
        once['lib/b.dart'],
        contains('c.onAccent + c.shadow + c.darkRail;'),
      );
      expect(once['test/c.dart'], chat);
      final (twice, said) = await migrateFiles(once);
      expect(twice, once);
      expect(said, isEmpty);
    });

    test('are not swapped when the names do not tell their age', () async {
      const only = '${_head}int b(AppColors c) => c.accentInk;\n';
      final (files, said) = await migrateFiles({'lib/b.dart': only});
      expect(files['lib/b.dart'], only);
      expect(said.single, contains('--accent-ink old'));
      final (told, _) = await migrateFiles({
        'lib/b.dart': only,
      }, accentInk: AccentNames.old);
      expect(told['lib/b.dart'], contains('c.onAccent;'));
    });
  });
}
