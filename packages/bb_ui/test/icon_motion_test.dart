// The motion engine, and an icon that moves to another one.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/foundation/motion_values.dart';
import 'package:bb_ui/icons/bubble_paths.g.dart';
import 'package:bb_ui/icons/icon_motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 4);
const _spring = Move.spring(
  SpringDescription(mass: 1, stiffness: 420, damping: 23),
);

Future<void> _show(
  WidgetTester tester,
  Ico icon, {
  bool reduced = false,
  bool dark = false,
}) {
  final c = dark ? AppColors.darkTheme : AppColors.light;
  return tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: AppTheme(
        colors: c,
        density: Density.pointer,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(
              child: Icon20(icon, size: IconSize.xl, color: c.textSecondary),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<List<int>> _pixels(WidgetTester tester) async {
  final box = tester.renderObject<RenderRepaintBoundary>(
    find.descendant(
      of: find.byType(Center),
      matching: find.byType(RepaintBoundary),
    ),
  );
  return (await tester.runAsync(() async {
    final image = await box.toImage(pixelRatio: 4);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return data!.buffer.asUint8List().toList();
  }))!;
}

MotionValues _values(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((p) => p.painter)
    .whereType<MovingIcoPainter>()
    .single
    .values;

void main() {
  test('an icon with an action is drawn like the still one', () {
    // Every stroke with its width, 0 for a filled shape.
    Set<(double, String)> strokes(Iterable<(double?, String)> paths) => {
      for (final (width, path) in paths)
        for (final s in path.split(RegExp('(?=M)')))
          if (s.isNotEmpty) (width ?? 0, s),
    };
    for (final MapEntry(key: icon, value: moving) in icoMotions.entries) {
      if (moving.action == null) continue;
      final parts = moving.art.parts.values;
      expect(
        strokes(parts.map((p) => (p.width, p.d))),
        strokes(bubbleRegular[icoDrawings[icon]]!.map((s) => (s.$1, s.$2))),
        reason: '${icon.name}, regular',
      );
      expect(
        strokes(
          parts.map((p) => (p.smallWidth ?? p.width, p.small ?? p.d)),
        ),
        strokes(bubbleSmall[icoDrawings[icon]]!.map((s) => (s.$1, s.$2))),
        reason: '${icon.name}, small',
      );
    }
  });

  testWidgets('a move turned around halfway keeps its place and speed', (
    tester,
  ) async {
    final values = MotionValues(tester, [0]);
    addTearDown(values.dispose);
    values.to(0, 1, _spring);
    await tester.pump();
    for (var i = 0; i < 12; i++) {
      await tester.pump(_frame);
    }
    final before = values[0];
    await tester.pump(_frame);
    final speed = values[0] - before;
    expect(speed, greaterThan(.01), reason: 'in full motion');

    final turned = values[0];
    values.to(0, 0, _spring);
    expect(values[0], turned);
    await tester.pump(_frame);
    expect(values[0] - turned, closeTo(speed, speed * .2));
    await tester.pumpAndSettle();
    expect(values[0], 0);
    expect(values.moving, isFalse);
  });

  testWidgets('delays and queued moves start on time, at any frame rate', (
    tester,
  ) async {
    Future<double> run(int frames) async {
      final values = MotionValues(tester, [0]);
      addTearDown(values.dispose);
      values.to(0, 1, _spring, delay: const Duration(milliseconds: 30));
      await tester.pump();
      for (var i = 0; i < frames; i++) {
        await tester.pump(Duration(microseconds: 120000 ~/ frames));
      }
      final at = values[0];
      await tester.pumpAndSettle();
      return at;
    }

    expect(await run(1), closeTo(await run(40), 1e-6));

    final values = MotionValues(tester, [0]);
    addTearDown(values.dispose);
    values
      ..to(0, 1, const Move.ease(Duration(milliseconds: 60), Curves.linear))
      ..to(0, 0, _spring, whenDone: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 45));
    expect(values[0], closeTo(.75, .001));
    await tester.pumpAndSettle();
    expect(values[0], 0);
  });

  testWidgets('copy moves to check and ends as the plain drawing', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      await tester.pumpWidget(const SizedBox());
      await _show(tester, Ico.check, dark: dark);
      final check = await _pixels(tester);
      await tester.pumpWidget(const SizedBox());
      await _show(tester, Ico.copy, dark: dark);
      final copy = await _pixels(tester);
      expect(copy, isNot(check));

      await _show(tester, Ico.check, dark: dark);
      // The first frame of the move is still the old icon.
      expect(_values(tester).moving, isTrue);
      expect(await _pixels(tester), copy, reason: 'same outlines');
      await tester.pump(const Duration(milliseconds: 90));
      final between = await _pixels(tester);
      expect(between, isNot(copy));
      expect(between, isNot(check));

      // Back before it is there.
      await _show(tester, Ico.copy, dark: dark);
      expect(await _pixels(tester), between);
      await tester.pumpAndSettle();
      expect(await _pixels(tester), copy);
      await _show(tester, Ico.check, dark: dark);
      await tester.pumpAndSettle();
      expect(await _pixels(tester), check);
      await _show(tester, Ico.copy, dark: dark);
      expect(await _pixels(tester), check, reason: 'its first frame too');
    }
  });

  testWidgets('a part that fades out does not flicker back', (tester) async {
    await _show(tester, Ico.copy);
    await _show(tester, Ico.check);
    final values = _values(tester);
    var last = 1.0;
    while (values.moving) {
      await tester.pump(_frame);
      expect(values[5], lessThanOrEqualTo(last));
      expect(values[5], greaterThanOrEqualTo(0));
      last = values[5];
    }
    expect(last, 0);
  });

  testWidgets('reduced motion switches at once', (tester) async {
    await _show(tester, Ico.copy, reduced: true);
    final copy = await _pixels(tester);
    await _show(tester, Ico.check, reduced: true);
    expect(_values(tester).moving, isFalse);
    expect(await _pixels(tester), isNot(copy));
  });

  testWidgets('a bell rings when its button is pressed or its count changes', (
    tester,
  ) async {
    Future<void> show({int count = 0, bool reduced = false}) =>
        tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: AppTheme(
              colors: AppColors.light,
              density: Density.pointer,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Actions(
                  actions: {
                    _Ring: CallbackAction<_Ring>(onInvoke: (_) => null),
                  },
                  child: Row(
                    children: [
                      const IconBtn(Ico.bell, intent: _Ring()),
                      Icon20(
                        Ico.bell,
                        color: AppColors.light.textPrimary,
                        playOn: count,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
    List<bool> ringing() => [
      for (final p in tester.widgetList<CustomPaint>(find.byType(CustomPaint)))
        if (p.painter case final MovingIcoPainter p) p.values.moving,
    ];

    await show();
    await tester.tap(find.byType(IconBtn), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(ringing(), [true, false]);
    await tester.pumpAndSettle();
    expect(ringing(), [false, false]);

    await show(count: 1);
    expect(ringing(), [false, true]);
    await tester.pumpAndSettle();
    await show(count: 2, reduced: true);
    expect(ringing(), [false, false]);
  });

  testWidgets('states and actions move as the shared samples say', (
    tester,
  ) async {
    const channels = [
      'x',
      'y',
      'rotate',
      'scaleX',
      'scaleY',
      'opacity',
      'drawn',
    ];
    for (final (name, art) in [('copy-check', copyCheck), ('bell', bell)]) {
      final file = File('../../parity/motion/$name.samples.json');
      final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final cases = (data['cases'] as List).cast<Map<String, dynamic>>();
      expect(cases, isNotEmpty);
      for (final run in cases) {
        final values = MotionValues(tester, art.start(run['start'] as String));
        final room = run['tolerance'] as Map<String, dynamic>? ?? const {};
        String? playing;
        var now = 0;
        Future<void> goTo(num seconds) async {
          final at = (seconds * Duration.microsecondsPerSecond).round();
          await tester.pump(Duration(microseconds: at - now));
          now = at;
        }

        final changes = [
          ...(run['changes'] as List).cast<Map<String, dynamic>>(),
        ];
        for (final sample
            in (run['samples'] as List).cast<Map<String, dynamic>>()) {
          final t = sample['t'] as num;
          while (changes.isNotEmpty && (changes.first['at'] as num) <= t) {
            final change = changes.removeAt(0);
            await goTo(change['at'] as num);
            if (change['action'] case final String action) {
              art.play(values, playing = action);
            } else {
              art.enter(values, change['state'] as String, reduced: false);
            }
          }
          await goTo(t);
          final parts = sample['parts'] as Map<String, dynamic>;
          for (final MapEntry(key: part, value: want) in parts.entries) {
            final pose = art.poseOf(values, part, action: playing).values;
            for (final MapEntry(key: channel, value: value)
                in (want as Map<String, dynamic>).entries) {
              expect(
                pose[channels.indexOf(channel)],
                closeTo(
                  value as num,
                  (room[channel] ?? data['tolerance']) as num,
                ),
                reason: '${run['name']}, $t s, $part $channel',
              );
            }
          }
        }
        await tester.pumpAndSettle();
        values.dispose();
      }
    }
  });

  test('the clapper lags behind the bell, and the ring ends neutral', () {
    final ring = bell.actions['ring']!;
    expect(ring.at('body', .2).rotate, 15);
    // The bell is on its way back while the clapper still swings out.
    expect(ring.at('body', .24).rotate, lessThan(15));
    expect(
      ring.at('clapper', .24).rotate,
      greaterThan(ring.at('clapper', .2).rotate),
    );
    for (final part in bell.parts.keys) {
      expect(ring.at(part, 1).values, const PartPose().values);
    }
  });
}

class _Ring extends Intent {
  const _Ring();
}
