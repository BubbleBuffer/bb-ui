// An artwork with a view box, colours, easings and a loop of its own.

import 'dart:convert';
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

/// Lets a stopped ticker have its last frame, then says whether more come.
Future<bool> _ticks(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 20));
  await tester.pump(const Duration(milliseconds: 20));
  return tester.binding.hasScheduledFrame;
}

void main() {
  testWidgets('it moves as the shared samples say, a loop, a state and an '
      'action together too', (tester) async {
    final art = motionFromJson(_json);
    await expectSamples(tester, art, 'motion/lantern.samples.json');
    await expectSamples(tester, art, 'motion/lantern.together.samples.json');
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
    expect(_sway(tester), 0);
    expect(await _ticks(tester), isFalse);

    await show(state: 'gone');
    expect('${tester.takeException()}', contains('no state "gone"'));
    await tester.pumpWidget(const SizedBox());
    expect(() => controller.play('gone'), returnsNormally, reason: 'no view');
    await show();
    expect(() => controller.play('gone'), throwsFlutterError);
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
            // Keeps the row built when it is just out of sight.
            children: [
              MotionArtView(art: _lantern, loop: 'sway', height: 60),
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
    final box = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('shot')),
    );
    final data = (await tester.runAsync(() async {
      final image = await box.toImage();
      return image.toByteData(format: ui.ImageByteFormat.rawRgba);
    }))!;
    Color at(double x, double y) {
      final column = ((x + 10) * 3).round();
      final row = ((y + 20) * 3).round();
      final rgba = data.getUint32((row * 120 + column) * 4);
      return Color(rgba >> 8 | (rgba & 0xFF) << 24);
    }

    expect(at(-9, -19), const Color(0xFFFFFFFF));
    expect(at(10, -4), const Color(0xFFFFE9B8), reason: 'the fill of glass');
    expect(at(10, -6.8), const Color(0xFF5B6B7A), reason: 'and its line');
    expect(at(10, 14), const Color(0xFFE8743B));
    expect(at(10, -16), ink);
    expect(at(10, 30), accent);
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

  test('a faulty file names its field', () {
    for (final (path, value, message) in <(List<Object>, Object?, String)>[
      (['version'], 2, 'version: must be 1'),
      (
        ['viewBox', 2],
        0,
        'viewBox: must be x, y, a width and a height above 0',
      ),
      (['parts', 1, 'strokeWidth'], null, 'parts[1].strokeWidth: '),
      (['parts', 1, 'fill'], 'red', 'parts[1].fill: '),
      (['parts', 2, 'd'], 'M10 4 6', 'parts[2].d: is not SVG path data'),
      (['parts', 3, 'id'], 'glass', 'parts[3].id: is there twice'),
      (['states', 'off', 'set', 'flame', 'opacity'], 2, 'states.off.set.flame'),
      (['states', 'off', 'set', 'wick'], {}, 'states.off.set.wick: no part'),
      (['initial'], 'dim', 'initial: no state is called "dim"'),
      (
        ['actions', 'flare', 'parts', 'glass', 1, 't'],
        0,
        'actions.flare.parts.glass[1].t: ',
      ),
      (
        ['loops', 'sway', 'parts', 'flame', 0, 'easing'],
        'bouncy',
        'loops.sway.parts.flame[0].easing: must be linear, ease-in',
      ),
      (['loops', 'sway', 'duration'], '1 s', 'loops.sway.duration: '),
    ]) {
      final json = jsonDecode(jsonEncode(_json)) as Map<String, Object?>;
      dynamic at = json;
      for (final step in path.take(path.length - 1)) {
        // ignore: avoid_dynamic_calls
        at = at[step];
      }
      // ignore: avoid_dynamic_calls
      at[path.last] = value;
      expect(
        () => MotionArt.fromJson(json),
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
