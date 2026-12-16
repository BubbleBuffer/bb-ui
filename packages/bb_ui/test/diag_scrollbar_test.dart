import 'dart:ui' as ui;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _variant(
  WidgetTester t,
  String name, {
  bool sem = false,
  bool linux = false,
  bool mouse = false,
  bool outer = false,
}) async {
  const overflow = true;
  if (sem) {
    final h = t.ensureSemantics();
    addTearDown(h.dispose);
  }
  if (linux) debugDefaultTargetPlatformOverride = TargetPlatform.linux;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  t.view.physicalSize = const Size(320, 140);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final controller = TextEditingController(
    text: 'A long note that wraps across three lines of words',
  );
  final focus = FocusNode();
  final key = GlobalKey();
  Widget field = SizedBox(
    width: 160,
    child: PlainField(
      controller: controller,
      focusNode: focus,
      style: const TextStyle(fontSize: 14, color: Color(0xFF000000)),
      placeholder: '',
      minLines: 2,
      maxLines: 3,
    ),
  );
      AppTheme(
    AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: ScrollConfiguration(
        behavior: const AppScrollBehavior(),
        child: WidgetsApp(
          color: const Color(0xFFFFFFFF),
          pageRouteBuilder: <T>(s, b) =>
              PageRouteBuilder<T>(settings: s, pageBuilder: (c, _, _) => b(c)),
          home: Builder(
            builder: (context) => RepaintBoundary(
              key: outer ? null : key,
              child: ColoredBox(
                color: const Color(0xFFFFFFFF),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: overflow
                        ? OverflowBox(
                            alignment: Alignment.topLeft,
                            maxHeight: double.infinity,
                            child: Builder(builder: (c) => field),
                          )
                        : field,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    ;
  await t.pumpWidget(outer ? RepaintBoundary(key: key, child: root) : root);
  await t.pump();
  await t.pump(const Duration(milliseconds: 100));
  if (mouse) {
    final g = await t.createGesture(kind: PointerDeviceKind.mouse);
    await g.addPointer(location: const Offset(-10, -10));
    addTearDown(g.removePointer);
    await t.pump();
  }
  final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(key));
  final image = (await t.runAsync(() => boundary.toImage()))!;
  final data = (await t.runAsync(
    () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
  ))!;
  var minX = 9999, minY = 9999;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final i = (y * image.width + x) * 4;
      if (data.getUint8(i) < 100) {
        if (x < minX) minX = x;
        if (y < minY) minY = y;
      }
    }
  }
  debugPrint('DIAGPX $name minX=$minX minY=$minY');
}

void main() {
  testWidgets('diag outer', (t) => _variant(t, 'outer', outer: true));
  testWidgets(
    'diag outer all',
    (t) => _variant(t, 'outerall', outer: true, sem: true, linux: true, mouse: true),
  );
  testWidgets('diag sem', (t) => _variant(t, 'sem', sem: true));
  testWidgets('diag linux', (t) => _variant(t, 'linux', linux: true));
  testWidgets('diag mouse', (t) => _variant(t, 'mouse', mouse: true));
  testWidgets(
    'diag all',
    (t) => _variant(t, 'all', sem: true, linux: true, mouse: true),
  );
}
