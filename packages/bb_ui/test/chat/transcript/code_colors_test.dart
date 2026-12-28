import 'package:bb_ui/chat.dart';
import 'package:bb_ui/code.dart';
import 'package:bb_ui/code_languages.dart';
import 'package:bb_ui/tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

/// The token of each piece of [text] that is drawn in a colour of its own.
Map<String, Color?> drawn(WidgetTester tester, Finder text) {
  final colors = <String, Color?>{};
  tester.widget<Text>(text).textSpan!.visitChildren((span) {
    if (span is TextSpan && span.text != null) {
      colors[span.text!] = span.style?.color;
    }
    return true;
  });
  return colors;
}

void main() {
  final code = CodeColors.of(AppColors.light);

  testWidgets('a block that streams colours only the lines that changed', (
    tester,
  ) async {
    Future<List<InlineSpan>> show(String markdown) async {
      await pumpTranscript(
        tester,
        CodeLanguages(
          languages: [Languages.dart],
          child: AssistantProse(AssistantMessage(id: 'm', markdown: markdown)),
        ),
      );
      final text = tester.widget<Text>(
        find.descendant(
          of: find.byType(CodeBlock),
          matching: find.byType(Text),
        ),
      );
      return (text.textSpan! as TextSpan).children!;
    }

    final before = await show('```dart\n/* a\nb */ final x = 1;\nretu');
    final after = await show('```dart\n/* a\nb */ final x = 1;\nreturn x;\n}');
    expect(after[0], same(before[0]));
    expect(after[1], same(before[1]));
    expect(after.map((line) => line.toPlainText()), [
      '/* a\n',
      'b */ final x = 1;\n',
      'return x;\n',
      '}',
    ]);
    final colors = drawn(
      tester,
      find.descendant(of: find.byType(CodeBlock), matching: find.byType(Text)),
    );
    expect(colors['b */'], code[CodeToken.comment]);
    expect(colors['return'], code[CodeToken.keyword]);
  });

  testWidgets('a diff reads the old and the new text apart', (tester) async {
    await pumpTranscript(
      tester,
      CodeLanguages(
        languages: [Languages.dart],
        child: DiffView(
          FileDiff(
            path: 'lib/a.dart',
            change: FileChange.modified,
            hunks: [
              DiffHunk(
                oldStart: 1,
                newStart: 1,
                lines: [
                  DiffLine(DiffOp.del, '/*'),
                  DiffLine(DiffOp.del, '\tfinal old = 1;'),
                  DiffLine(DiffOp.ctx, 'final kept = 1;'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    final removed = find.text('    final old = 1;');
    final gone = CodeColors.of(
      AppColors.light,
      background: AppColors.light.dangerBg,
    );
    expect(drawn(tester, removed), {
      '    ': null,
      'final old = 1;': gone[CodeToken.comment],
    });
    // The gap before it is not struck through.
    final gap = (tester.widget<Text>(removed).textSpan! as TextSpan).children!;
    expect(gap.first.style!.decoration, TextDecoration.none);
    expect(
      tester.widget<Text>(removed).style!.decoration,
      TextDecoration.lineThrough,
    );
    expect(
      drawn(tester, find.text('final kept = 1;'))['final'],
      code[CodeToken.keyword],
    );
  });

  testWidgets('tabs in a block end at their stops', (tester) async {
    for (final languages in [
      <CodeLanguage>[],
      [Languages.dart],
    ]) {
      await pumpTranscript(
        tester,
        CodeLanguages(
          languages: languages,
          child: const CodeBlock('a\tb;\n\tc', language: 'dart'),
        ),
      );
      expect(find.text('a   b;\n    c'), findsOneWidget);
    }
  });
}
