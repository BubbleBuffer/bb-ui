import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget harness({
    required GlobalKey<NavigatorState> navKey,
    Density density = Density.touch,
    Widget? home,
    RouteFactory? onGenerateRoute,
  }) => AppTheme(
    colors: AppColors.light,
    density: density,
    child: WidgetsApp(
      color: AppColors.light.bgPrimary,
      navigatorKey: navKey,
      onGenerateRoute:
          onGenerateRoute ??
          (settings) => pageRoute<void>(
            (_) => home ?? const SizedBox.expand(child: Text('home')),
            slide: true,
            motion: const MotionDurations(false),
            settings: settings,
          ),
    ),
  );

  testWidgets('pushScreen under touch pops on left-to-right swipe', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(harness(navKey: nav));
    pushScreen<void>(
      nav.currentContext!,
      (_) => const SizedBox.expand(child: Text('pushed')),
    );
    await t.pumpAndSettle();
    expect(find.text('pushed'), findsOneWidget);
    // Settled opaque route keeps underlying route offstage.
    expect(find.text('home'), findsNothing);

    await t.drag(find.text('pushed'), const Offset(400, 0));
    await t.pumpAndSettle();
    expect(find.text('pushed'), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('fast fling pops even over a short distance', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(harness(navKey: nav));
    pushScreen<void>(
      nav.currentContext!,
      (_) => const SizedBox.expand(child: Text('flung')),
    );
    await t.pumpAndSettle();

    await t.fling(find.text('flung'), const Offset(120, 0), 900);
    await t.pumpAndSettle();
    expect(find.text('flung'), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('short drag snaps back without popping the route', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(harness(navKey: nav));
    pushScreen<void>(
      nav.currentContext!,
      (_) => const SizedBox.expand(child: Text('pushed')),
    );
    await t.pumpAndSettle();

    await t.drag(find.text('pushed'), const Offset(80, 0));
    await t.pumpAndSettle();
    expect(find.text('pushed'), findsOneWidget);
    expect(find.text('home'), findsNothing);
  });

  testWidgets('root route cannot be swiped off the navigator', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(harness(navKey: nav));
    await t.pumpAndSettle();

    await t.drag(find.text('home'), const Offset(400, 0));
    await t.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(nav.currentState!.canPop(), isFalse);
  });

  testWidgets('fromLeft pops on right-to-left swipe and ignores rightwards', (
    t,
  ) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(harness(navKey: nav));
    pushScreen<void>(
      nav.currentContext!,
      (_) => const SizedBox.expand(child: Text('left-drawer')),
      fromLeft: true,
    );
    await t.pumpAndSettle();

    await t.drag(find.text('left-drawer'), const Offset(400, 0));
    await t.pumpAndSettle();
    expect(find.text('left-drawer'), findsOneWidget);

    await t.drag(find.text('left-drawer'), const Offset(-400, 0));
    await t.pumpAndSettle();
    expect(find.text('left-drawer'), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('bidirectional allows dismissing in either direction', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(harness(navKey: nav));

    pushScreen<void>(
      nav.currentContext!,
      (_) => const SizedBox.expand(child: Text('bi-left')),
      fromLeft: true,
      bidirectional: true,
    );
    await t.pumpAndSettle();
    await t.drag(find.text('bi-left'), const Offset(400, 0));
    await t.pumpAndSettle();
    expect(find.text('bi-left'), findsNothing);

    pushScreen<void>(
      nav.currentContext!,
      (_) => const SizedBox.expand(child: Text('bi-right')),
      fromLeft: true,
      bidirectional: true,
    );
    await t.pumpAndSettle();
    await t.drag(find.text('bi-right'), const Offset(-400, 0));
    await t.pumpAndSettle();
    expect(find.text('bi-right'), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('swipeBack false leaves pushed route open on swipe', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(harness(navKey: nav));
    pushScreen<void>(
      nav.currentContext!,
      (_) => const SizedBox.expand(child: Text('locked')),
      swipeBack: false,
    );
    await t.pumpAndSettle();

    await t.drag(find.text('locked'), const Offset(400, 0));
    await t.pumpAndSettle();
    expect(find.text('locked'), findsOneWidget);
  });

  testWidgets('pointer density does not trigger swipe-back', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(harness(navKey: nav, density: Density.pointer));
    pushScreen<void>(
      nav.currentContext!,
      (_) => const SizedBox.expand(child: Text('desktop-pushed')),
    );
    await t.pumpAndSettle();

    await t.drag(find.text('desktop-pushed'), const Offset(400, 0));
    await t.pumpAndSettle();
    expect(find.text('desktop-pushed'), findsOneWidget);
  });

  testWidgets('inner horizontal scrollable keeps drag instead of popping', (
    t,
  ) async {
    final nav = GlobalKey<NavigatorState>();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await t.pumpWidget(harness(navKey: nav));
    pushScreen<void>(
      nav.currentContext!,
      (_) => SingleChildScrollView(
        controller: scroll,
        scrollDirection: Axis.horizontal,
        child: const SizedBox(
          width: 1800,
          height: 200,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('scrollable-page'),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();

    await t.drag(find.byType(SingleChildScrollView), const Offset(-220, 0));
    await t.pumpAndSettle();
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(scroll.offset, greaterThan(0));
  });
}
