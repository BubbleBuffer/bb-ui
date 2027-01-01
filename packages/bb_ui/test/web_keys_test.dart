// The browser build's sample of keys, run in Flutter: both are held to the one
// list in bb_web_trial/keys.json, which check-keys.mjs presses in Chrome.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// ignore: avoid_relative_lib_imports
import '../../bb_web_trial/lib/app/keys.dart';

void main() {
  testWidgets('each key of the browser build\'s sample does as listed', (
    tester,
  ) async {
    final steps = jsonDecode(
      File('../bb_web_trial/keys.json').readAsStringSync(),
    ) as List;
    await tester.pumpWidget(const KeysApp());
    await tester.pumpAndSettle();
    var log = <String>[];
    for (final step in steps.cast<Map<String, dynamic>>()) {
      final at = step['at'] as String?;
      if (at == 'empty') {
        await tester.tapAt(const Offset(700, 300));
        await tester.pump();
      } else if (at != null) {
        // The SelectableText holds an EditableText too; the field's is last.
        final target = at == 'Note'
            ? find.byType(EditableText).last
            : find.text(at);
        await tester.ensureVisible(target);
        await tester.tap(target);
        // The detector has no node of its own to ask: Tab to it is what a person
        // does, its context here.
        if (at == 'Detector') {
          Focus.of(tester.element(find.text(at))).requestFocus();
        }
        // A route comes and goes in its own time.
        await tester.pumpAndSettle();
      }

      final name = step['key'] as String?;
      if (name != null) {
        await _press(tester, step, name);
        await tester.pumpAndSettle();
      }

      log += ((step['flutter'] ?? step['log']) as List).cast<String>();
      expect(
        find.text('Log: ${log.join(', ')}', skipOffstage: false),
        findsOneWidget,
        reason: jsonEncode(step),
      );
    }
  });
}

Future<void> _press(
  WidgetTester tester,
  Map<String, dynamic> step,
  String name,
) async {
  final key = switch (name) {
    'Escape' => LogicalKeyboardKey.escape,
    'Enter' => LogicalKeyboardKey.enter,
    '?' => LogicalKeyboardKey.slash,
    _ => LogicalKeyboardKey(name.codeUnitAt(0)),
  };
  final held = [
    if (step['control'] == true) LogicalKeyboardKey.controlLeft,
    if (step['meta'] == true) LogicalKeyboardKey.metaLeft,
    if (step['shift'] == true) LogicalKeyboardKey.shiftLeft,
  ];
  for (final modifier in held) {
    await tester.sendKeyDownEvent(modifier);
  }
  await tester.sendKeyDownEvent(key, character: name.length == 1 ? name : null);
  for (var i = 0; i < (step['repeats'] as int? ?? 0); i++) {
    await tester.sendKeyRepeatEvent(key);
  }
  await tester.sendKeyUpEvent(key);
  for (final modifier in held.reversed) {
    await tester.sendKeyUpEvent(modifier);
  }
}
