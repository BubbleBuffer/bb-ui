import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/code_editor.dart';
import 'package:bb_ui/code_languages.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CodeSelection at(int line, int column) =>
      CodeSelection.at(CodePosition(line, column));

  /// A text with `|` at the caret, or around the selection.
  CodeEditorController of(String marked, [CodeLanguage? language]) {
    final parts = marked.split('|');
    final code = CodeEditorController(text: parts.join());
    CodePosition end(String text) => CodePosition(
      '\n'.allMatches(text).length,
      text.length - text.lastIndexOf('\n') - 1,
    );
    final base = end(parts.first);
    code
      ..selection = CodeSelection(
        base,
        parts.length > 2 ? end(parts[0] + parts[1]) : base,
      )
      ..typing = language?.typing ?? const CodeTyping();
    if (language != null) {
      final coloring = language.color();
      code.runsOf = (line) => (coloring..setLines(code.lines)).runs(line);
    }
    return code;
  }

  String marked(CodeEditorController code) {
    final all = CodeSelection(const CodePosition(0, 0), code.selection.start);
    final before = code.textIn(all);
    final CodeSelection(:start, :end) = code.selection;
    final selected = code.textIn(CodeSelection(start, end));
    final behind = code.text.substring(before.length + selected.length);
    return selected.isEmpty ? '$before|$behind' : '$before|$selected|$behind';
  }

  group('typing', () {
    for (final (name, before, typed, after, language) in [
      ('pairs a bracket', 'f|', '(', 'f(|)', null),
      ('goes over the bracket that came by itself', 'f|', '()', 'f()|', null),
      ('goes over it after typing inside', '|', '(ab)', '(ab)|', null),
      ('does not pair before a word', '|ab', '(', '(|ab', null),
      ('keeps an apostrophe in a word', "don|", "'", "don'|", null),
      ('puts quotes around a selection', 'a |b| c', '"', 'a "|b|" c', null),
      (
        'does not pair quotes in a comment',
        '// a |',
        '"',
        '// a "|',
        Languages.dart,
      ),
      ('keeps the indent', '  a|', '\n', '  a\n  |', null),
      ('goes in after a bracket', 'f {|', '\n', 'f {\n  |', null),
      ('opens a pair up', '{|}', '\n', '{\n  |\n}', null),
      (
        'goes in after a colon in Python',
        'if a:|',
        '\n',
        'if a:\n  |',
        Languages.python,
      ),
      (
        'goes in after then in Lua',
        'if a then|',
        '\n',
        'if a then\n  |',
        Languages.lua,
      ),
      ('stays after an end in Lua', 'f(a)|', '\n', 'f(a)\n|', Languages.lua),
      (
        'sets a closing bracket back',
        'f {\n  a\n  |',
        '}',
        'f {\n  a\n}|',
        null,
      ),
      (
        'indents as the text does',
        '\ta\n\tb {|',
        '\n',
        '\ta\n\tb {\n\t\t|',
        null,
      ),
    ]) {
      test(name, () {
        final code = of(before, language);
        for (final sign in typed.characters) {
          code.type(sign);
        }
        expect(marked(code), after);
        while (code.canUndo) {
          code.undo();
        }
        expect(marked(code), before);
        while (code.canRedo) {
          code.redo();
        }
        expect(code.text, after.replaceAll('|', ''));
      });
    }
  });

  test('deletes pairs, indents and whole characters', () {
    final pair = of('a|')
      ..type('(')
      ..backspace();
    expect(marked(pair), 'a|');
    expect(marked(of('f\n    |a')..backspace()), 'f\n|a');
    expect(marked(of('👩‍👩‍👧|')..backspace()), '|');
    expect(marked(of('a\n|b')..backspace()), 'a|b');
  });

  test('undoes word by word, and a paste by itself', () {
    final code = of('|');
    void type(String text) => text.characters.forEach(code.type);
    type('one two');
    code
      ..edit(code.selection, ' 3\n4')
      ..backspace();
    expect(code.text, 'one two 3\n');
    final seen = <String>[];
    while (code.canUndo) {
      code.undo();
      seen.add(code.text);
    }
    expect(seen, ['one two 3\n4', 'one two', 'one ', '']);
    code.redo();
    type('x');
    expect(code.canRedo, isFalse);
    // A caret put elsewhere starts a new step.
    code
      ..selection = at(0, 0)
      ..type('y')
      ..undo();
    expect(code.text, 'one x');
  });

  test('comments lines out and in again', () {
    final code = of('  |a\n\n    b|\nc', Languages.dart)..toggleComment();
    expect(code.text, '  // a\n\n  //   b\nc');
    code.toggleComment();
    expect(marked(code), '  |a\n\n    b|\nc');
    expect((of('a|', Languages.css)..toggleComment()).text, '/* a */');
    expect((of('/* a */|', Languages.css)..toggleComment()).text, 'a');
    expect((of('1|', Languages.json)..toggleComment()).text, '1');
  });

  test('moves several lines in and out', () {
    final code = of('|a\n\n  b\n|c')..indent();
    expect(code.text, '  a\n\n    b\nc');
    code
      ..outdent()
      ..outdent();
    expect(code.text, 'a\n\nb\nc');
    code
      ..undo()
      ..undo()
      ..undo();
    expect(marked(code), '|a\n\n  b\n|c');
  });

  test('replaces one by one, or all in one step', () {
    final code = of('|a b A\nba')..find('a');
    code.replaceFound('aa');
    expect(marked(code), 'aa b |A|\nba');
    code.replaceAll('x');
    expect(code.text, 'xx b x\nbx');
    code.undo();
    expect(code.text, 'aa b A\nba');
  });

  test('knows which bracket belongs to which', () {
    (int, int)? other(String text) {
      final found = of(text, Languages.dart).brackets;
      return found == null ? null : (found.$2.line, found.$2.column);
    }

    expect(other('|f(a, [b])'), isNull);
    expect(other('f|(a, ")",\n[b])'), (1, 3));
    expect(other('f(a, /* ( */ [b])|'), (0, 1));
    expect(other('f(|'), isNull);
  });

  test('keeps the line ends of the text', () {
    expect((of('a|\r\nb')..type('\n')).text, 'a\r\n\r\nb');
  });

  // --- The widget.

  Future<void> pump(
    WidgetTester tester,
    CodeEditorController code, {
    List<CodeMark> marks = const [],
    CodeSuggest? suggest,
    Density density = Density.pointer,
    Widget? above,
  }) => tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      builder: (context, child) =>
          AppTheme(colors: AppColors.light, density: density, child: child!),
      home: CodeLanguages(
        languages: Languages.all,
        child: Column(
          children: [
            ?above,
            Expanded(
              child: CodeEditor(
                controller: code,
                title: 'a.dart',
                marks: marks,
                suggest: suggest,
              ),
            ),
            Button.quiet(label: 'Behind', intent: Run(() {})),
          ],
        ),
      ),
    ),
  );

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tapAt(
      tester.getCenter(find.textContaining(text, findRichText: true).first),
    );
    await tester.pump();
  }

  TextEditingValue shown(WidgetTester tester) => TextEditingValue.fromJSON(
    tester.testTextInput.editingState!.cast<String, dynamic>(),
  );

  testWidgets('an input method composes in peace, and in one step', (
    tester,
  ) async {
    final code = of('first\nab\nlast');
    await pump(tester, code);
    await tap(tester, 'ab');
    code.selection = at(1, 1);
    await tester.pump();
    expect(shown(tester).text, 'first\nab\nlast');
    expect(shown(tester).selection.extentOffset, 7);

    final sent = tester.testTextInput.log.length;
    for (final text in ['k', 'か', 'かn', 'かん', '漢']) {
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: 'first\na${text}b\nlast',
          selection: TextSelection.collapsed(offset: 7 + text.length),
          composing: TextRange(start: 7, end: 7 + text.length),
        ),
      );
      await tester.pump();
      // Enter and the arrows are the input method's.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      expect(code.lines[1], 'a${text}b');
    }
    expect(
      tester.testTextInput.log
          .skip(sent)
          .where((call) => call.method == 'TextInput.setEditingState'),
      isEmpty,
      reason: 'a new text would end the composing',
    );
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'first\na漢b\nlast',
        selection: TextSelection.collapsed(offset: 8),
      ),
    );
    expect(code.composing, isNull);
    code.undo();
    expect(code.text, 'first\nab\nlast');
  });

  testWidgets('the platform hears what typing really did', (tester) async {
    final code = of('');
    await pump(tester, code);
    await tester.tapAt(tester.getCenter(find.byType(CodeEditor)));
    await tester.pump();
    void platform(String text, int caret) =>
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: caret),
          ),
        );
    platform('{', 1);
    expect(shown(tester).text, '{}');
    platform('{\n}', 2);
    expect(code.text, '{\n  \n}');
    expect(shown(tester).selection.extentOffset, 4);
    platform('{\n \n}', 3);
    expect(code.text, '{\n\n}', reason: 'back to the step before');
  });

  testWidgets('Tab indents, and Escape gives it back its way out', (
    tester,
  ) async {
    final code = of('ab\n');
    await pump(tester, code);
    bool inside() {
      final focus = FocusManager.instance.primaryFocus!.context!;
      return focus.findAncestorWidgetOfExactType<CodeEditor>() != null &&
          focus.findAncestorWidgetOfExactType<Button>() == null;
    }

    await tap(tester, 'ab');
    code.selection = at(0, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    expect(code.text, '  ab\n');
    expect(inside(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(code.text, '  ab\n');
    expect(inside(), isFalse);
    // Someone passing through with Tab is not kept.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(inside(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(inside(), isFalse);
    expect(code.text, '  ab\n');
  });

  testWidgets('a press takes the focus from a field', (tester) async {
    await pump(tester, of('ab'), above: const Field(autofocus: true));
    await tester.pump();
    final code = find.textContaining('ab', findRichText: true).first;
    await tester.tapAt(tester.getCenter(code), kind: PointerDeviceKind.mouse);
    await tester.pump();
    final focus = FocusManager.instance.primaryFocus!.context!;
    expect(focus.findAncestorWidgetOfExactType<CodeEditor>(), isNotNull);
    expect(shown(tester).text, 'ab');
  });

  // A browser gives the focus to the node that says it has it. If that is not
  // the text field, typing goes nowhere.
  testWidgets('only the text field says it has the focus', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, of('ab'));
    await tap(tester, 'ab');
    final focused = find.semantics.byPredicate(
      (node) => node.flagsCollection.isFocused == Tristate.isTrue,
    );
    expect(focused, findsOne);
    expect(focused.evaluate().single.flagsCollection.isTextField, isTrue);
    semantics.dispose();
  });

  testWidgets('a mark stays with its line', (tester) async {
    final code = of('a|\nb\nc');
    await pump(
      tester,
      code,
      marks: const [CodeMark(3, CodeMarkKind.error, 'No c')],
    );
    code.type('\n');
    await tester.pump();
    final message = tester.getTopLeft(
      find.textContaining('No c', findRichText: true),
    );
    final line = tester.getTopLeft(find.text('4'));
    expect(message.dy, greaterThan(line.dy));
    expect(message.dy - line.dy, lessThan(30));
  });

  testWidgets('takes a suggestion with the keyboard', (tester) async {
    final code = of('  |');
    final asked = <String>[];
    await pump(
      tester,
      code,
      suggest: (query) {
        asked.add(query.word);
        return [
          for (final name in ['print', 'private'])
            if (name.startsWith(query.word))
              CodeSuggestion(
                name,
                insert: '$name()\n;',
                caret: name.length + 1,
              ),
        ];
      },
    );
    await tester.tapAt(tester.getCenter(find.byType(CodeEditor)));
    await tester.pump();
    code.selection = at(0, 2);
    'pr'.characters.forEach(code.type);
    await tester.pumpAndSettle();
    expect(asked.last, 'pr');
    expect(find.text('private'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(marked(code), '  private(|)\n  ;');
    expect(find.text('print'), findsNothing);
  });

  testWidgets('a phone gets a caret handle and a row of signs', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final code = of('ab');
    await pump(tester, code, density: Density.touch);
    await tap(tester, 'ab');
    await tester.pumpAndSettle();
    code.selection = at(0, 2);
    await tester.pump();
    await tester.tap(find.text('{'));
    await tester.pump();
    expect(marked(code), 'ab{|}');
    expect(tester.testTextInput.isVisible, isTrue);
    expect(tester.takeException(), isNull);
  });
}
