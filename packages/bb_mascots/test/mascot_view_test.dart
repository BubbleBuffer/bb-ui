import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:bb_mascots/bb_mascots.dart';
import 'package:bb_mascots/src/mascot.dart';
import 'package:bb_mascots/src/mascot_tokens.dart';
import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/motion.dart';
import 'package:bb_ui/motion/motion_art.dart' show MotionPainter;
import 'package:bb_ui/motion/motion_json.dart';
import 'package:bb_ui/motion/motion_player.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Shows [cat] with its box at 100, 100 and a pixel for each unit.
Future<void> _show(
  WidgetTester tester,
  MascotView cat, {
  bool dark = false,
  bool reduced = false,
}) async {
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: AppTheme(
        colors: dark ? AppColors.darkTheme : AppColors.light,
        density: Density.pointer,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(padding: const EdgeInsets.all(100), child: cat),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Where that is, for a place on the artwork.
Offset _at(double x, double y) => Offset(100 + x, 100 + y);
final _head = _at(100, 100);

({String? state, String? loop}) _does(WidgetTester tester) {
  final view = tester.widget<MotionArtView>(find.byType(MotionArtView));
  return (state: view.state, loop: view.loop);
}

MotionPlayer _player(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<MotionPainter>()
    .single
    .player;

double _eyes(WidgetTester tester) {
  final player = _player(tester);
  return player.poses[player.art.parts.keys.toList().indexOf('look-left')].x;
}

/// What it does in the next [seconds], each once.
Future<List<String>> _stops(WidgetTester tester, double seconds) async {
  final stops = <String>[];
  for (var t = 0.0; t < seconds; t += .02) {
    final (:state, :loop) = _does(tester);
    final stop = '$state $loop';
    if (stops.isEmpty || stops.last != stop) stops.add(stop);
    await tester.pump(const Duration(milliseconds: 20));
  }
  return stops;
}

void main() {
  test('both files have what the poses, the hands and the eyes need', () {
    for (final mascot in Mascot.values) {
      final file = File('lib/art/${mascot.name}.json').readAsStringSync();
      final art = motionFromJson(jsonDecode(file) as Map<String, Object?>);
      for (final stance in [
        for (final pose in MascotPose.values) pose.stance,
        Stance.petted,
        Stance.seated,
      ]) {
        for (final side in ['', if (stance.sided) '-right']) {
          expect(art.states, contains('${stance.state}$side'));
          if (stance.loop case final loop?) {
            expect(art.loops, contains('$loop$side'));
          }
        }
      }
      expect(art.actions.keys, containsAll(['tap', 'trick', 'happy']));
      expect(art.parts.keys, containsAll(Eyes.parts));
      // The light line around them bends with them.
      expect(art.chainOf('glow-tail-rim'), 'tail');
      expect(art.chainOf('glow-rim-l'), 'ear-l');
      expect(art.chainOf('glow-rim-r'), 'ear-r');
    }
  });

  testWidgets('it goes from pose to pose as a cat does', (tester) async {
    Future<List<String>> to(
      MascotPose pose, [
      MascotFacing facing = MascotFacing.left,
    ]) async {
      await _show(tester, MascotView(pose: pose, facing: facing, size: 200));
      return _stops(tester, 4);
    }

    expect(await to(MascotPose.sitting), ['rest idle']);
    expect(await to(MascotPose.asleep), ['asleep asleep']);
    expect(await to(MascotPose.sitting), ['drowsy calm', 'rest idle']);
    expect(await to(MascotPose.hidden), ['hidden null']);
    expect(await to(MascotPose.peeking), ['peek idle']);
    expect(await to(MascotPose.walking, MascotFacing.right), [
      'seat-right side-idle-right',
      'stand-right side-idle-right',
      'stand-right walk-right',
    ]);
    expect(await to(MascotPose.walking), [
      'stand-right side-idle-right',
      'stand side-idle',
      'stand walk',
    ]);
    expect(await to(MascotPose.standing), ['stand side-idle']);
    expect(await to(MascotPose.drowsy), ['drowsy calm']);
    expect(await to(MascotPose.standing), ['stand side-idle']);
    expect(await to(MascotPose.sitting), ['seat side-idle', 'rest idle']);
  });

  testWidgets('a hand that stays pets it, on the tail it does not, and it goes '
      'back to its pose', (tester) async {
    await _show(tester, const MascotView(pose: MascotPose.asleep, size: 200));
    await tester.pump(const Duration(seconds: 1));
    final hand = await tester.startGesture(_head);
    await tester.pump(const Duration(milliseconds: 600));
    expect(await _stops(tester, 3), ['drowsy calm', 'petted calm']);
    await hand.up();
    expect(await _stops(tester, 3), ['petted calm', 'asleep asleep']);

    await _show(tester, const MascotView(size: 200));
    await _stops(tester, 4);
    final swing = _player(tester).swingOf('tail');
    final tail = await tester.startGesture(_at(170, 135));
    var furthest = 0.0;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      for (final angle in swing.angles) {
        furthest = math.max(furthest, angle.abs());
      }
    }
    // By itself it sways 11 degrees.
    expect(furthest, greaterThan(15));
    expect(await _stops(tester, 1), ['rest idle']);
    await tail.up();
  });

  testWidgets('in a scroll view, a stroke on the cat pets it and one beside '
      'it scrolls', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(),
        child: AppTheme(
          colors: AppColors.light,
          density: Density.pointer,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SingleChildScrollView(
              controller: scroll,
              child: const Padding(
                padding: EdgeInsets.fromLTRB(100, 100, 100, 900),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: MascotView(size: 200),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await _stops(tester, 1);
    // Up, sideways, on the tail, and down from the gap between the ears.
    for (final (from, by) in [
      (_head, const Offset(0, -8)),
      (_head, const Offset(8, 0)),
      (_at(170, 135), const Offset(0, -8)),
      (_at(100, 24), const Offset(0, 8)),
    ]) {
      final hand = await tester.startGesture(from);
      for (var i = 0; i < 6; i++) {
        await hand.moveBy(by);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(await _stops(tester, 1), contains('petted calm'), reason: '$by');
      expect(scroll.offset, 0);
      await hand.up();
      expect(await _stops(tester, 3), ['petted calm', 'rest idle']);
    }
    final beside = await tester.startGesture(_at(4, 4));
    for (var i = 0; i < 6; i++) {
      await beside.moveBy(const Offset(0, -8));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(scroll.offset, greaterThan(0));
    expect(_does(tester).state, 'rest');
    await beside.up();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a tap, the trick and joy get an answer while it sits, then it '
      'lies down again', (tester) async {
    final controller = MascotController();
    var taps = 0;
    await _show(
      tester,
      MascotView(
        pose: MascotPose.asleep,
        size: 200,
        controller: controller,
        onTap: () => taps++,
        semanticLabel: 'Bubbles',
      ),
    );
    for (final ask in [
      () => tester.tapAt(_head),
      () async => controller.trick(),
      () async => controller.happy(),
    ]) {
      await ask();
      await tester.pump();
      var played = false;
      final stops = <String>{};
      for (var i = 0; i < 400; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        final (:state, :loop) = _does(tester);
        stops.add(state!);
        played |= _player(tester).playing;
        if (_player(tester).playing) expect(loop, 'idle');
      }
      expect(played, isTrue);
      expect(stops, {'drowsy', 'rest', 'asleep'});
      expect(_does(tester).state, 'asleep');
    }
    expect(taps, 1);

    // Beside the cat there is nothing to tap.
    await tester.tapAt(_at(4, 4));
    await tester.pump(const Duration(milliseconds: 100));
    expect(taps, 1);
  });

  testWidgets('its eyes follow the mouse while they are open', (tester) async {
    Future<void> show(MascotPose pose) =>
        _show(tester, MascotView(pose: pose, size: 200, followPointer: true));
    await show(MascotPose.sitting);
    await tester.pump(const Duration(seconds: 1));
    final rest = _eyes(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(_at(500, 84));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(_eyes(tester) - rest, closeTo(2.4, .3));
    await show(MascotPose.asleep);
    await tester.pump(const Duration(seconds: 3));
    final shut = _eyes(tester);
    await mouse.moveTo(_at(-300, 84));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(_eyes(tester), closeTo(shut, .3));
  });

  testWidgets('a named one says who it is, whichever the theme picks', (
    tester,
  ) async {
    for (final onTap in [null, () {}]) {
      for (final mascot in Mascot.values) {
        await _show(
          tester,
          MascotView(size: 200, named: true, onTap: onTap),
          dark: mascot == Mascot.baron,
        );
        expect(find.bySemanticsLabel(mascot.label), findsOneWidget);
      }
    }
  });

  testWidgets('with less motion it is there at once and still', (tester) async {
    final controller = MascotController();
    Future<void> show(MascotPose pose, {bool dark = false}) => _show(
      tester,
      MascotView(pose: pose, size: 200, controller: controller),
      reduced: true,
      dark: dark,
    );
    await show(MascotPose.asleep);
    final bubbles = _player(tester).art;
    await show(MascotPose.walking);
    expect(_does(tester), (state: 'stand', loop: 'walk'));
    controller.trick();
    await tester.tapAt(_head);
    await tester.pumpAndSettle();
    expect(_does(tester).state, 'stand');
    expect(tester.binding.hasScheduledFrame, isFalse);

    // The dark theme has the other cat.
    await show(MascotPose.walking, dark: true);
    await tester.pumpAndSettle();
    expect(_player(tester).art, isNot(same(bubbles)));
  });

  testWidgets('left to itself it walks where it has room, sleeps when it is '
      'quiet, and wakes for a mouse', (tester) async {
    await _show(
      tester,
      MascotView(
        size: 200,
        day: MascotDay(room: (place) => place.left + 200),
        semanticLabel: 'Bubbles',
      ),
    );
    double at() => tester.getTopLeft(find.byType(MotionArtView)).dx - 100;

    // 300 free, 67 of them for its tail: 60 to 100% of what is left.
    await _stops(tester, 11);
    expect(at(), 0);
    final stops = await _stops(tester, 18);
    expect(at(), inInclusiveRange(-235, -139));
    expect(stops, contains('stand walk'));
    expect(await _stops(tester, 45), contains('drowsy calm'));
    expect(_does(tester).state, 'asleep');

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(790, 590));
    await tester.pump();
    expect(await _stops(tester, 2), ['asleep asleep']);
    await mouse.moveTo(_head + Offset(at(), 0));
    expect(await _stops(tester, 4), contains('rest idle'));

    // A hand on it stops a walk.
    final controller = MascotController();
    await _show(tester, MascotView(size: 200, controller: controller));
    final arrived = controller.walkTo(300);
    await _stops(tester, 3);
    final stopped = at();
    await tester.tapAt(_head + Offset(stopped, 0));
    await _stops(tester, 5);
    expect(await arrived, isFalse);
    expect(at() - stopped, inInclusiveRange(0, 40));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('drowsy when the app was put by, it still falls asleep', (
    tester,
  ) async {
    await _show(
      tester,
      const MascotView(
        size: 200,
        day: MascotDay(quiet: Duration(seconds: 2), doze: Duration(seconds: 5)),
        semanticLabel: 'Bubbles',
      ),
    );
    await _stops(tester, 3);
    expect(_does(tester).state, 'drowsy');
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await _stops(tester, 8);
    expect(_does(tester).state, 'asleep');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a mascot that sits on the edge of a card is touched above it '
      'too', (tester) async {
    Future<int> tapsOf(Widget Function(Stack stack) around) async {
      var taps = 0;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(),
          child: AppTheme(
            colors: AppColors.light,
            density: Density.pointer,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Column(
                children: [
                  const SizedBox(height: 200),
                  around(
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        const SizedBox(width: 400, height: 100),
                        Positioned(
                          top: -190,
                          child: MascotView(
                            size: 200,
                            semanticLabel: 'Bubbles',
                            onTap: () => taps++,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tapAt(
        tester.getTopLeft(find.byType(MotionArtView)) + const Offset(100, 100),
      );
      await tester.pump(const Duration(seconds: 1));
      return taps;
    }

    // Flutter stops a press at the edge of a Stack.
    expect(await tapsOf((stack) => stack), 0);
    expect(await tapsOf((stack) => Overhang(child: stack)), 1);
    await tester.pumpWidget(const SizedBox());
  });
}
