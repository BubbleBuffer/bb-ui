// The buttons of a dialog: in a row or stacked by their labels, and in reach
// in a low window with large text.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _low = Size(360, 480);

void main() {
  late BuildContext page;

  Future<void> pump(
    WidgetTester t, {
    Size size = _low,
    double text = 1,
    double keyboard = 0,
    Density density = Density.touch,
    TextDirection direction = TextDirection.ltr,
    Widget child = const SizedBox.expand(),
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      AppTheme(
        key: UniqueKey(),
        colors: AppColors.light,
        density: density,
        child: WidgetsApp(
          color: AppColors.light.bgPrimary,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(text)),
            child: Directionality(textDirection: direction, child: child!),
          ),
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: Builder(
            builder: (context) {
              page = context;
              return Align(alignment: Alignment.topLeft, child: child);
            },
          ),
        ),
      ),
    );
  }

  const reset = ValueKey('reset');
  const cancel = ValueKey('cancel'), save = ValueKey('save');

  DialogButtons buttons({
    DialogRow row = DialogRow.end,
    String action = 'Save',
  }) => DialogButtons(
    row: row,
    leading: Button.quiet(key: reset, label: 'Reset', intent: Run(() {})),
    children: [
      Button.secondary(key: cancel, label: 'Cancel', intent: Run(() {})),
      Button.primary(key: save, label: action, intent: Run(() {})),
    ],
  );

  testWidgets('in a row while the labels fit, otherwise stacked with the main '
      'one on top', (t) async {
    Future<(Rect, Rect, Rect)> places({
      double text = 1,
      DialogRow row = DialogRow.end,
      TextDirection direction = TextDirection.ltr,
    }) async {
      await pump(
        t,
        size: const Size(800, 600),
        text: text,
        direction: direction,
        child: SizedBox(width: 400, child: buttons(row: row)),
      );
      Rect at(Key key) => t.getRect(find.byKey(key));
      return (at(reset), at(cancel), at(save));
    }

    var (r, c, s) = await places();
    expect(c.center.dy, s.center.dy);
    expect(r.left, 0);
    expect(r.right, lessThan(c.left));
    expect(c.right, lessThan(s.left));
    expect(s.right, 400);

    (r, c, s) = await places(direction: TextDirection.rtl);
    expect((s.left, r.right), (0, 400));
    expect(s.right, lessThan(c.left));

    (r, c, s) = await places(row: DialogRow.even);
    expect(c.width, s.width);
    expect(s.right, 400);
    expect(c.left - r.right, Space.sm);

    // Larger text alone is enough.
    for (final (text, row) in [(2.0, DialogRow.end), (1.0, DialogRow.none)]) {
      (r, c, s) = await places(text: text, row: row);
      expect(s.bottom, lessThan(c.top));
      expect(c.bottom, lessThan(r.top));
      expect({r.width, c.width, s.width}, {400.0});
    }
  });

  const long = 'Overwrite the copy on the other device';
  final text = 'A long story about what happens next. ' * 30;

  testWidgets('in reach in a low window with large text and long labels', (
    t,
  ) async {
    final dialogs = <String, (VoidCallback, List<String>)>{
      for (final side in [false, true])
        'showConfirm $side': (
          () => showConfirm(
            page,
            title: 'Overwrite the copy on the other device?',
            message: text,
            confirmLabel: long,
            cancelLabel: 'Keep both of them',
            sideBySide: side,
          ),
          [long, 'Keep both of them'],
        ),
      'showPanel': (
        () => showPanel<void>(
          page,
          title: 'Edit',
          builder: (_) => Text(text),
          footer: (_) => buttons(action: long),
        ),
        [long, 'Cancel', 'Reset'],
      ),
      for (final shrink in [false, true])
        'showModalPanel $shrink': (
          () => showModalPanel<void>(
            page,
            (_) => Text(text),
            shrink: shrink,
            footer: (_) => buttons(action: long),
          ),
          [long, 'Cancel', 'Reset'],
        ),
    };
    for (final MapEntry(key: name, value: (open, labels)) in dialogs.entries) {
      for (final density in Density.values) {
        await pump(t, text: 1.5, density: density);
        open();
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: name);
        var above = 0.0;
        for (final label in labels) {
          final button = find.text(label).hitTestable();
          expect(button, findsOneWidget, reason: '$name: $label');
          expect(t.getRect(button).top, greaterThan(above), reason: name);
          above = t.getRect(button).bottom;
        }
        // What is above them scrolls.
        final list = t.state<ScrollableState>(
          find
              .ancestor(
                of: find.textContaining('A long story'),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(list.position.maxScrollExtent, greaterThan(0), reason: name);
      }
    }
  });

  testWidgets('the button of askName stays above the keyboard', (t) async {
    await pump(t, text: 1.5, keyboard: 260);
    askName(
      page,
      title: 'Rename',
      problem: (_) => 'Another model has this name already',
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(EditableText), 'Harbour');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('Save').hitTestable(), findsOneWidget);
    expect(t.getRect(find.text('Save')).bottom, lessThan(480 - 260));
  });
}
