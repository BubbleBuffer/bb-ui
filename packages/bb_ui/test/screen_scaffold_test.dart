// ScreenScaffold's bar: when back shows, and the room around the actions. And
// the room MenuSurface leaves inside its clip.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _back = ValueKey('screen-back');
const _save = ValueKey('save');

Widget _app(Widget home, {Density density = Density.touch}) => AppTheme(
  colors: AppColors.light,
  density: density,
  child: WidgetsApp(
    color: AppColors.light.bgPrimary,
    home: home,
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
  ),
);

const _screen = ScreenScaffold(
  title: 'Edit',
  actions: [Button.primary(key: _save, label: 'Save', intent: Run(null))],
  body: SizedBox.expand(),
);

void main() {
  testWidgets('back shows only where there is somewhere to go back to', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_screen));
    expect(find.byKey(_back), findsNothing);

    pushScreen<void>(
      tester.element(find.text('Edit')),
      (_) => _screen,
    ).ignore();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_back));
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsOneWidget);
    expect(find.byKey(_back), findsNothing);

    // An app that answers going back itself.
    var asked = 0;
    await tester.pumpWidget(
      _app(
        PopScope(
          canPop: false,
          onPopInvokedWithResult: (_, _) => asked++,
          child: _screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_back));
    await tester.pumpAndSettle();
    expect(asked, 1);
  });

  testWidgets('an action has as much room above as at the side', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_screen));
    final page = tester.getRect(find.byType(ScreenScaffold));
    final save = tester.getRect(find.byKey(_save));
    expect(save.top - page.top, page.right - save.right);
    expect(save.top, greaterThan(page.top));
  });

  testWidgets('MenuSurface does not clip its padding', (tester) async {
    const padding = EdgeInsets.all(Space.md);
    const child = ValueKey('child');
    await tester.pumpWidget(
      _app(
        const Center(
          child: MenuSurface(
            padding: padding,
            child: SizedBox(key: child, width: 200, height: 100),
          ),
        ),
      ),
    );
    final clip = find.descendant(
      of: find.byType(MenuSurface),
      matching: find.byType(ClipPath),
    );
    expect(
      tester.getRect(clip),
      padding.inflateRect(tester.getRect(find.byKey(child))),
    );
  });
}
