// An artwork with a view box, colours, easings and a loop of its own.

import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/motion.dart';
import 'package:bb_ui/motion/motion_art.dart' show MotionPainter;
import 'package:bb_ui/motion/motion_json.dart';
import 'package:bb_ui/motion/motion_player.dart';
import 'package:bb_ui/motion/path_data.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'motion_samples.dart';

final _json = parityJson('motion/lantern.json');
final _lantern = MotionArt.fromJson(_json);
final _tasselJson = parityJson('motion/lantern-tassel.json');
final _tassel = MotionArt.fromJson(_tasselJson);
final _foldJson = parityJson('motion/lantern-fold.json');

/// [json] with [value] at [path].
Map<String, Object?> _changed(
  Map<String, Object?> json,
  List<Object> path,
  Object? value,
) {
  final copy = jsonDecode(jsonEncode(json)) as Map<String, Object?>;
  dynamic at = copy;
  for (final step in path.take(path.length - 1)) {
    // ignore: avoid_dynamic_calls
    at = at[step];
  }
  // ignore: avoid_dynamic_calls
  at[path.last] = value;
  return copy;
}

Future<void> _show(
  WidgetTester tester,
  Widget child, {
  bool reduced = false,
  bool ticking = true,
}) => tester.pumpWidget(
  MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: TickerMode(
          enabled: ticking,
          child: Center(child: child),
        ),
      ),
    ),
  ),
);

MotionPlayer _player(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint, skipOffstage: false))
    .map((p) => p.painter)
    .whereType<MotionPainter>()
    .single
    .player;

double _sway(WidgetTester tester) => _player(tester).poses.first.rotate;

/// Lets a loop see that it is out of sight and a stopped ticker have its last
/// frame, then says whether more come.
Future<bool> _ticks(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 20));
  return tester.binding.hasScheduledFrame;
}

/// The colours of what is under the key `shot`, at three pixels a unit, by the
/// place in a view box that starts at [origin].
Future<Color Function(double x, double y)> _colors(
  WidgetTester tester,
  Offset origin,
) async {
  final box = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('shot')),
  );
  final data = (await tester.runAsync(() async {
    final image = await box.toImage();
    return image.toByteData(format: ui.ImageByteFormat.rawRgba);
  }))!;
  final width = box.size.width.round();
  return (x, y) {
    final column = ((x - origin.dx) * 3).round();
    final row = ((y - origin.dy) * 3).round();
    final rgba = data.getUint32((row * width + column) * 4);
    return Color(rgba >> 8 | (rgba & 0xFF) << 24);
  };
}

void main() {
  testWidgets('it moves as the shared samples say, a loop, a state and an '
      'action together too', (tester) async {
    final art = motionFromJson(_json);
    await expectSamples(tester, art, 'motion/lantern.samples.json');
    await expectSamples(tester, art, 'motion/lantern.together.samples.json');
  });

  testWidgets('outlines, orders, edges and transitions move as the shared '
      'samples say', (tester) async {
    await expectSamples(
      tester,
      motionFromJson(_foldJson),
      'motion/lantern-fold.samples.json',
    );
  });

  testWidgets('chains swing as the shared samples say, poked and driven by a '
      'loop', (tester) async {
    await expectChainSamples(
      tester,
      motionFromJson(_tasselJson),
      'motion/lantern-tassel.samples.json',
    );
  });

  testWidgets('a poke rings out and the frames stop; with less motion it does '
      'nothing', (tester) async {
    final controller = MotionArtController();
    Future<void> show({required bool reduced}) => _show(
      tester,
      MotionArtView(art: _tassel, controller: controller),
      reduced: reduced,
    );
    await show(reduced: true);
    controller.poke('hang', 30, 60);
    expect(await _ticks(tester), isFalse);

    await show(reduced: false);
    final swing = _player(tester).swingOf('hang');
    controller.poke('hang', 30, 60);
    expect(await _ticks(tester), isTrue);
    expect(swing.angles.last, isNot(0));
    for (var i = 0; i < 500 && tester.binding.hasScheduledFrame; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(await _ticks(tester), isFalse);
    expect(swing.angles, everyElement(0));
    expect(() => controller.poke('gone', 0, 0), throwsFlutterError);
  });

  testWidgets('a touch finds the part where its chain has bent it, and leaves '
      'the tap to others', (tester) async {
    final controller = MotionArtController();
    final touches = <MotionArtTouch>[];
    var taps = 0;
    // 40 by 80 units, mirrored, two pixels each, with room at the sides.
    await _show(
      tester,
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => taps++,
        child: Transform.flip(
          flipX: true,
          child: MotionArtView(
            art: _tassel,
            controller: controller,
            onTouch: touches.add,
            width: 200,
            height: 160,
          ),
        ),
      ),
    );
    final middle = tester.getCenter(find.byType(MotionArtView));
    Future<MotionArtTouch> touch(Offset at) async {
      final off = (at - const Offset(20, 40)) * 2;
      await tester.tapAt(middle + Offset(-off.dx, off.dy));
      expect((touches.last.position - at).distance, lessThan(.001));
      return touches.last;
    }

    const tip = Offset(21, 71);
    expect((await touch(tip)).chain, 'hang');
    expect((await touch(const Offset(20, 20))).part, 'glass');
    expect((await touch(const Offset(20, 20))).chain, isNull);
    expect((await touch(const Offset(-20, 40))).part, isNull);

    controller.poke('hang', 30, 60);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump(const Duration(milliseconds: 40));
    expect((await touch(tip)).part, isNull, reason: 'it swung away');
    final points = _player(tester)
        .swingOf('hang')
        .pointsOf(motionFromJson(_tasselJson).parts['tassel']!.d);
    final inside =
        points.reduce((sum, point) => sum + point) / points.length.toDouble();
    expect((await touch(inside)).part, 'tassel');
    expect(taps, touches.length);
    await tester.pumpAndSettle();
  });

  testWidgets('state, loop and controller reach the drawing', (tester) async {
    final controller = MotionArtController();
    Future<void> show({String? state, String? loop}) => _show(
      tester,
      MotionArtView(
        art: _lantern,
        state: state,
        loop: loop,
        controller: controller,
      ),
    );
    await show();
    expect(_player(tester).poses[2].opacity, 0, reason: 'off to begin with');
    controller.play('flare');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(_player(tester).poses[1].rotate, closeTo(4, .01));
    await show(state: 'lit', loop: 'sway');
    await tester.pump();
    await tester.pump(const Duration(seconds: 9));
    expect(_player(tester).poses[2].opacity, greaterThan(.7));
    expect(await _ticks(tester), isTrue);

    await show(state: 'lit');
    await tester.pump(const Duration(milliseconds: 300));
    expect(_sway(tester), 0);
    expect(await _ticks(tester), isFalse);

    await show(state: 'gone');
    expect('${tester.takeException()}', contains('no state "gone"'));
    await tester.pumpWidget(const SizedBox());
    expect(() => controller.play('gone'), returnsNormally, reason: 'no view');
    await show();
    expect(() => controller.play('gone'), throwsFlutterError);
  });

  testWidgets('a shifted part goes there softly and leaves its edge; with less '
      'motion it stays', (tester) async {
    final controller = MotionArtController();
    final fold = MotionArt.fromJson(_foldJson);
    Future<void> show({required bool reduced}) => _show(
      tester,
      MotionArtView(art: fold, state: 'boxed', controller: controller),
      reduced: reduced,
    );
    // The glass says where its edge is.
    Offset glass() {
      final pose = _player(tester).poses[3];
      return Offset(pose.x, pose.y);
    }

    await show(reduced: false);
    final rest = glass();
    final edges = _player(tester).cuts;
    controller.shift(['glass'], 10, -5);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect((glass() - rest).dx, inExclusiveRange(1, 9));
    await tester.pumpAndSettle();
    expect((glass() - rest - const Offset(10, -5)).distance, lessThan(.01));
    expect(_player(tester).cuts, edges);

    await show(reduced: true);
    expect(glass(), rest);
    controller.shift(['glass'], 10, -5);
    expect(await _ticks(tester), isFalse);
    expect(glass(), rest);
  });

  testWidgets('less motion stops everything and switches at once', (
    tester,
  ) async {
    final controller = MotionArtController();
    Future<void> show(String state, {required bool reduced}) => _show(
      tester,
      MotionArtView(
        art: _lantern,
        state: state,
        loop: 'sway',
        controller: controller,
      ),
      reduced: reduced,
    );
    await show('off', reduced: false);
    controller.play('flare');
    expect(await _ticks(tester), isTrue);
    await show('off', reduced: true);
    expect(await _ticks(tester), isFalse);
    expect(_sway(tester), 0);

    await show('lit', reduced: true);
    controller.play('flare');
    expect(_player(tester).poses[2].opacity, 1);
    expect(await _ticks(tester), isFalse);

    await show('lit', reduced: false);
    expect(await _ticks(tester), isTrue);
  });

  testWidgets('a loop rests out of sight and goes on from there', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Future<void> show({bool ticking = true, double above = 0}) => _show(
      tester,
      ticking: ticking,
      SizedBox.square(
        dimension: 200,
        child: SingleChildScrollView(
          controller: scroll,
          child: Column(
            children: [
              SizedBox(height: above),
              MotionArtView(art: _lantern, loop: 'sway'),
              const SizedBox(height: 1000),
            ],
          ),
        ),
      ),
    );
    await show();
    expect(await _ticks(tester), isTrue);

    // Scrolled away. Its box is still built and laid out.
    scroll.jumpTo(300);
    expect(await _ticks(tester), isFalse);
    final rested = _sway(tester);
    scroll.jumpTo(0);
    await tester.pump();
    await tester.pump();
    expect(_sway(tester), closeTo(rested, .5));
    expect(await _ticks(tester), isTrue);

    // Pushed out by what is above it, and back, without a scroll.
    await show(above: 500);
    expect(await _ticks(tester), isFalse);
    await show();
    expect(await _ticks(tester), isTrue);

    // On a page that is covered.
    await show(ticking: false);
    expect(await _ticks(tester), isFalse);
    await show();
    expect(await _ticks(tester), isTrue);
  });

  testWidgets('a loop draws only the frames in which a part is seen to move', (
    tester,
  ) async {
    // Still for three seconds, a hop, and three seconds of creeping a tenth of
    // a unit.
    final art = MotionArt.fromJson(
      _changed(
        _json,
        ['loops', 'sway'],
        {
          'duration': 8,
          'parts': {
            'handle': [
              {'t': 0},
              {'t': .5},
              {'t': .52, 'x': 10},
              {'t': .54},
              {'t': 1, 'x': .1},
            ],
          },
        },
      ),
    );
    await _show(tester, MotionArtView(art: art, loop: 'sway'));
    var drawn = 0;
    _player(tester).addListener(() => drawn++);
    Future<int> during(int frames) async {
      drawn = 0;
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      return drawn;
    }

    // The loop fades in.
    await during(20);
    expect(await during(200), 0);
    // From 3.5 to 4.5 seconds. The hop takes twenty frames and is small on the
    // screen, so every second one is drawn.
    expect(await during(62), inInclusiveRange(7, 12));
    expect(await during(180), 0);
  });

  testWidgets(
    'a loop that swings fast keeps the full rate where it turns around',
    (tester) async {
      final art = MotionArt.fromJson(
        _changed(
          _json,
          ['loops', 'sway'],
          {
            'duration': .5,
            'parts': {
              'handle': [
                {'t': 0},
                {'t': .5, 'x': 400},
                {'t': 1},
              ],
            },
          },
        ),
      );
      await _show(tester, MotionArtView(art: art, loop: 'sway'));
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      var kept = 0, longest = 0;
      _player(tester).addListener(() => kept = -1);
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        longest = math.max(longest, ++kept);
      }
      // At the turn itself two frames can be the same picture.
      expect(longest, lessThan(2));
    },
  );

  testWidgets('a loop in a lazy list and under another page rests too', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final navigator = GlobalKey<NavigatorState>();
    PageRoute<void> page(Widget child) => PageRouteBuilder(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => child,
    );
    await _show(
      tester,
      Navigator(
        key: navigator,
        onGenerateRoute: (_) => page(
          ListView(
            controller: scroll,
            // Keeps the row built when it is just out of sight. Its loop drives a
            // chain, which has to rest too.
            children: [
              MotionArtView(art: _tassel, loop: 'wind', height: 60),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      ),
    );
    expect(await _ticks(tester), isTrue);
    scroll.jumpTo(80);
    expect(await _ticks(tester), isFalse);
    scroll.jumpTo(20);
    expect(await _ticks(tester), isTrue);

    navigator.currentState!.push(page(const SizedBox.expand()));
    await tester.pump();
    expect(await _ticks(tester), isFalse);
    navigator.currentState!.pop();
    await tester.pump();
    expect(await _ticks(tester), isTrue);
  });

  testWidgets('it paints its own colours, with the view box on its size', (
    tester,
  ) async {
    const ink = Color(0xFF112233);
    const accent = Color(0xFF00AA55);
    await _show(
      tester,
      RepaintBoundary(
        key: const ValueKey('shot'),
        child: ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: MotionArtView(
            art: _lantern,
            state: 'lit',
            width: 120,
            ink: ink,
            accent: accent,
          ),
        ),
      ),
    );
    // 40 by 60 units, three pixels each.
    expect(tester.getSize(find.byType(MotionArtView)), const Size(120, 180));
    final at = await _colors(tester, const Offset(-10, -20));

    expect(at(-9, -19), const Color(0xFFFFFFFF));
    expect(at(10, -4), const Color(0xFFFFE9B8), reason: 'the fill of glass');
    expect(at(10, -6.8), const Color(0xFF5B6B7A), reason: 'and its line');
    expect(at(10, 14), const Color(0xFFE8743B));
    expect(at(10, -16), ink);
    expect(at(10, 30), accent);
  });

  testWidgets('a clip and an edge cut what is painted, and a touch takes the '
      'order and passes over what is clipped or cut off', (tester) async {
    // The edge runs through the cap, which is half behind it.
    final fold = MotionArt.fromJson(
      _changed(_foldJson, ['edges', 0, 'y'], 101),
    );
    const ink = Color(0xFF112233);
    const none = Color(0xFFFFFFFF);
    final touched = <String?>[];
    Future<Color Function(double x, double y)> show(String state) async {
      await _show(
        tester,
        RepaintBoundary(
          key: const ValueKey('shot'),
          child: ColoredBox(
            color: none,
            child: MotionArtView(
              art: fold,
              state: state,
              width: 300,
              ink: ink,
              onTouch: (touch) => touched.add(touch.part),
            ),
          ),
        ),
        reduced: true,
      );
      return _colors(tester, Offset.zero);
    }

    Future<void> touch(double x, double y) => tester.tapAt(
      tester.getTopLeft(find.byType(MotionArtView)) + Offset(x, y) * 3,
    );

    final left = await show('left');
    expect(left(58, 58), const Color(0xFFFFB347), reason: 'the glow');
    expect(left(64.9, 58), none, reason: 'it ends at the glass');
    await touch(58, 58);

    await show('right');
    await touch(66, 52);
    expect(touched, ['glass', 'glass'], reason: 'the door is behind it');

    final boxed = await show('boxed');
    expect(boxed(50, 100), ink);
    expect(boxed(50, 102), none);
    touched.clear();
    await touch(50, 100);
    await touch(50, 102);
    expect(touched, ['cap', null], reason: 'the edge hides the rest');
  });

  testWidgets('only a label makes it known to a screen reader', (tester) async {
    await _show(tester, MotionArtView(art: _lantern));
    expect(find.bySemanticsLabel('A lantern'), findsNothing);
    await _show(
      tester,
      MotionArtView(art: _lantern, semanticLabel: 'A lantern'),
    );
    expect(
      tester.getSemantics(find.byType(MotionArtView)),
      matchesSemantics(label: 'A lantern', isImage: true),
    );
  });

  test('an artwork is read in steps and the last one gives it', () {
    final read = MotionArt.reading(_json).toList();
    // A step for each part at least, so that a page can let others in between.
    expect(read.length, greaterThan(_lantern.data.parts.length));
    expect(read.take(read.length - 1), everyElement(isNull));
    expect(read.last!.data.parts.keys, _lantern.data.parts.keys);
  });

  test('a faulty file names its field', () {
    for (final (json, path, value, message)
        in <(Map<String, Object?>, List<Object>, Object?, String)>[
          (_json, ['version'], 2, 'version: must be 1'),
          (
            _json,
            ['viewBox', 2],
            0,
            'viewBox: must be x, y, a width and a height above 0',
          ),
          (_json, ['parts', 1, 'strokeWidth'], null, 'parts[1].strokeWidth: '),
          (_json, ['parts', 1, 'fill'], 'red', 'parts[1].fill: '),
          (
            _json,
            ['parts', 2, 'd'],
            'M10 4 6',
            'parts[2].d: is not SVG path data',
          ),
          (_json, ['parts', 3, 'id'], 'glass', 'parts[3].id: is there twice'),
          (
            _json,
            ['states', 'off', 'set', 'flame', 'opacity'],
            2,
            'states.off.set.flame',
          ),
          (
            _json,
            ['states', 'off', 'set', 'wick'],
            {},
            'states.off.set.wick: no part',
          ),
          (_json, ['initial'], 'dim', 'initial: no state is called "dim"'),
          (
            _json,
            ['actions', 'flare', 'parts', 'glass', 1, 't'],
            0,
            'actions.flare.parts.glass[1].t: ',
          ),
          (
            _json,
            ['loops', 'sway', 'parts', 'flame', 0, 'easing'],
            'bouncy',
            'loops.sway.parts.flame[0].easing: must be linear, ease-in',
          ),
          (
            _json,
            ['loops', 'sway', 'duration'],
            '1 s',
            'loops.sway.duration: ',
          ),
          (
            _tasselJson,
            ['chains', 0, 'parts', 0],
            'wick',
            'chains[0].parts[0]: no',
          ),
          (_tasselJson, ['chains', 0, 'joints'], 1.5, 'chains[0].joints: '),
          (_tasselJson, ['chains', 0, 'ratio'], 2, 'chains[0].ratio: '),
          (
            _tasselJson,
            ['chains', 0, 'line'],
            [],
            'chains[0].line: must have 31',
          ),
          (
            _tasselJson,
            ['parts', 1, 'd'],
            'M0 0h4',
            'parts[1].d: may only have M',
          ),
          (
            _tasselJson,
            ['loops', 'wind', 'chains', 'hang', 1, 'bend'],
            'left',
            'loops.wind.chains.hang[1].bend: ',
          ),
          (
            _foldJson,
            ['outlines', 'glass', 'shapes', 'left'],
            [0, 0, 1, 1],
            'outlines.glass.shapes.left: must have as many points',
          ),
          (_foldJson, ['parts', 0, 'd'], 'M0 0L1 1', 'parts[0]: needs either'),
          (_foldJson, ['parts', 1, 'span'], [2, 4], 'parts[1].span: must be'),
          (
            _foldJson,
            ['parts', 4, 'clip', 1],
            'ribbon',
            'parts[4].clip[1]: needs closed outlines',
          ),
          (
            _foldJson,
            ['orders', 'left', 0],
            'hook',
            'orders.left: must have every part once',
          ),
          (
            _foldJson,
            ['states', 'left', 'set', 'cap'],
            'feet',
            'states.left.set.cap: no entry above',
          ),
          (
            _foldJson,
            ['states', 'left', 'shape', 0],
            'round',
            'states.left.shape[0]: no outline has this shape',
          ),
          (
            _foldJson,
            ['states', 'left', 'paint', 'glass', 'fill'],
            'ink',
            'states.left.paint.glass.fill: must be a colour',
          ),
          (
            _foldJson,
            ['transitions', 5, 'outlines', 'glass', 0, 'shape'],
            'tuck',
            'transitions[5].outlines.glass: glass has no shape tuck',
          ),
          (
            _foldJson,
            ['transitions', 5, 'parts', 'hook', 1, 'settled'],
            true,
            'transitions[5].parts.hook[1].settled: the last stop',
          ),
          (_foldJson, ['lead'], null, 'transitions[0].through'),
        ]) {
      expect(
        () => MotionArt.fromJson(_changed(json, path, value)),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            startsWith(message),
          ),
        ),
      );
    }
  });

  test('path data may use every command, absolute and relative', () {
    void same(String d, String plain) {
      final a = pathOf(d).computeMetrics().toList();
      final b = pathOf(plain).computeMetrics().toList();
      expect(a.length, b.length, reason: d);
      for (final (i, metric) in a.indexed) {
        expect(metric.length, closeTo(b[i].length, .01), reason: d);
        for (final share in [0, .3, .7]) {
          final at = metric.length * share;
          final (p, q) = (
            metric.getTangentForOffset(at)!.position,
            b[i].getTangentForOffset(at)!.position,
          );
          expect((p - q).distance, lessThan(.02), reason: '$d at $share');
        }
      }
    }

    same('m2,2h8v8l-2-2z m1 1 3 0', 'M2 2L10 2L10 10L8 8Z M3 3L6 3');
    same('M0 0c1 2 3 4 5 4s4-2 5-4', 'M0 0C1 2 3 4 5 4C7 4 9 2 10 0');
    same('M0 0q3 6 6 0t6 0', 'M0 0Q3 6 6 0Q9 -6 12 0');
    same('M0 5a5 5 0 0110 0', 'M0 5A5,5,0,0,1,10,5');
    expect(
      pathOf('M0 5a5 5 0 0110 0').getBounds().top,
      closeTo(0, .01),
      reason: 'clockwise, over the top',
    );
  });
}
