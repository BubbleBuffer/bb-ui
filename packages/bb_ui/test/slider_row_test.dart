import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a slider row shows its value and reads it once', (t) async {
    final handle = t.ensureSemantics();
    var speed = 1.0;
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: AppTheme(
          colors: AppColors.light,
          density: Density.pointer,
          child: StatefulBuilder(
            builder: (context, setState) => SliderRow(
              label: 'Speed',
              value: speed,
              max: 2,
              divisions: 4,
              format: (value) => '${value.toStringAsFixed(1)}×',
              intent: (value) => Run(() => setState(() => speed = value)),
            ),
          ),
        ),
      ),
    );
    t.semantics.increase(find.semantics.byLabel('Speed'));
    await t.pump();
    expect(find.text('1.5×'), findsOneWidget);
    expect(find.semantics.byLabel('Speed'), findsOne);
    expect(
      t.getSemantics(find.bySemanticsLabel('Speed')),
      isSemantics(value: '1.5×', isSlider: true),
    );
    handle.dispose();
  });
}
