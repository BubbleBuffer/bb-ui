import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/code.dart';
import 'package:bb_ui/code_languages.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Counts the lines it is asked to colour.
class Counting extends CodeLanguage {
  Counting() : super('Counting', aliases: const ['count']);
  final asked = <int>{};

  @override
  CodeColoring color() => _CountingColoring(asked);
}

class _CountingColoring implements CodeColoring {
  _CountingColoring(this.asked);
  final Set<int> asked;
  List<String> lines = const [];

  @override
  void setLines(List<String> lines) => this.lines = lines;
  @override
  void replaceLines(int start, int end, List<String> lines) {}
  @override
  bool readTo(int line, Duration budget) => true;
  @override
  List<CodeRun> guess(int line) => runs(line);
  @override
  List<CodeRun> runs(int line) {
    asked.add(line);
    return [(start: 0, end: lines[line].length, token: CodeToken.keyword)];
  }
}

void main() {
  late List<String> copied;

  setUp(() {
    copied = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
  });

  Future<void> pump(
    WidgetTester tester,
    Widget view, {
    List<CodeLanguage> languages = const [],
    Density density = Density.pointer,
  }) => tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      builder: (context, child) =>
          AppTheme(colors: AppColors.light, density: density, child: child!),
      home: CodeLanguages(languages: languages, child: view),
    ),
  );

  Finder row(String text) =>
      find.textContaining(text, findRichText: true).hitTestable();

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool control = false,
    bool shift = false,
  }) async {
    if (control) await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyEvent(key);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    if (control) await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pumpAndSettle();
  }

  testWidgets('only the lines on screen are drawn and coloured', (
    tester,
  ) async {
    final language = Counting();
    final controller = CodeViewController();
    await pump(
      tester,
      CodeView(
        [for (var i = 1; i <= 20000; i++) 'line $i'].join('\n'),
        language: 'count',
        controller: controller,
      ),
      languages: [language],
    );
    expect(language.asked.length, lessThan(80));
    language.asked.clear();
    controller.goToLine(15000);
    await tester.pumpAndSettle();
    expect(row('line 15000'), findsOneWidget);
    expect(language.asked.length, lessThan(80));
  });

  testWidgets('dragging selects, and the copy has no line numbers', (
    tester,
  ) async {
    await pump(tester, const CodeView('one two\n\tthree\r\nfour five'));
    final from = tester.getTopLeft(row('one two')) + const Offset(1, 8);
    final to = tester.getTopRight(row('four five')) + const Offset(4, 8);
    final mouse = await tester.startGesture(
      from,
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveTo(to);
    await mouse.up();
    await press(tester, LogicalKeyboardKey.keyC, control: true);
    expect(copied, ['one two\n\tthree\nfour five']);
  });

  testWidgets('a long press selects words, and the bar copies them', (
    tester,
  ) async {
    await pump(
      tester,
      CodeView([for (var i = 0; i < 9; i++) 'alpha beta'].join('\n')),
      density: Density.touch,
    );
    final rows = row('alpha beta');
    final to = tester.getTopLeft(rows.at(6)) + const Offset(9, 9);
    final finger = await tester.startGesture(
      tester.getTopRight(rows.at(5)) + const Offset(-9, 9),
    );
    await tester.pump(const Duration(seconds: 1));
    await finger.moveTo(to);
    await tester.pump();
    expect(find.text('Copy'), findsNothing);
    await finger.up();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(copied, ['beta\nalpha']);
  });

  testWidgets('the search goes from place to place and closes on Esc', (
    tester,
  ) async {
    final controller = CodeViewController();
    await pump(
      tester,
      CodeView(
        [for (var i = 1; i <= 300; i++) i % 100 == 0 ? 'Hit $i' : 'x']
            .join('\n'),
        controller: controller,
      ),
    );
    await press(tester, LogicalKeyboardKey.tab);
    controller.openFind();
    await tester.pumpAndSettle();
    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(field.focusNode.hasFocus, isTrue);
    await tester.enterText(find.byType(EditableText), 'hit');
    await tester.pumpAndSettle();
    expect(find.text('1/3'), findsOneWidget);
    expect(row('Hit 100'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.f3);
    expect(row('Hit 200'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.f3, shift: true);
    await press(tester, LogicalKeyboardKey.f3, shift: true);
    expect(find.text('3/3'), findsOneWidget);
    expect(row('Hit 300'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.byType(EditableText), findsNothing);
    expect(controller.selectedText, 'Hit');
  });

  testWidgets('a mark shows and says its message, and F8 goes to it', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(
      tester,
      CodeView(
        'x\n' * 200,
        marks: const [CodeMark.changed(2), CodeMark.error(150, 'Not closed.')],
      ),
    );
    await press(tester, LogicalKeyboardKey.tab);
    await tester.tapAt(
      tester.getCenter(row('x').first),
      kind: PointerDeviceKind.mouse,
    );
    await press(tester, LogicalKeyboardKey.f8);
    await press(tester, LogicalKeyboardKey.f8);
    expect(row('Not closed.'), findsOneWidget);
    expect(find.bySemanticsLabel('Error in line 150'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Tab goes into the code and out again', (tester) async {
    final before = FocusNode(), code = FocusNode(), after = FocusNode();
    await pump(
      tester,
      Column(
        children: [
          Focus(focusNode: before, child: const SizedBox(height: 9)),
          Expanded(child: CodeView('x', toolbar: false, focusNode: code)),
          Focus(focusNode: after, child: const SizedBox(height: 9)),
        ],
      ),
    );
    before.requestFocus();
    await press(tester, LogicalKeyboardKey.tab);
    expect(code.hasPrimaryFocus, isTrue);
    await press(tester, LogicalKeyboardKey.tab);
    expect(after.hasPrimaryFocus, isTrue);
    await press(tester, LogicalKeyboardKey.tab, shift: true);
    expect(code.hasPrimaryFocus, isTrue);
  });

  testWidgets('wrapping shows all of a long line and keeps its number once', (
    tester,
  ) async {
    final code = '${'word ' * 60}end\nnext';
    await pump(tester, CodeView(code));
    expect(row('end'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Wrap lines'));
    await tester.pumpAndSettle();
    expect(row('end'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('a line of a million characters is cut into short rows', (
    tester,
  ) async {
    await pump(
      tester,
      CodeView('["${'a' * 1000000}"]', language: 'json'),
      languages: [Languages.json],
    );
    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      expect(text.text.toPlainText().length, lessThanOrEqualTo(2000));
    }
    expect(tester.takeException(), isNull);
  });
}
