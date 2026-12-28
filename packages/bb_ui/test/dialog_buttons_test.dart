// The buttons of a dialog: in a row or stacked by their labels, in reach in a
// low window with large text and above a keyboard, and part of the dialog's own
// widget in a DialogFrame.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _low = Size(360, 480);
const _keyboard = 260.0;

class _SaveIntent extends Intent {
  const _SaveIntent();
}

/// A dialog that answers its own button, which waits for a name.
class _Rename extends StatefulWidget {
  const _Rename({this.onSave});
  final ValueChanged<String>? onSave;

  @override
  State<_Rename> createState() => _RenameState();
}

class _RenameState extends State<_Rename> {
  String _name = '';

  @override
  Widget build(BuildContext context) => Actions(
    actions: {
      _SaveIntent: IntentAction<_SaveIntent>(
        (_, _) => widget.onSave?.call(_name),
        enabled: (_) => _name.isNotEmpty,
      ),
    },
    child: DialogFrame(
      title: 'Rename the model',
      step: 'Step 1 of 2',
      body: [
        const Text('It keeps its place in every list.'),
        Field(label: 'Name', onChanged: (name) => setState(() => _name = name)),
      ],
      footer: DialogButtons(
        children: [Button.primary(label: 'Save', intent: const _SaveIntent())],
      ),
    ),
  );
}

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

  const long = 'A label of many words to fill two lines';
  final text = 'A long story about what happens next. ' * 30;

  testWidgets('in reach in a low window with large text and long labels', (
    t,
  ) async {
    final dialogs = <String, (VoidCallback, List<String>)>{
      for (final side in [false, true])
        'showConfirm $side': (
          () => showConfirm(
            page,
            title: 'A title of many words to fill two lines',
            message: text,
            confirmLabel: long,
            cancelLabel: 'Another long label',
            sideBySide: side,
          ),
          [long, 'Another long label'],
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
        'DialogFrame $shrink': (
          () => showModalPanel<void>(
            page,
            (_) => DialogFrame(
              title: 'Edit',
              step: 'Step 1 of 2',
              body: [Text(text)],
              footer: buttons(action: long),
            ),
            shrink: shrink,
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

  testWidgets('a button of a DialogFrame follows the state of its dialog and '
      'reaches its actions', (t) async {
    final saved = <String>[];
    await pump(t);
    showModalPanel<void>(page, (_) => _Rename(onSave: saved.add), shrink: true);
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    expect(saved, isEmpty);
    await t.enterText(find.byType(EditableText), 'Harbour');
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    expect(saved, ['Harbour']);
    await t.tap(find.byKey(const ValueKey('dialog-close')));
    await t.pumpAndSettle();
    expect(find.byType(DialogFrame), findsNothing);
  });

  testWidgets('a long label takes a second line at the full width, and no more '
      'in a row', (t) async {
    const label = 'Long label for two';
    Future<Size> size(Widget button, {String label = label}) async {
      await pump(t, text: 1.5, child: SizedBox(width: 280, child: button));
      expect(t.takeException(), isNull);
      return t.getSize(find.widgetWithText(Button, label));
    }

    Button make(String label, {bool expand = false}) => Button.danger(
      label: label,
      icon: Ico.trash,
      expand: expand,
      intent: Run(() {}),
    );
    DialogButtons stack(String label) =>
        DialogButtons(row: DialogRow.none, children: [make(label)]);
    bool cut() => t
        .renderObject<RenderParagraph>(
          find
              .descendant(
                of: find.byType(Button),
                matching: find.byType(RichText),
              )
              .last,
        )
        .didExceedMaxLines;

    final one = await size(make('Clear', expand: true), label: 'Clear');
    expect((await size(stack('Clear'), label: 'Clear')).height, one.height);
    for (final button in [make(label, expand: true), stack(label)]) {
      final two = await size(button);
      expect(two.width, 280);
      expect(two.height, greaterThan(one.height));
      expect(cut(), isFalse);
    }

    final longer = List.filled(4, label).join(' ');
    await size(make(longer, expand: true), label: longer);
    expect(cut(), isTrue);
    expect(find.bySemanticsLabel(longer), findsOneWidget);

    final row = await size(Row(children: [Flexible(child: make(label))]));
    expect(row.height, one.height);
    expect(cut(), isTrue);
  });

  testWidgets('the step of a DialogFrame goes above a title that does not fit '
      'next to it', (t) async {
    const title = 'Confirm the number';
    const step = ValueKey('dialog-step'), close = ValueKey('dialog-close');
    var above = 0;
    bool? last;
    // Narrower bit by bit: it changes once.
    for (var width = 700.0; width >= 280; width -= 4) {
      await pump(
        t,
        size: const Size(800, 480),
        child: SizedBox(
          width: width,
          child: DialogFrame(
            title: title,
            step: 'Step 3 of 3',
            body: const [],
            footer: buttons(),
          ),
        ),
      );
      final name = t.getRect(find.text(title));
      final at = t.getRect(find.byKey(step));
      final over = at.bottom <= name.top;
      expect(over || at.left >= name.right, isTrue, reason: '$width');
      if (last != null && over != last) above++;
      last = over;
      // The close button is at the top right.
      final x = t.getRect(find.byKey(close));
      expect(x.right, width - Space.md);
      expect(x.top, lessThanOrEqualTo(at.top));
    }
    expect((above, last), (1, true));
  });

  testWidgets('a DialogFrame is announced with its title', (t) async {
    await pump(t);
    showModalPanel<void>(page, (_) => const _Rename(), shrink: true);
    await t.pumpAndSettle();
    expect(
      t.getSemantics(
        find.descendant(
          of: find.byType(DialogFrame),
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.namesRoute == true,
          ),
        ),
      ),
      isSemantics(
        label: 'Rename the model',
        scopesRoute: true,
        namesRoute: true,
      ),
    );
  });

  testWidgets('a panel with too much in it for a phone on its side scrolls', (
    t,
  ) async {
    const wide = Size(780, 360);
    await pump(t, size: wide);
    showModalPanel<void>(
      page,
      (_) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 500),
          Button.primary(label: 'Save', intent: Run(() {})),
        ],
      ),
      shrink: true,
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.ensureVisible(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('Save').hitTestable(), findsOneWidget);

    // What stays in view in a dialog of the kit still does.
    for (final (open, stays) in <(VoidCallback, List<String>)>[
      (
        () => showModalPanel<void>(
          page,
          (_) =>
              DialogFrame(title: 'Edit', body: [Text(text)], footer: buttons()),
          shrink: true,
        ),
        ['Edit', 'Save'],
      ),
      (
        () => showPickerSheet<void>(
          page,
          (_) => PickerSheet(
            header: const Text('Pick'),
            list: Text(text),
            footer: const Text('Foot'),
          ),
        ),
        ['Pick', 'Foot'],
      ),
    ]) {
      await pump(t, size: wide);
      open();
      await t.pumpAndSettle();
      final list = Scrollable.of(
        t.element(find.textContaining('A long story')),
      );
      await t.dragFrom(
        t.getCenter(find.byType(MenuSurface)),
        const Offset(0, -80),
      );
      await t.pumpAndSettle();
      expect(list.position.pixels, greaterThan(0), reason: stays.first);
      expect(t.takeException(), isNull, reason: stays.first);
      for (final label in stays) {
        expect(find.text(label).hitTestable(), findsOneWidget, reason: label);
      }
    }
  });

  testWidgets('with a keyboard the buttons of a dialog stay above it and the '
      'body scrolls', (t) async {
    final dialogs = <String, VoidCallback>{
      'DialogFrame': () =>
          showModalPanel<void>(page, (_) => const _Rename(), shrink: true),
      'DialogFrame in a layout': () => showModalPanel<void>(
        page,
        (_) => AdaptiveLayout(builder: (_, _) => const _Rename()),
        shrink: true,
      ),
      'showConfirm': () => showConfirm(
        page,
        title: 'Rename the model',
        message: 'It keeps its place in every list.',
        body: const Field(label: 'Name'),
        confirmLabel: 'Save',
        sideBySide: true,
      ),
    };
    for (final MapEntry(key: name, value: open) in dialogs.entries) {
      await pump(t, text: 1.5);
      open();
      await t.pumpAndSettle();
      await t.enterText(find.byType(EditableText), 'Harbour');
      final field = t.state(find.byType(EditableText));

      t.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: name);
      expect(t.state(find.byType(EditableText)), same(field), reason: name);
      expect(find.text('Save').hitTestable(), findsOneWidget, reason: name);
      final panel = t.getRect(find.byType(MenuSurface));
      expect(panel.bottom, lessThanOrEqualTo(_low.height - _keyboard));
      expect(t.getRect(find.text('Save')).bottom, lessThan(panel.bottom));
      final body = Scrollable.of(
        t.element(find.text('It keeps its place in every list.')),
      );
      expect(body.position.maxScrollExtent, greaterThan(0), reason: name);
      // The panel around it does not scroll as well.
      final around = Scrollable.maybeOf(body.context);
      expect(around?.position.maxScrollExtent, 0, reason: name);
      // What is typed is in sight.
      final typed = t.getRect(find.byType(EditableText));
      expect(typed.top, greaterThanOrEqualTo(panel.top), reason: name);
      expect(typed.bottom, lessThan(t.getRect(find.text('Save')).top));
    }
  });

  testWidgets('a dialog with no room for its body scrolls as a whole', (
    t,
  ) async {
    await pump(t, text: 1.5, keyboard: 360);
    showModalPanel<void>(page, (_) => const _Rename(), shrink: true);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.ensureVisible(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('Save').hitTestable(), findsOneWidget);
  });

  testWidgets('the button of askName stays above the keyboard', (t) async {
    await pump(t, text: 1.5, keyboard: _keyboard);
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
    expect(t.getRect(find.text('Save')).bottom, lessThan(480 - _keyboard));
  });
}
