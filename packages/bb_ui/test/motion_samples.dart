// The sample values both kits' motion players are tested against.

import 'dart:convert';
import 'dart:io';

import 'package:bb_ui/motion/motion_data.dart';
import 'package:bb_ui/motion/motion_player.dart';
import 'package:flutter_test/flutter_test.dart';

/// A JSON file of `parity/`.
Map<String, Object?> parityJson(String file) =>
    jsonDecode(File('../../parity/$file').readAsStringSync())
        as Map<String, Object?>;

const _channels = ['x', 'y', 'rotate', 'scaleX', 'scaleY', 'opacity', 'drawn'];

/// Plays every case of the samples in [file] and compares the parts of [art].
Future<void> expectSamples(
  WidgetTester tester,
  MotionData art,
  String file,
) async {
  final data = parityJson(file);
  final cases = (data['cases']! as List).cast<Map<String, Object?>>();
  expect(cases, isNotEmpty);
  final names = art.parts.keys.toList();
  for (final run in cases) {
    final player = MotionPlayer(tester, art, run['start']! as String);
    var now = 0;
    Future<void> goTo(num seconds) async {
      final at = (seconds * Duration.microsecondsPerSecond).round();
      await tester.pump(Duration(microseconds: at - now));
      now = at;
    }

    final changes = [...(run['changes']! as List).cast<Map<String, Object?>>()];
    for (final sample
        in (run['samples']! as List).cast<Map<String, Object?>>()) {
      final t = sample['t']! as num;
      while (changes.isNotEmpty && (changes.first['at']! as num) <= t) {
        final change = changes.removeAt(0);
        await goTo(change['at']! as num);
        switch (change) {
          case {'action': final String action}:
            player.play(action);
          case {'loop': final String? loop}:
            player.loop(loop);
          case {'state': final String state}:
            player.enter(state);
        }
      }
      await goTo(t);
      final poses = player.poses;
      final parts = sample['parts']! as Map<String, Object?>;
      for (final MapEntry(key: part, value: want) in parts.entries) {
        final pose = poses[names.indexOf(part)].values;
        for (final MapEntry(key: channel, :value)
            in (want! as Map<String, Object?>).entries) {
          expect(
            pose[_channels.indexOf(channel)],
            closeTo(value! as num, data['tolerance']! as num),
            reason: '$file: ${run['name']}, $t s, $part $channel',
          );
        }
      }
    }
    await tester.pumpAndSettle();
    player.dispose();
  }
}
