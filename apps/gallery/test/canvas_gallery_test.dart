import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui_gallery/gallery.dart';
import 'package:bb_ui_testing/bb_ui_testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the canvas scene draws a rectangle and zooms by its control', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(const GalleryApp(scene: GalleryScene.canvas));
    await tester.pump();
    expect(find.text('Canvas'), findsOneWidget);
    expect(find.byKey(const ValueKey('bb-part-rect-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('bb-part-rect-2')), findsNothing);

    final g = await tester.startGesture(
      const Offset(300, 300),
      kind: PointerDeviceKind.mouse,
    );
    await g.moveTo(const Offset(380, 360));
    await g.up();
    await tester.pump();
    expect(find.byKey(const ValueKey('bb-part-rect-2')), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Zoom in'));
    await tester.pump();
    expect(find.text('125%'), findsOneWidget);
    expectDistinctControls(
      takeControlInventory(tester, view: 'canvas'),
      allowlist: 'test/control-allowlist.txt',
    );
    handle.dispose();
  });
}
