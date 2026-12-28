// Resizes one mounted page the way a window edge is dragged, and reports what
// breaks or gets lost on the way.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _widest = 1600.0, _narrowest = 320.0, _step = 20.0, _height = 900.0;
const _heights = [640.0, 480.0];
const _heightWidths = [_widest, 1000.0, 600.0, 360.0];
// A window, not a part of the design.
// ignore: bb_lints/tokens_only
const _usableFrom = Size(360, 480);
const _frame = Duration(milliseconds: 16);
const _motion = Duration(milliseconds: 500);

/// One thing that went wrong while a page was resized.
class ResizeProblem {
  const ResizeProblem(this.size, this.what, {this.widget});

  /// The first window size it was seen at.
  final Size size;

  /// What went wrong: the first line of the error, or what was lost.
  final String what;

  /// The widget an error names, with its file and line.
  final String? widget;

  @override
  String toString() =>
      '${_name(size)}: $what${widget == null ? '' : '\n    $widget'}';
}

String _name(Size size) =>
    '${size.width.toStringAsFixed(0)}x${size.height.toStringAsFixed(0)}';

/// Fails when the page that is mounted now does not survive being resized;
/// takes what [findResizeProblems] takes and lists all it finds.
Future<void> expectSurvivesResize(
  WidgetTester tester, {
  double widest = _widest,
  double narrowest = _narrowest,
  double step = _step,
  double height = _height,
  List<double> heights = _heights,
  List<double> heightWidths = _heightWidths,
  Size usableFrom = _usableFrom,
  Map<String, Object? Function()> keeps = const {},
  Map<String, Object? Function()> returns = const {},
  Map<String, Finder> reachable = const {},
  Object? Function()? arrangement,
  bool keepsFocus = true,
}) async {
  final problems = await findResizeProblems(
    tester,
    widest: widest,
    narrowest: narrowest,
    step: step,
    height: height,
    heights: heights,
    heightWidths: heightWidths,
    usableFrom: usableFrom,
    keeps: keeps,
    returns: returns,
    reachable: reachable,
    arrangement: arrangement,
    keepsFocus: keepsFocus,
  );
  if (problems.isEmpty) return;
  fail(
    'The page does not survive a resize (${problems.length}):\n'
    '${problems.map((p) => '  $p').join('\n')}',
  );
}

/// Resizes the mounted page from [widest] down to [narrowest] and back in
/// steps of [step], at [height]; then through [heights] at each of
/// [heightWidths]. By default that is 1600 to 320 in steps of 20 at 900, then
/// 640 and 480 high at 1600, 1000, 600 and 360. The page is not mounted again. Returns every distinct
/// problem with the first size it was seen at:
///
///  * an overflow or another exception;
///  * a value of [keeps] that is not what it was at the start, at any size:
///    a field's text, a scroll offset. A reader that throws counts as lost;
///  * a value of [returns] that is not what it was once the page is back at
///    its first size: an open side column;
///  * a control of [reachable] that a pointer cannot hit without scrolling, in
///    a window of [usableFrom] or larger;
///  * with [keepsFocus], a focus that leaves the control that had it;
///  * an [arrangement] that comes back to an earlier value while the window
///    goes on in one direction. Read something that names the layout, such as
///    whether the page shows a rail.
///
/// Errors count at any moment, also during an animation; the rest is read once
/// an animation of up to half a second has ended. The window has its first
/// size again afterwards.
Future<List<ResizeProblem>> findResizeProblems(
  WidgetTester tester, {
  double widest = _widest,
  double narrowest = _narrowest,
  double step = _step,
  double height = _height,
  List<double> heights = _heights,
  List<double> heightWidths = _heightWidths,
  Size usableFrom = _usableFrom,
  Map<String, Object? Function()> keeps = const {},
  Map<String, Object? Function()> returns = const {},
  Map<String, Finder> reachable = const {},
  Object? Function()? arrangement,
  bool keepsFocus = true,
}) async {
  assert(step > 0 && widest >= narrowest);
  final view = tester.view;
  final first = view.physicalSize;
  final found = <String, ResizeProblem>{};
  var size = first / view.devicePixelRatio;

  void add(String id, String what, {String? widget}) =>
      found.putIfAbsent(id, () => ResizeProblem(size, what, widget: widget));

  Object? read(Object? Function() value) {
    try {
      return value();
    } catch (_) {
      return _lost;
    }
  }

  void compare(String name, Object? before, Object? Function() value) {
    final now = read(value);
    if (now == before) return;
    add('lost $name', '$name was $before and is $now');
  }

  Future<void> settle() async {
    await tester.pump();
    if (!tester.binding.hasScheduledFrame) return;
    await tester.pump(_frame);
    if (!tester.binding.hasScheduledFrame) return;
    await tester.pump(_motion);
    await tester.pump();
  }

  final before = {for (final e in keeps.entries) e.key: read(e.value)};
  final atFirst = {for (final e in returns.entries) e.key: read(e.value)};
  for (final MapEntry(:key, :value) in {...before, ...atFirst}.entries) {
    if (identical(value, _lost)) {
      throw StateError('"$key" cannot be read before the page is resized');
    }
  }
  final primary = FocusManager.instance.primaryFocus;
  final focus = !keepsFocus || primary is FocusScopeNode ? null : primary;
  final focused = focus?.debugLabel ?? focus?.context?.widget;

  Future<void> resize(double width, double height) async {
    size = Size(width, height);
    view.physicalSize = size * view.devicePixelRatio;
    await settle();
    for (final MapEntry(:key, :value) in keeps.entries) {
      compare(key, before[key], value);
    }
    if (focus != null && !focus.hasPrimaryFocus) {
      add('focus', 'the focus left $focused');
    }
    if (width < usableFrom.width || height < usableFrom.height) return;
    for (final MapEntry(:key, :value) in reachable.entries) {
      if (value.hitTestable().evaluate().isEmpty) {
        add('reach $key', '$key is out of reach');
      }
    }
  }

  // Each value in the order it came up while the window went one way.
  Future<void> drag(Iterable<double> widths) async {
    final seen = <Object?>[];
    for (final width in widths) {
      await resize(width, height);
      if (arrangement == null) continue;
      final now = read(arrangement);
      if (seen.isNotEmpty && seen.last == now) continue;
      if (seen.contains(now)) {
        add('arrangement $now', 'the arrangement went back to $now');
      }
      seen.add(now);
    }
  }

  final report = FlutterError.onError;
  FlutterError.onError = (details) {
    final what = details.summary.toString().split('\n').first.trim();
    final widget = _widgetOf(details);
    // The number of pixels changes with the size; the place does not.
    add(
      '${what.replaceAll(RegExp(r'\d+'), '#')} $widget',
      what,
      widget: widget,
    );
  };
  try {
    final widths = [
      for (var w = widest; w > narrowest; w -= step) w,
      narrowest,
    ];
    await drag(widths);
    await drag(widths.reversed);
    for (final width in heightWidths) {
      for (final h in heights) {
        await resize(width, h);
      }
    }
    size = first / view.devicePixelRatio;
    await resize(size.width, size.height);
    for (final MapEntry(:key, :value) in returns.entries) {
      compare(key, atFirst[key], value);
    }
  } finally {
    FlutterError.onError = report;
    view.physicalSize = first;
  }
  return found.values.toList();
}

const _lost = _Lost();

class _Lost {
  const _Lost();

  @override
  String toString() => 'gone';
}

/// The widget [details] blames, with the line that made it.
String? _widgetOf(FlutterErrorDetails details) {
  final lines = details.toString().split('\n');
  final at = lines.indexWhere(
    (l) => l.contains('The relevant error-causing widget was'),
  );
  if (at < 0) return null;
  // Its name, and below that the name again with the file and line.
  final named = lines
      .skip(at + 1)
      .map((l) => l.trim())
      .takeWhile((l) => l.isNotEmpty);
  return named.where((l) => l.contains('.dart:')).firstOrNull ??
      named.firstOrNull;
}
