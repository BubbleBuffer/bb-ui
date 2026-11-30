// Toggle reads its purpose to a screen reader when given a label.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

void main() {
  testWidgets('Toggle carries its semantic label and state', (tester) async {
    final handle = tester.ensureSemantics();
    addTearDown(handle.dispose);
    var changed = false;
    await tester.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Answer(
            onPing: (ping) => changed = ping.tag as bool,
            child: Toggle(
              value: false,
              semanticLabel: 'Wi-Fi',
              intent: (v) => Ping(v),
            ),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Wi-Fi'), findsOneWidget);
    await tester.tap(find.byType(Toggle));
    expect(changed, isTrue);
  });
}
