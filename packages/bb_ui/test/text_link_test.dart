// A link that reads as text.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a text link tells its address and sends it on a tap', (
    tester,
  ) async {
    final opened = <Uri>[];
    final uri = Uri.parse('projects/one/');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: AppTheme.profile(
          profile: ThemeProfile.standard,
          dark: false,
          child: Actions(
            actions: {
              OpenLinkIntent: CallbackAction<OpenLinkIntent>(
                onInvoke: (intent) => opened.add(intent.uri),
              ),
            },
            child: Center(
              child: TextLink('One', uri: uri, style: const TextStyle()),
            ),
          ),
        ),
      ),
    );
    final node = tester.getSemantics(find.text('One'));
    expect(node, isSemantics(label: 'One', isLink: true));
    expect(node.getSemanticsData().linkUrl, uri);
    await tester.tap(find.text('One'));
    expect(opened, [uri]);
  });
}
