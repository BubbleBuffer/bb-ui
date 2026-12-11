// Tooling code, not UI: the token-scale lint does not apply.
// ignore_for_file: bb_lints/no_magic_numbers

import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

/// PNG of the app view rendered from the layer tree (no OS screen grab), at
/// device-pixel resolution times [scale]; [rect] (logical) crops to one node.
Future<Uint8List> screenshot({Rect? rect, double scale = 1}) async {
  final view = RendererBinding.instance.renderViews.first;
  final layer = view.debugLayer;
  if (layer is! OffsetLayer) {
    throw StateError('the view has not painted yet');
  }
  final dpr = view.flutterView.devicePixelRatio;
  final bounds = rect == null
      ? view.paintBounds
      : Rect.fromLTWH(
          rect.left * dpr,
          rect.top * dpr,
          rect.width * dpr,
          rect.height * dpr,
        ).intersect(view.paintBounds);
  final image = await layer.toImage(bounds, pixelRatio: scale);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

/// Framework errors, prints and frame timings since the last read.
class Recorder {
  final _lines = Queue<String>();
  final _frames = <FrameTiming>[];
  static const _max = 500;

  void add(String kind, String text) {
    _lines.add('[$kind] $text');
    while (_lines.length > _max) {
      _lines.removeFirst();
    }
  }

  List<String> drain() {
    final out = _lines.toList();
    _lines.clear();
    return out;
  }

  void onTimings(List<FrameTiming> t) {
    _frames.addAll(t);
    if (_frames.length > 2000) _frames.removeRange(0, _frames.length - 2000);
  }

  Map<String, Object?> drainStats() {
    final f = List<FrameTiming>.of(_frames);
    _frames.clear();
    if (f.isEmpty) return {'frames': 0};
    double avg(Duration Function(FrameTiming) g) =>
        f.map((e) => g(e).inMicroseconds).reduce((a, b) => a + b) /
        f.length /
        1000;
    return {
      'frames': f.length,
      'avgBuildMs': double.parse(
        avg((e) => e.buildDuration).toStringAsFixed(2),
      ),
      'avgRasterMs': double.parse(
        avg((e) => e.rasterDuration).toStringAsFixed(2),
      ),
      'maxTotalMs': f
          .map((e) => e.totalSpan.inMicroseconds / 1000)
          .reduce((a, b) => a > b ? a : b)
          .toStringAsFixed(2),
    };
  }
}

/// True when no frame is scheduled and no animation ticker is running.
bool isIdle() {
  final s = SchedulerBinding.instance;
  return !s.hasScheduledFrame && s.transientCallbackCount == 0;
}

/// Waits until [isIdle] holds on [stable] consecutive checks (default 3
/// checks, 20 ms apart), or [timeout]. Returns whether idle was reached.
Future<bool> waitIdle(Duration timeout, {int stable = 3}) async {
  final end = DateTime.now().add(timeout);
  var n = 0;
  while (DateTime.now().isBefore(end)) {
    n = isIdle() ? n + 1 : 0;
    if (n >= stable) return true;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  return false;
}
