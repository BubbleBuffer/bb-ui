// A popover lands under its anchor when the Navigator it opens in is not at
// the window's corner, and keeps clear of that Navigator's edges, not the
// window's.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _anchor = ValueKey('anchor');
const _paneOrigin = Offset(100, 80);
const _paneSize = Size(300, 200);

Future<void> _open(
  WidgetTester tester, {
  required Alignment align,
  double scale = 1,
}) async {
  tester.view.physicalSize = const Size(800, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: WidgetsApp(
        color: const Color(0xFFFFFFFF),
        builder: (context, _) => Stack(
          children: [
            Positioned(
              left: _paneOrigin.dx,
              top: _paneOrigin.dy,
              width: _paneSize.width,
              height: _paneSize.height,
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.topLeft,
                child: Navigator(
                  onGenerateRoute: (settings) => PageRouteBuilder<void>(
                    settings: settings,
                    pageBuilder: (_, _, _) => Padding(
                      padding: const EdgeInsets.fromLTRB(40, 40, 40, 10),
                      child: Align(
                        alignment: align,
                        child: Builder(
                          builder: (context) => GestureDetector(
                            key: _anchor,
                            behavior: HitTestBehavior.opaque,
                            onTap: () => showPopover<void>(
                              context,
                              globalRectOf(context),
                              (_) => const MenuList(
                                width: 100,
                                children: [
                                  MenuItem(label: 'One', intent: PickIntent(1)),
                                ],
                              ),
                            ),
                            child: const SizedBox(width: 40, height: 20),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(_anchor));
  await tester.pumpAndSettle();
}

void main() {
  for (final scale in [1.0, .5]) {
    testWidgets('a popover opens under its anchor in a Navigator that is '
        'offset, scale $scale', (tester) async {
      await _open(tester, align: Alignment.topLeft, scale: scale);
      final anchor = tester.getRect(find.byKey(_anchor));
      final popover = tester.getRect(find.byType(MenuList));
      expect(popover.left, moreOrLessEquals(anchor.left));
      expect(popover.top, moreOrLessEquals(anchor.bottom + Space.xxs * scale));
    });
  }

  testWidgets('a popover flips above an anchor at the Navigator\'s bottom '
      'edge, though the window has room below', (tester) async {
    await _open(tester, align: Alignment.bottomLeft);
    final anchor = tester.getRect(find.byKey(_anchor));
    final popover = tester.getRect(find.byType(MenuList));
    expect(popover.bottom, lessThanOrEqualTo(anchor.top));
  });
}
