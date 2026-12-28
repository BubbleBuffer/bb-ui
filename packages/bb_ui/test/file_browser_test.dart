// FileBrowser: filtering and Enter, folding crumbs, what a folder change
// resets, Backspace and Alt+Up, and a list of five thousand rows.

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/files.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required void Function(Ping ping) onPing,
}) async {
  tester.view.physicalSize = const Size(600, 400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: WidgetsApp(
        color: const Color(0xFFFFFFFF),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: Answer(onPing: onPing, child: child),
      ),
    ),
  );
}

Widget _browser({
  required List<Crumb> crumbs,
  required List<FileItem> items,
  required Intent Function(FileItem) open,
  Intent? up,
  String? selected,
  bool autofocus = false,
}) => Center(
  child: SizedBox(
    width: 340,
    height: 300,
    child: FileBrowser(
      crumbs: crumbs,
      items: items,
      open: open,
      up: up,
      selected: selected,
      autofocus: autofocus,
    ),
  ),
);

void main() {
  testWidgets('the selected row is the one mark until keys move, and typing '
      'filters while Enter opens', (tester) async {
    final handle = tester.ensureSemantics();
    final opened = <String>[];
    List<String> marked() => [
      for (final row in tester.widgetList<ListRow>(find.byType(ListRow)))
        if (row.selected) row.label,
    ];
    final items = const [
      FileItem(name: 'Docs', folder: true),
      FileItem(name: 'notes.log', folder: false, size: 1363148),
      FileItem(name: 'alpha.txt', folder: false, size: 812),
      FileItem(name: 'beta.txt', folder: false, size: 4301),
      FileItem(name: 'secret.txt', folder: false, size: 10, hidden: true),
    ];
    await _pump(
      tester,
      _browser(
        crumbs: const [Crumb(label: 'Home', intent: Ping('home'))],
        items: items,
        open: (item) => Ping(item.name),
        selected: 'alpha.txt',
        autofocus: true,
      ),
      onPing: (ping) => opened.add(ping.tag! as String),
    );
    await tester.pump();

    expect(find.text('812 B'), findsOneWidget);
    expect(find.text('4.2 KB'), findsOneWidget);
    expect(find.text('1.3 MB'), findsOneWidget);
    expect(find.bySemanticsLabel('Docs, folder'), findsOneWidget);
    expect(find.bySemanticsLabel('alpha.txt, 812 B'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('secret.txt')).style?.color,
      AppColors.light.textSecondary,
    );
    expect(marked(), ['alpha.txt']);

    await tester.tap(find.byType(EditableText));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(opened, ['alpha.txt']);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(marked(), ['beta.txt']);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(opened, ['alpha.txt', 'beta.txt']);
    opened.clear();

    await tester.enterText(find.byType(EditableText), 'TXT');
    await tester.pump();
    expect(find.text('Docs'), findsNothing);
    expect(find.text('notes.log'), findsNothing);
    expect(find.text('alpha.txt'), findsOneWidget);
    expect(find.text('beta.txt'), findsOneWidget);
    expect(marked(), ['alpha.txt']);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(opened, ['beta.txt']);
    handle.dispose();
  });

  testWidgets('crumbs fold into an ellipsis menu at 240 that reaches the '
      'hidden places and closes on a pick', (tester) async {
    final picked = <String>[];
    await _pump(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 240,
          child: CrumbBar(
            crumbs: [
              for (final label in const [
                'Users',
                'Anderson',
                'Documents',
                'Projects',
                'Final folder',
              ])
                Crumb(label: label, intent: Ping(label)),
            ],
          ),
        ),
      ),
      onPing: (ping) => picked.add(ping.tag! as String),
    );
    await tester.pump();

    expect(find.text('Final folder'), findsOneWidget);
    expect(find.text('Users'), findsNothing);
    expect(find.text('…'), findsOneWidget);

    await tester.tap(find.text('…'));
    await tester.pumpAndSettle();
    expect(find.byType(MenuList), findsOneWidget);
    expect(find.text('Users'), findsOneWidget);
    expect(find.text('Anderson'), findsOneWidget);

    await tester.tap(find.text('Users'));
    await tester.pumpAndSettle();
    expect(picked, ['Users']);
    expect(find.byType(MenuList), findsNothing);
  });

  testWidgets('a folder change clears the filter and scrolls to the top while '
      'refreshing only the items keeps both', (tester) async {
    final items = [
      for (var i = 0; i < 30; i++)
        FileItem(name: 'file-$i.txt', size: i, folder: false),
    ];
    late StateSetter rebuild;
    var current = 'One';
    var rows = items;
    await _pump(
      tester,
      Center(
        child: SizedBox(
          width: 340,
          height: 260,
          child: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return FileBrowser(
                crumbs: [
                  const Crumb(label: 'Root', intent: Ping('root')),
                  Crumb(label: current, intent: Ping(current)),
                ],
                items: rows,
                open: (item) => Ping(item.name),
                autofocus: true,
              );
            },
          ),
        ),
      ),
      onPing: (_) {},
    );
    await tester.pump();

    await tester.drag(find.byType(ListView), const Offset(0, -160));
    await tester.pumpAndSettle();
    final list = tester.widget<ListView>(find.byType(ListView));
    final before = list.controller!.offset;
    expect(before, greaterThan(0));

    await tester.enterText(find.byType(EditableText), 'file');
    await tester.pump();
    expect(list.controller!.offset, before);

    rows = [
      for (var i = 0; i < 30; i++)
        FileItem(name: 'file-$i.txt', size: i + 1, folder: false),
    ];
    rebuild(() {});
    await tester.pump();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      'file',
    );
    expect(list.controller!.offset, before);

    current = 'Two';
    rebuild(() {});
    await tester.pump();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );
    expect(list.controller!.offset, 0);
  });

  testWidgets('Backspace in an empty filter and Alt+Up run up, but Backspace '
      'in a filled one edits the text', (tester) async {
    final ups = <String>[];
    await _pump(
      tester,
      _browser(
        crumbs: const [Crumb(label: 'Home', intent: Ping('home'))],
        items: const [FileItem(name: 'a.txt', folder: false, size: 1)],
        open: (item) => Ping(item.name),
        up: const Ping('up'),
        autofocus: true,
      ),
      onPing: (ping) => ups.add(ping.tag! as String),
    );
    await tester.pump();

    await tester.enterText(find.byType(EditableText), 'a');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(ups, isEmpty);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(ups, ['up']);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    expect(ups, ['up', 'up']);
  });

  testWidgets('the Up button opens the parent and is disabled at the top', (
    tester,
  ) async {
    final ups = <String>[];
    Finder upButton() => find.byWidgetPredicate(
      (widget) => widget is Button && widget.semanticLabel == 'Up',
    );
    await _pump(
      tester,
      _browser(
        crumbs: const [
          Crumb(label: 'Home', intent: Ping('home')),
          Crumb(label: 'Projects', intent: Ping('projects')),
        ],
        items: const [FileItem(name: 'a.txt', folder: false, size: 1)],
        open: (item) => Ping(item.name),
        up: const Ping('up'),
      ),
      onPing: (ping) => ups.add(ping.tag! as String),
    );
    await tester.pump();

    expect(upButton(), findsOneWidget);
    expect(tester.widget<Button>(upButton()).tooltip, 'Up');
    await tester.tap(upButton());
    await tester.pump();
    expect(ups, ['up']);

    ups.clear();
    await _pump(
      tester,
      _browser(
        crumbs: const [Crumb(label: 'Home', intent: Ping('home'))],
        items: const [FileItem(name: 'a.txt', folder: false, size: 1)],
        open: (item) => Ping(item.name),
        up: const Ping('up'),
      ),
      onPing: (ping) => ups.add(ping.tag! as String),
    );
    await tester.pump();

    expect(upButton(), findsOneWidget);
    await tester.tap(upButton());
    await tester.pump();
    expect(ups, isEmpty);
  });

  testWidgets('five thousand rows build lazily and scroll to the last', (
    tester,
  ) async {
    final items = [
      for (var i = 0; i < 5000; i++)
        FileItem(name: 'file-$i', size: i, folder: false),
    ];
    await _pump(
      tester,
      _browser(
        crumbs: const [Crumb(label: 'Home', intent: Ping('home'))],
        items: items,
        open: (item) => Ping(item.name),
      ),
      onPing: (_) {},
    );
    await tester.pump();

    expect(find.byType(ListRow), findsWidgets);
    expect(find.byType(ListRow).evaluate().length, lessThan(60));
    expect(find.text('file-4999'), findsNothing);

    final list = tester.widget<ListView>(find.byType(ListView));
    final scroll = list.controller!;
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    expect(find.text('file-4999'), findsOneWidget);
    expect(find.byType(ListRow).evaluate().length, lessThan(60));
  });
}
