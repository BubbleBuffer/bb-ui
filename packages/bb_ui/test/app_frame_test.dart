import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _App extends StatefulWidget {
  const _App();

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  String place = 'home';

  @override
  Widget build(BuildContext context) => AppFrame<String>(
    value: place,
    intent: (value) => Run(() => setState(() => place = value)),
    leading: const Text('Mark'),
    trailing: const Text('End'),
    destinations: const [
      Destination(value: 'home', label: 'Home', icon: Ico.home),
      Destination(
        value: 'library',
        label: 'Library',
        icon: Ico.library,
        tone: Tone.sky,
      ),
      Destination(value: 'settings', label: 'Settings', icon: Ico.settings),
    ],
    child: Column(children: [Text('Page $place'), const _Counter()]),
  );
}

/// Counts how often it is made.
class _Counter extends StatefulWidget {
  const _Counter();
  static int made = 0;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  @override
  void initState() {
    super.initState();
    _Counter.made++;
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  Widget app() => AppTheme(
    colors: AppColors.light,
    density: Density.touch,
    child: WidgetsApp(
      color: AppColors.light.bgPrimary,
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: const _App(),
    ),
  );

  void size(WidgetTester t, Size to) {
    t.view.physicalSize = to;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('a bar below on a phone, a rail beside on a wide window, and the '
      'page keeps its state', (t) async {
    _Counter.made = 0;
    size(t, const Size(390, 844));
    await t.pumpWidget(app());
    expect(t.getCenter(find.text('Home')).dy, greaterThan(760));
    expect(
      t.getCenter(find.text('Library')).dy,
      t.getCenter(find.text('Home')).dy,
    );
    expect(find.text('Mark'), findsNothing);

    size(t, const Size(1440, 900));
    await t.pumpAndSettle();
    expect(t.getCenter(find.text('Library')).dx, lessThan(Layout.railWidth));
    expect(t.getTopLeft(find.text('Mark')).dy, lessThan(40));
    expect(_Counter.made, 1);
  });

  testWidgets('the arrow keys open the places and the open one is the only tab '
      'stop', (t) async {
    size(t, const Size(1440, 900));
    await t.pumpWidget(app());
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    for (final (key, place) in [
      (LogicalKeyboardKey.arrowDown, 'library'),
      (LogicalKeyboardKey.end, 'settings'),
      (LogicalKeyboardKey.arrowDown, 'home'),
      (LogicalKeyboardKey.arrowUp, 'settings'),
    ]) {
      await t.sendKeyEvent(key);
      await t.pumpAndSettle();
      expect(find.text('Page $place'), findsOneWidget);
    }
    final focused = FocusManager.instance.primaryFocus;
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    // Nothing else in this app takes the focus, so it comes back.
    expect(FocusManager.instance.primaryFocus, focused);
  });

  testWidgets('a screen reader hears the places, which one is open, and opens '
      'another', (t) async {
    final handle = t.ensureSemantics();
    size(t, const Size(390, 844));
    await t.pumpWidget(app());
    expect(find.bySemanticsLabel('Places'), findsOneWidget);
    Matcher place({required bool open}) => isSemantics(
      isButton: true,
      isSelected: open,
      isInMutuallyExclusiveGroup: true,
      hasTapAction: !open,
    );
    expect(t.getSemantics(find.bySemanticsLabel('Home')), place(open: true));
    final library = t.getSemantics(find.bySemanticsLabel('Library'));
    expect(library, place(open: false));
    t.semantics.tap(find.semantics.byLabel('Library'));
    await t.pumpAndSettle();
    expect(find.text('Page library'), findsOneWidget);
    expect(t.getSemantics(find.bySemanticsLabel('Library')), place(open: true));
    handle.dispose();
  });

  testWidgets('the bar makes room for the on-screen keyboard', (t) async {
    size(t, const Size(390, 844));
    await t.pumpWidget(app());
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    await t.pumpAndSettle();
    expect(find.text('Home'), findsNothing);
  });
}
