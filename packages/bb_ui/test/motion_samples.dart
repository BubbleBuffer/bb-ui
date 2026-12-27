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

/// The frames for a chain, which leaves out what is over 50 ms between two.
const _frame = Duration(milliseconds: 17);

Matcher _near(Object? numbers, num tolerance) => pairwiseCompare<num, num>(
  (numbers! as List).cast<num>(),
  (want, got) => (want - got).abs() <= tolerance,
  'within $tolerance of',
);

/// Plays every case of the samples in [file] and compares the frames of [art]:
/// the channels that are stated or, for samples that say more than channels,
/// everything.
Future<void> expectSamples(
  WidgetTester tester,
  MotionData art,
  String file,
) async {
  final data = parityJson(file);
  final tolerance = data['tolerance']! as num;
  final cases = (data['cases']! as List).cast<Map<String, Object?>>();
  expect(cases, isNotEmpty);
  for (final run in cases) {
    final player = MotionPlayer(tester, art, run['start']! as String);
    var now = Duration.zero;
    Future<void> goTo(num seconds) async {
      final end = Duration(
        microseconds: (seconds * Duration.microsecondsPerSecond).round(),
      );
      while (art.chains.isNotEmpty && end - now > _frame) {
        now += _frame;
        await tester.pump(_frame);
      }
      await tester.pump(end - now);
      now = end;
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
          case {'jump': final String state}:
            player.enter(state, atOnce: true);
          case {'poke': final Map<String, Object?> poke}:
            _poke(player, poke['chain']! as String, poke);
          default:
            fail('$file: what is $change?');
        }
        // Time counts from here when nothing moved before.
        await tester.pump();
      }
      await goTo(t);
      final where = '$file: ${run['name']}, $t s';
      final whole = sample.containsKey('passing');
      final parts = sample['parts']! as Map<String, Object?>;
      for (final (i, MapEntry(key: name, value: part))
          in art.parts.entries.indexed) {
        final want = parts[name] as Map<String, Object?>? ?? const {};
        final pose = player.poses[i];
        for (final (c, got) in [...pose.place, ...pose.shares].indexed) {
          final value = want[_channels[c]] ?? (whole ? (c < 3 ? 0 : 1) : got);
          expect(
            got,
            closeTo(value as num, tolerance),
            reason: '$where, $name ${_channels[c]}',
          );
        }
        if (!whole) continue;
        final (:pivot, :width, :fill, :hidden) = player.lookOf(i);
        final still = part.pivot ?? art.viewBox.center;
        final reason = '$where, $name';
        expect(
          [width, pivot.dx, pivot.dy],
          _near([
            want['strokeWidth'] ?? part.width,
            ...want['pivot'] as List? ?? [still.dx, still.dy],
          ], tolerance),
          reason: reason,
        );
        final rgb = want['fill'] ?? part.fill?.channels;
        if (rgb != null) {
          expect(fill!.channels, _near(rgb, 1), reason: reason);
        }
        expect(hidden, want['hidden'] ?? false, reason: reason);
      }
      if (!whole) continue;
      expect(player.passing, sample['passing'], reason: where);
      expect(player.order, sample['order'], reason: where);
      for (final (i, want) in (sample['edges']! as List).indexed) {
        expect(
          player.cuts[i],
          want == null ? isNull : closeTo(want as num, tolerance),
          reason: '$where, edge $i',
        );
      }
      final points = sample['points']! as Map<String, Object?>;
      for (final MapEntry(key: name, value: want) in points.entries) {
        expect(
          player.pointsOfPart(art.parts.keys.toList().indexOf(name)),
          _near(want, tolerance),
          reason: '$where, $name',
        );
      }
    }
    // Every case ends at rest: the frames stop.
    await tester.pumpAndSettle();
    player.dispose();
  }
}

void _poke(MotionPlayer player, String chain, Map<String, Object?> poke) {
  double number(String name) => (poke[name]! as num).toDouble();
  player.poke(chain, Offset(number('x'), number('y')), number('force'));
}

/// Plays every run of the `chains` samples in [file] and compares the angles of
/// the joints and the points of the parts.
Future<void> expectChainSamples(
  WidgetTester tester,
  MotionData art,
  String file,
) async {
  final runs = (parityJson(file)['chains']! as List)
      .cast<Map<String, Object?>>();
  expect(runs.map((run) => run['loop']), [null, 'wind']);
  Matcher near(Object? numbers) => _near(numbers, .001);
  for (final run in runs) {
    final player = MotionPlayer(tester, art, art.initial);
    final chain = run['chain']! as String;
    if (run['poke'] case final Map<String, Object?> poke) {
      _poke(player, chain, poke);
    }
    if (run['loop'] case final String loop) player.loop(loop);
    await tester.pump();
    // Frames of 25 ms: a longer gap than two of them is cut short.
    var frames = 0;
    for (final sample
        in (run['samples']! as List).cast<Map<String, Object?>>()) {
      final t = sample['t']! as num;
      for (; frames < (t / .025).round(); frames++) {
        await tester.pump(const Duration(milliseconds: 25));
      }
      final swing = player.swingOf(chain);
      final reason = '$file: ${run['loop'] ?? 'poke'}, $t s';
      expect(swing.angles, near(sample['angles']), reason: reason);
      final parts = sample['parts'] as Map<String, Object?>? ?? const {};
      for (final MapEntry(key: part, value: want) in parts.entries) {
        final points = swing.pointsOf(art.parts[part]!.d);
        expect(
          [
            for (final point in points) ...[point.dx, point.dy],
          ],
          near(want),
          reason: '$reason, $part',
        );
      }
    }
    player.loop(null);
    await tester.pumpAndSettle();
    player.dispose();
  }
}
