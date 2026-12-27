// The keyboard and the system bars: panels, sheets and screens end above the keyboard,
// the field being typed in stays visible, and SystemInsets pads by the bars
// without a floor.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _window = Size(400, 700);
const _keyboard = 300.0;

void _view(WidgetTester tester, {double keyboard = 0, double bottomBar = 0}) {
  tester.view.physicalSize = _window;
  tester.view.devicePixelRatio = 1;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  tester.view.viewPadding = FakeViewPadding(bottom: bottomBar);
  tester.view.padding = FakeViewPadding(bottom: bottomBar);
  addTearDown(tester.view.reset);
}

Widget _app(GlobalKey<NavigatorState> nav, Widget home) => AppTheme(
  colors: AppColors.light,
  density: Density.pointer,
  child: WidgetsApp(
    color: AppColors.light.bgPrimary,
    navigatorKey: nav,
    onGenerateRoute: (settings) => PageRouteBuilder<void>(
      settings: settings,
      pageBuilder: (_, _, _) => home,
    ),
  ),
);

/// A column taller than the panel, ending in a field.
Widget _form(TextEditingController text, FocusNode focus) => Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    const SizedBox(height: 500),
    SizedBox(
      key: const ValueKey('field'),
      height: 40,
      child: PlainField(
        controller: text,
        focusNode: focus,
        style: const TextStyle(fontSize: 14),
        placeholder: 'Name',
      ),
    ),
  ],
);

void main() {
  for (final shrink in [false, true]) {
    testWidgets('showModalPanel ends above the keyboard (shrink: $shrink)', (
      tester,
    ) async {
      _view(tester, keyboard: _keyboard);
      final nav = GlobalKey<NavigatorState>();
      final text = TextEditingController(text: 'x')
        ..selection = const TextSelection.collapsed(offset: 0);
      final focus = FocusNode();
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(_app(nav, const SizedBox.expand()));
      showModalPanel<void>(
        nav.currentContext!,
        (_) => shrink
            ? _form(text, focus)
            : ListView(children: [_form(text, focus)]),
        shrink: shrink,
      );
      await tester.pumpAndSettle();
      final panel = tester.getRect(find.byType(MenuSurface));
      expect(panel.bottom, lessThanOrEqualTo(_window.height - _keyboard));
      focus.requestFocus();
      await tester.pumpAndSettle();
      final field = tester.getRect(find.byKey(const ValueKey('field')));
      expect(field.bottom, lessThanOrEqualTo(_window.height - _keyboard));
      expect(field.top, greaterThanOrEqualTo(panel.top));
    });
  }

  testWidgets(
    'a shrunk panel keeps its state when the keyboard comes and goes',
    (tester) async {
      _view(tester);
      final nav = GlobalKey<NavigatorState>();
      final text = TextEditingController();
      final focus = FocusNode();
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(_app(nav, const SizedBox.expand()));
      showModalPanel<void>(
        nav.currentContext!,
        (_) => _form(text, focus),
        shrink: true,
      );
      await tester.pumpAndSettle();
      final before = tester.state(find.byType(EditableText));
      for (final keyboard in [_keyboard, 0.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        expect(tester.state(find.byType(EditableText)), same(before));
      }
    },
  );

  testWidgets('showSheet stands on the keyboard, once', (tester) async {
    _view(tester, keyboard: _keyboard);
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(nav, const SizedBox.expand()));
    double? inner;
    showSheet<void>(nav.currentContext!, (context) {
      inner = MediaQuery.viewInsetsOf(context).bottom;
      return const SheetSurface(
        footer: SizedBox(key: ValueKey('footer'), height: 40),
        children: [SizedBox(height: 900)],
      );
    });
    await tester.pumpAndSettle();
    final sheet = tester.getRect(find.byType(SheetSurface));
    expect(sheet.bottom, _window.height - _keyboard);
    expect(sheet.top, greaterThanOrEqualTo(0));
    final footer = tester.getRect(find.byKey(const ValueKey('footer')));
    expect(footer.bottom, lessThanOrEqualTo(sheet.bottom));
    expect(inner, 0);
  });

  testWidgets('ScreenScaffold body ends above the keyboard', (tester) async {
    _view(tester, keyboard: _keyboard, bottomBar: 20);
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(
        nav,
        const ScreenScaffold(
          title: 'Edit',
          body: SizedBox.expand(key: ValueKey('body')),
        ),
      ),
    );
    final body = tester.getRect(find.byKey(const ValueKey('body')));
    expect(body.bottom, _window.height - _keyboard);
  });

  testWidgets('SystemInsets pads by the bars, the keyboard wins, no floor', (
    tester,
  ) async {
    for (final (keyboard, bar, bottom) in [
      (0.0, 24.0, 24.0),
      (_keyboard, 24.0, _keyboard),
      // Almost the whole window: nothing keeps a minimum for the content.
      (600.0, 24.0, 600.0),
    ]) {
      _view(tester, keyboard: keyboard, bottomBar: bar);
      await tester.pumpWidget(
        AppTheme(
          colors: AppColors.light,
          density: Density.pointer,
          child: WidgetsApp(
            color: AppColors.light.bgPrimary,
            builder: (_, _) => SystemInsets(
              color: AppColors.light.bgSecondary,
              child: const SizedBox.expand(key: ValueKey('content')),
            ),
          ),
        ),
      );
      final content = tester.getRect(find.byKey(const ValueKey('content')));
      expect(content.bottom, _window.height - bottom, reason: '$keyboard');
    }
  });
}
