// Every Ico has a drawing that paints, and an icon has apricot details only in
// plain ink.

import 'dart:ui' show PictureRecorder;

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/foundation/local_intent.dart';
import 'package:bb_ui/icons/bubble_paths.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every Ico has a drawing, and every drawing is used and paints', () {
    expect(icoDrawings.keys.toSet(), Ico.values.toSet());
    expect(icoDrawings.values.toSet(), bubbleRegular.keys.toSet());
    expect(bubbleSmall.keys.toSet(), bubbleRegular.keys.toSet());
    final canvas = Canvas(PictureRecorder());
    const ink = Color(0xFF000000);
    for (final icon in Ico.values) {
      paintIco(canvas, icon, const Rect.fromLTWH(0, 0, 16, 16), ink);
      paintIco(canvas, icon, const Rect.fromLTWH(0, 0, 24, 24), ink, bean: ink);
    }
  });

  testWidgets('an icon is apricot in plain ink only', (tester) async {
    final c = AppColors.light;
    Future<Color?> bean(Widget icon) async {
      await tester.pumpWidget(
        AppTheme(
          colors: c,
          density: Density.pointer,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(child: icon),
          ),
        ),
      );
      final paint = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((p) => p.painter)
          .whereType<IcoPainter>();
      return paint.single.bean;
    }

    final apricot = c.palette.spaceApricot;
    expect(await bean(Icon20(Ico.home, color: c.textPrimary)), apricot);
    expect(await bean(Icon20(Ico.home, color: c.accentText)), isNull);
    expect(await bean(Icon20(Ico.home, color: c.textDisabled)), isNull);
    // The light ink of an accent fill is the text colour, so the button has to
    // say that its icon stays in one colour.
    expect(c.accentInk, c.textPrimary);
    const go = LocalIntent(_nothing);
    final onFill = Button.primary(label: 'Go', icon: Ico.home, intent: go);
    final onSheet = Button.secondary(label: 'Go', icon: Ico.home, intent: go);
    expect(await bean(LocalActions(child: onFill)), isNull);
    expect(await bean(LocalActions(child: onSheet)), apricot);
  });
}

void _nothing() {}
