// The docked strip and the on-screen keys: what they do under a finger, and
// that a text field keeps its focus (and so the on-screen keyboard) meanwhile.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

const _phone = Size(360, 640);
const _homeIndicator = 24.0;

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = _phone,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.darkTheme,
      density: Density.touch,
      child: WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: child,
      ),
    ),
  );
}

void main() {
  testWidgets('a docked strip fits nine icons on a phone, opens upward and '
      'leaves the focus in the text field', (tester) async {
    final field = FocusNode();
    final text = TextEditingController();
    addTearDown(field.dispose);
    addTearDown(text.dispose);
    final hits = <Object?>[];
    tester.view.padding = const FakeViewPadding(bottom: _homeIndicator);
    await _pump(
      tester,
      Answer(
        onPing: (ping) => hits.add(ping.tag),
        child: Column(
          children: [
            EditableText(
              controller: text,
              focusNode: field,
              autofocus: true,
              style: const TextStyle(),
              cursorColor: const Color(0xFFFFFFFF),
              backgroundCursorColor: const Color(0xFFFFFFFF),
            ),
            const Spacer(),
            Builder(
              builder: (context) => EdgeStrip.docked(
                pinLast: true,
                below: const KeyPad(
                  rows: [
                    [
                      LatchKey(
                        label: 'Ctrl',
                        value: KeyLatch.off,
                        intent: Ping.new,
                      ),
                      LatchKey(
                        label: 'Alt',
                        value: KeyLatch.off,
                        intent: Ping.new,
                      ),
                    ],
                  ],
                ),
                items: [
                  for (var i = 0; i < 8; i++)
                    EdgeStripButton(
                      icon: Ico.keyboard,
                      semanticLabel: 'Item $i',
                      intent: Ping(i),
                    ),
                  Builder(
                    builder: (context) => EdgeStripButton(
                      icon: Ico.more,
                      semanticLabel: 'More',
                      menu: true,
                      intent: Run(
                        () => showPopover<void>(
                          context,
                          globalRectOf(context),
                          above: true,
                          keepFocus: true,
                          (_) => const MenuList(
                            children: [
                              MenuItem(label: 'Stay', intent: Ping('stay')),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    final strip = tester.getRect(find.byType(EdgeStrip));
    expect(strip.width, _phone.width);
    expect(strip.bottom, _phone.height);
    expect(
      tester.getRect(find.byType(KeyPad)).bottom,
      lessThanOrEqualTo(_phone.height - _homeIndicator),
    );
    expect(find.bySemanticsLabel('Scroll controls right'), findsNothing);
    await tester.tap(find.byType(EdgeStripButton).first);
    await tester.tap(find.text('Alt'));
    expect(hits, [0, KeyLatch.once]);
    expect(field.hasPrimaryFocus, isTrue);

    await tester.tap(find.byType(EdgeStripButton).last);
    await tester.pumpAndSettle();
    final menu = find.byType(MenuList);
    expect(tester.getRect(menu).bottom, lessThanOrEqualTo(strip.top));
    await tester.tap(find.text('Stay'));
    expect(hits, [0, KeyLatch.once, 'stay']);
    expect(field.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(field.hasPrimaryFocus, isTrue);
    // On Linux a tap beside a text field takes its focus.
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('a labelled bar gives its items equal widths across the phone, '
      'names under the icons and above over them', (tester) async {
    final semantics = tester.ensureSemantics();
    const names = ['One', 'Two', 'Three', 'Four', 'Five', 'Six'];
    final hits = <Object?>[];
    const width = 390.0;
    await _pump(
      tester,
      size: const Size(width, 640),
      Answer(
        onPing: (ping) => hits.add(ping.tag),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: EdgeStrip.docked(
            labelled: true,
            pinLast: true,
            above: const Text('Above'),
            items: [
              for (final name in names)
                EdgeStripButton(
                  icon: Ico.keyboard,
                  label: name,
                  semanticLabel: 'Open $name',
                  intent: Ping(name),
                ),
            ],
          ),
        ),
      ),
    );
    // The first frame already shows a bar that fits.
    final opacity = find.descendant(
      of: find.byType(EdgeStrip),
      matching: find.byWidgetPredicate((w) => w is Opacity && w.opacity == 0),
    );
    expect(opacity, findsNothing);
    await tester.pump();
    final buttons = find.byType(EdgeStripButton);
    for (var i = 0; i < names.length; i++) {
      expect(tester.getSize(buttons.at(i)).width, width / names.length);
      expect(find.text(names[i]), findsOneWidget);
    }
    expect(tester.getRect(buttons.last).right, width);
    expect(find.bySemanticsLabel('Scroll controls right'), findsNothing);
    expect(
      tester.getRect(find.text('Above')).bottom,
      lessThanOrEqualTo(tester.getRect(buttons.first).top),
    );
    await tester.tap(find.bySemanticsLabel('Open Six'));
    expect(hits, ['Six']);
    semantics.dispose();
  });

  testWidgets('a latch key goes off, once, locked, and locks on a long press', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var value = KeyLatch.off;
    late StateSetter update;
    await _pump(
      tester,
      Answer(
        onPing: (ping) => update(() => value = ping.tag! as KeyLatch),
        child: Center(
          child: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return LatchKey(label: 'Ctrl', value: value, intent: Ping.new);
            },
          ),
        ),
      ),
    );
    final key = find.byType(LatchKey);
    for (final (state, name) in [
      (KeyLatch.once, 'Ctrl, next key only'),
      (KeyLatch.locked, 'Ctrl, locked'),
      (KeyLatch.off, 'Ctrl'),
    ]) {
      await tester.tap(key);
      await tester.pumpAndSettle();
      expect(value, state);
      expect(find.bySemanticsLabel(name), findsOneWidget);
    }
    for (final state in [KeyLatch.locked, KeyLatch.off]) {
      await tester.longPress(key);
      await tester.pumpAndSettle();
      expect(value, state);
    }
    semantics.dispose();
  });

  testWidgets('an arrow repeats while it is held and always lets go', (
    tester,
  ) async {
    final hits = <Object?>[];
    var shown = true;
    late StateSetter update;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          update = setState;
          return Answer(
            // Rebuilds as an app does, also when the pad is taken away.
            onPing: (ping) => setState(() => hits.add(ping.tag)),
            child: Center(
              child: shown
                  ? ArrowPad(
                      intent: Ping.new,
                      release: (arrow) => Ping('${arrow.name} up'),
                    )
                  : null,
            ),
          );
        },
      ),
    );
    final up = find.byType(KeyButton).first;
    var finger = await tester.startGesture(tester.getCenter(up));
    expect(hits, [AxisDirection.up]);
    await finger.moveBy(const Offset(0, 24));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 160));
    expect(hits, List.filled(7, AxisDirection.up));
    await finger.up();
    await tester.pump(const Duration(seconds: 1));
    expect(hits, [...List.filled(7, AxisDirection.up), 'up up']);

    hits.clear();
    finger = await tester.startGesture(tester.getCenter(up));
    update(() => shown = false);
    await tester.pump();
    expect(hits, [AxisDirection.up, 'up up']);
    await finger.up();
    await tester.pump(const Duration(seconds: 1));
    expect(hits, hasLength(2));
    expect(tester.takeException(), isNull);
  });
}
