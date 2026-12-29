import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late BuildContext page;

  Future<void> pump(WidgetTester t, Size size) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.touch,
        child: WidgetsApp(
          color: AppColors.light.bgPrimary,
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: Builder(
            builder: (context) {
              page = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
  }

  const phone = Size(390, 844), desktop = Size(1440, 900);
  Widget form(BuildContext _) => const Field(label: 'Title', autofocus: true);
  bool typing(WidgetTester t) => t
      .state<EditableTextState>(find.byType(EditableText))
      .widget
      .focusNode
      .hasFocus;

  testWidgets('a field asks for the focus in every kind of panel', (t) async {
    for (final (size, open) in [
      (phone, () => showPanel<void>(page, title: 'Edit', builder: form)),
      (desktop, () => showPanel<void>(page, title: 'Edit', builder: form)),
      (
        desktop,
        () => showPanel<void>(
          page,
          title: 'Edit',
          builder: form,
          place: PanelPlace.middle,
        ),
      ),
      (desktop, () => showModalPanel<void>(page, form)),
    ]) {
      await pump(t, size);
      open();
      await t.pumpAndSettle();
      expect(typing(t), isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.byType(EditableText), findsNothing);
    }
  });

  testWidgets('Escape closes a panel in which nothing asks for the focus', (
    t,
  ) async {
    await pump(t, desktop);
    showPanel<void>(page, title: 'Edit', builder: (_) => const Text('Plain'));
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(find.text('Plain'), findsNothing);
  });

  testWidgets('a resized window moves the open panel and keeps what is typed', (
    t,
  ) async {
    await pump(t, desktop);
    showPanel<void>(
      page,
      title: 'Edit',
      builder: form,
      footer: (_) => const Text('Foot'),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(EditableText), 'Harbour');
    expect(t.getRect(find.text('Edit')).left, greaterThan(1000));
    t.view.physicalSize = phone;
    await t.pumpAndSettle();
    expect(find.byType(SheetSurface), findsOneWidget);
    expect(find.text('Harbour'), findsOneWidget);
    expect(find.text('Foot'), findsOneWidget);
    expect(typing(t), isTrue);
  });

  testWidgets('askName gives a trimmed name, and none that is empty or taken', (
    t,
  ) async {
    await pump(t, phone);
    String? name;
    askName(
      page,
      title: 'Rename',
      initial: 'Harbour',
      problem: (name) => name == 'Bridge' ? 'Taken' : null,
    ).then((value) => name = value);
    await t.pumpAndSettle();
    final field = find.byType(EditableText);
    expect(
      t.widget<EditableText>(field).controller.selection,
      const TextSelection(baseOffset: 0, extentOffset: 7),
    );
    for (final wrong in ['  ', 'Bridge']) {
      await t.enterText(field, wrong);
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(field, findsOneWidget, reason: wrong);
    }
    expect(find.text('Taken'), findsOneWidget);
    await t.enterText(field, ' Tower ');
    await t.pump();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(name, 'Tower');
  });

  testWidgets('a titled picker keeps its title and close button in view, '
      'as a sheet and as a dialog', (t) async {
    Widget rows(BuildContext _) => Column(
      children: [for (var i = 0; i < 80; i++) Text('Row $i')],
    );
    for (final size in [phone, desktop]) {
      await pump(t, size);
      showPickerSheet<void>(page, rows, title: 'Files');
      await t.pumpAndSettle();
      expect(
        find.byType(DialogFrame),
        size == desktop ? findsOneWidget : findsNothing,
      );
      final title = t.getRect(find.text('Files'));
      final close = find.byKey(const ValueKey('dialog-close'));
      final closeAt = t.getRect(close);
      final row = t.getTopLeft(find.text('Row 0'));
      await t.drag(find.text('Row 5'), const Offset(0, -200));
      await t.pumpAndSettle();
      expect(t.getTopLeft(find.text('Row 0')).dy, lessThan(row.dy));
      expect(t.getRect(find.text('Files')), title);
      expect(t.getRect(close), closeAt);
      await t.tap(close);
      await t.pumpAndSettle();
      expect(find.text('Files'), findsNothing);
    }
  });
}
