// TEMPORARY: measures, is not merged.
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:bb_mascots/bb_mascots.dart';
import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('frame time', (tester) async {
    final bell = MotionArt.fromJson(
      jsonDecode(File('../../parity/icons/bell.json').readAsStringSync())
          as Map<String, Object?>,
    );
    final ring = MotionArtController();
    Widget app(Widget child) => MediaQuery(
      data: const MediaQueryData(),
      child: AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: child),
        ),
      ),
    );
    Future<void> measure(String name, Future<void> Function(int) start) async {
      for (final warm in [true, false]) {
        final frames = <double>[];
        final paints = <double>[];
        for (var round = 0; round < (warm ? 6 : 12); round++) {
          await start(round);
          await tester.pump();
          for (var i = 0; i < 40; i++) {
            final watch = Stopwatch()..start();
            await tester.pump(const Duration(milliseconds: 16));
            frames.add(watch.elapsedMicroseconds / 1000);
            final painter = tester
                .widgetList<CustomPaint>(find.byType(CustomPaint))
                .map((p) => p.painter)
                .nonNulls
                .single;
            final paint = Stopwatch()..start();
            final recorder = PictureRecorder();
            painter.paint(Canvas(recorder), const Size(200, 200));
            recorder.endRecording().dispose();
            paints.add(paint.elapsedMicroseconds / 1000);
          }
        }
        if (warm) continue;
        frames.sort();
        paints.sort();
        String say(List<double> t) =>
            'median ${t[t.length ~/ 2]} p95 ${t[t.length * 95 ~/ 100]} worst ${t.last}';
        // ignore: avoid_print
        print(
          'FRAME $name: frame ${say(frames)} | paint ${say(paints)} ms, '
          '${frames.length} frames, ${Platform.numberOfProcessors} cores, '
          '${Platform.version}',
        );
      }
    }

    await measure('icon', (_) async {
      await tester.pumpWidget(
        app(MotionArtView(art: bell, controller: ring, height: 24)),
      );
      ring.play('ring');
    });
    for (final mascot in Mascot.values) {
      await measure(mascot.name, (round) async {
        await tester.pumpWidget(
          app(
            MascotView(
              mascot: mascot,
              size: 160,
              pose: const [
                MascotPose.asleep,
                MascotPose.standing,
                MascotPose.sitting,
              ][round % 3],
            ),
          ),
        );
      });
    }
  });
}
