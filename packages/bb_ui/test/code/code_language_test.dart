import 'dart:math';

import 'package:bb_ui/code.dart';
import 'package:bb_ui/code_languages.dart';
import 'package:bb_ui/tokens.dart';
import 'package:flutter_test/flutter_test.dart';

import 'samples.dart';

CodeLanguage named(String name) =>
    Languages.all.firstWhere((language) => language.name == name);

/// The runs of every line, checked to hold each character once.
List<List<CodeRun>> read(CodeLanguage language, String code) {
  final lines = code.split('\n');
  final coloring = language.color()..setLines(lines);
  final all = [for (var i = 0; i < lines.length; i++) coloring.runs(i)];
  for (var i = 0; i < lines.length; i++) {
    var at = 0;
    for (final run in all[i]) {
      if (run.start != at || run.end <= at) fail('gap in "${lines[i]}"');
      at = run.end;
    }
    if (at != lines[i].length) fail('lost the end of "${lines[i]}"');
  }
  return all;
}

void main() {
  test('every language has a sample and its aliases are its own', () {
    expect(
      {for (final (name, _, _) in samples) name},
      {for (final language in Languages.all) language.name},
    );
    final aliases = [for (final l in Languages.all) ...l.aliases];
    expect(aliases.toSet().length, aliases.length);
    expect(CodeLanguage.find(Languages.all, r'C:\a\Main.KT')!.name, 'Kotlin');
    expect(CodeLanguage.find(Languages.all, 'c++')!.name, 'C++');
    expect(CodeLanguage.find(Languages.all, 'cobol'), isNull);
  });

  for (final (name, code, tokens) in samples) {
    test('$name is read right', () {
      final lines = code.split('\n');
      final runs = read(named(name), code);
      final wrong = <String>[];
      tokens.forEach((piece, token) {
        final line = lines.indexWhere((line) => line.contains(piece));
        final start = lines[line].indexOf(piece);
        final found = {
          for (final run in runs[line])
            if (run.start < start + piece.length && run.end > start)
              run.token.name,
        };
        if (found.length != 1 || found.single != token) {
          wrong.add('$piece: $found, not $token');
        }
      });
      expect(wrong, isEmpty);
    });
  }

  test('broken code loses no character in any language', () {
    final random = Random(7);
    const pieces = [
      '"', "'", '`', '/*', '*/', '"""', "'''", r'${', '}', '{', '(', ')', //
      '<', '>', '</script>', '<script>', '<style>', '```', '[[', ']]', '\\', //
      '#', '\n', '\t', '😀', 'é', 'שלום', '\u0000', '<<EOF', '|', '--[==[', //
    ];
    for (final language in Languages.all) {
      for (final (_, code, _) in samples) {
        for (var round = 0; round < 6; round++) {
          var text = code;
          for (var i = 0; i < 6; i++) {
            final at = random.nextInt(text.length + 1);
            final to = min(text.length, at + random.nextInt(9));
            text = text.replaceRange(
              at,
              to,
              pieces[random.nextInt(pieces.length)],
            );
          }
          read(language, text);
        }
      }
      read(language, '(' * 300 + '{' * 300);
      read(language, 'x = "${'a' * 50000}');
    }
  });

  test('after edits the colours are those of the new text', () {
    final random = Random(3);
    for (final (name, code, _) in samples) {
      final language = named(name);
      final lines = [...code.split('\n'), ...code.split('\n')];
      final coloring = language.color()..setLines([...lines]);
      for (var round = 0; round < 40; round++) {
        final start = random.nextInt(lines.length);
        final end = min(lines.length, start + random.nextInt(3));
        final added = [
          for (var i = random.nextInt(3); i >= 0; i--)
            const ['', '/*', '*/', '"""', 'x = 1', '```', '  a: |', '`'][random
                .nextInt(8)],
        ];
        lines.replaceRange(start, end, added);
        coloring.replaceLines(start, end, added);
        // Read a part only, so that edits meet every state of the reading.
        coloring.runs(random.nextInt(lines.length));
        if (round.isOdd) continue;
        final fresh = language.color()..setLines([...lines]);
        for (var i = 0; i < lines.length; i++) {
          expect(coloring.runs(i), fresh.runs(i), reason: '$name line $i');
        }
      }
    }
  });

  test('every colour reads on everything code stands on', () {
    for (final colors in [AppColors.light, AppColors.darkTheme]) {
      for (final behind in [
        null,
        colors.okBg,
        colors.dangerBg,
        colors.attnBg,
        colors.textSelection,
        // A theme may have tints as light as this in the dark.
        AppColors.light.okBg,
      ]) {
        final code = CodeColors.of(colors, background: behind);
        for (final token in CodeToken.values) {
          expect(
            CodeColors.ratio(code[token], code.background),
            greaterThanOrEqualTo(4.5),
            reason: '$token on $behind, dark: ${colors.dark}',
          );
        }
      }
      // The place a search stands at is a block in this ink.
      expect(
        CodeColors.ratio(KitInks.of(colors).attention, colors.bgSecondary),
        greaterThanOrEqualTo(4.5),
      );
    }
  });
}
