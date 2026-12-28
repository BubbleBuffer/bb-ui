import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child, {double width = 390}) => AppTheme(
    colors: AppColors.light,
    density: Density.touch,
    child: WidgetsApp(
      color: AppColors.light.bgPrimary,
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  );

  testWidgets('no hole before the last tile, at any width and count', (
    t,
  ) async {
    t.view.physicalSize = const Size(1600, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const gap = Space.lg;
    for (final width in const [220.0, 320.0, 390.0, 768.0, 1024.0, 1440.0]) {
      for (var count = 1; count <= 8; count++) {
        for (var wide = 0; wide < count; wide++) {
          await t.pumpWidget(
            host(
              width: width,
              TileGrid(
                wide: wide,
                children: [
                  for (var i = 0; i < count; i++) SizedBox(key: ValueKey(i)),
                ],
              ),
            ),
          );
          final boxes =
              [
                for (var i = 0; i < count; i++)
                  t.getRect(find.byKey(ValueKey(i))),
              ]..sort(
                (a, b) => a.top == b.top
                    ? a.left.compareTo(b.left)
                    : a.top.compareTo(b.top),
              );
          final reason = 'width $width, $count tiles, wide $wide';
          expect(boxes.first.topLeft, Offset.zero, reason: reason);
          for (var i = 1; i < count; i++) {
            final before = boxes[i - 1], box = boxes[i];
            if (box.top == before.top) {
              expect(
                box.left,
                closeTo(before.right + gap, .01),
                reason: reason,
              );
            } else {
              // A row ends at the edge before the next one starts.
              expect(before.right, closeTo(width, .01), reason: reason);
              expect(box.left, 0, reason: reason);
              expect(box.top, before.bottom + gap, reason: reason);
            }
          }
        }
      }
    }
  });

  testWidgets('a tile opens, and its menu opens from the button, a long press '
      'and a right click', (t) async {
    final handle = t.ensureSemantics();
    var opened = 0, renamed = 0;
    await t.pumpWidget(
      host(
        TileGrid(
          children: [
            Tile(
              title: 'Harbour',
              status: 'Draft',
              tone: Tone.sky,
              intent: Run(() => opened++),
              menu: (_) => [
                MenuItem(
                  label: 'Rename',
                  closesMenu: true,
                  intent: Run(() => renamed++),
                ),
              ],
            ),
            AddTile(label: 'New', intent: Run(() {})),
            Wrap(
              children: [
                PartTile(
                  label: 'Roof',
                  selected: true,
                  selectable: true,
                  intent: Run(() {}),
                ),
                AddTile.part(label: 'Add', intent: Run(() {})),
              ],
            ),
          ],
        ),
      ),
    );
    final tile = find.bySemanticsLabel('Harbour, Draft');
    final button = find.bySemanticsLabel('Harbour menu');
    await t.tap(tile);
    expect(opened, 1);

    for (final open in [
      () => t.tap(button),
      () => t.longPress(tile),
      () => t.tap(tile, buttons: 2),
    ]) {
      await open();
      await t.pumpAndSettle();
      await t.tap(find.text('Rename'));
      await t.pumpAndSettle();
    }
    expect((opened, renamed), (1, 3));
    expect(
      t.getSemantics(find.bySemanticsLabel('Roof')),
      isSemantics(isSelected: true, isButton: true),
    );
    handle.dispose();
  });
}
