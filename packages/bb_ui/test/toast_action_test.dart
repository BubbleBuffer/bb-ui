import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _UndoIntent extends Intent {
  const _UndoIntent();
}

void main() {
  late BuildContext page;
  var undone = 0;
  final field = FocusNode();
  tearDownAll(field.dispose);

  Future<void> pump(WidgetTester t) async {
    undone = 0;
    await t.pumpWidget(
      WidgetsApp(
        color: AppColors.light.bgPrimary,
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: AppTheme(
          colors: AppColors.darkTheme,
          density: Density.pointer,
          shape: Shapes(ctl: Radii.pill, field: Radii.pill, panel: Radii.pill),
          typeScale: TypeScale.touch,
          child: Actions(
            actions: {
              _UndoIntent: CallbackAction<_UndoIntent>(
                onInvoke: (_) => undone++,
              ),
            },
            child: Focus(
              focusNode: field,
              autofocus: true,
              child: Builder(
                builder: (context) {
                  page = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  ToastHandle show() => showActionToast(
    page,
    title: 'Deleted',
    actionLabel: 'Undo',
    action: const _UndoIntent(),
  );

  testWidgets(
    'the button runs the action of the page and takes the toast away',
    (t) async {
      await pump(t);
      show();
      await t.pump();
      await t.tap(find.text('Undo'));
      await t.pump();
      expect(undone, 1);
      expect(find.text('Deleted'), findsNothing);
    },
  );

  testWidgets('F6 reaches the button; the toast waits there and goes after', (
    t,
  ) async {
    await pump(t);
    show();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.f6);
    await t.pump();
    expect(field.hasFocus, isFalse);
    await t.pump(Motion.toastAction * 2);
    expect(find.text('Deleted'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump();
    expect(field.hasFocus, isTrue);
    await t.pump();
    await t.pump(Motion.toastAction * 2);
    await t.pump();
    expect(find.text('Deleted'), findsNothing);

    show();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.f6);
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pump();
    expect(undone, 1);
    expect(field.hasFocus, isTrue);
  });

  testWidgets('a toast has the whole theme of the page, not only its colours', (
    t,
  ) async {
    await pump(t);
    late AppTheme theme;
    showToast(
      page,
      builder: (context, _) {
        theme = AppTheme.of(context);
        return const ToastCard(title: 'Saved');
      },
    );
    await t.pump();
    final own = AppTheme.of(page);
    expect(
      (theme.colors, theme.shape, theme.typeScale, theme.metricsOverride),
      (own.colors, own.shape, own.typeScale, own.metricsOverride),
    );
    await t.pump(Motion.toast);
    await t.pump();
  });
}
