// Every Ico names a Lucide glyph, and the glyph draws.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every Ico has a glyph', () {
    expect(icoGlyphs.keys.toSet(), Ico.values.toSet());
  });

  testWidgets('the scan, camera, plug and pin glyphs draw', (tester) async {
    const names = [
      Ico.scanLine,
      Ico.scanEye,
      Ico.scan,
      Ico.camera,
      Ico.power,
      Ico.split,
      Ico.crosshair,
      Ico.minimize2,
      Ico.wifiOff,
      Ico.unplug,
      Ico.tv,
      Ico.clipboardPaste,
      Ico.ban,
      Ico.penTool,
      Ico.hexagon,
      Ico.focus,
      Ico.pin,
      Ico.pinOff,
    ];
    await tester.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Wrap(
            children: [
              for (final n in names) Icon20(n, color: const Color(0xFF000000)),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(Icon20), findsNWidgets(names.length));
    expect(tester.takeException(), isNull);
  });
}
