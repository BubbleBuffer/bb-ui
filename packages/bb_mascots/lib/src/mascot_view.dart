// A mascot that lives on a page: it goes from pose to pose, answers a tap,
// closes its eyes while it is petted and looks at the pointer.

import 'dart:async';
import 'dart:convert';

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/motion.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'mascot.dart';
import 'mascot_day.dart';
import 'mascot_hands.dart';
import 'mascot_model.dart';

/// Makes the [MascotView] it is given to do something once.
class MascotController {
  _MascotViewState? _view;

  /// Its big trick. It sits up for it first, and goes back to its pose after.
  /// With less motion it stays as it is.
  void trick() => _view?._do((model) => model.act('trick'));

  /// A short moment of joy, the same way as the [trick].
  void happy() => _view?._do((model) => model.act('happy'));

  /// Walks along the edge until it is [x] right of where it was put, then goes
  /// back to its pose. True when it got there, false when something else came in
  /// between.
  Future<bool> walkTo(double x) =>
      _view?._do((model) => model.walkTo(x)) ?? Future.value(false);
}

/// A mascot. It goes to its [pose] when that changes, by the way a cat takes.
///
/// A tap makes it react, holding or stroking it pets it, and its tail and ears
/// wobble when they are touched. A stroke that begins on the cat is hers, one
/// that begins beside it goes to what is around, as a scroll view. When the
/// system asks for less motion it changes pose at once and is still otherwise.
class MascotView extends StatefulWidget {
  const MascotView({
    super.key,
    this.mascot,
    this.pose = MascotPose.sitting,
    this.day,
    this.facing = MascotFacing.left,
    required this.size,
    this.controller,
    this.onTap,
    this.interactive = true,
    this.followPointer = false,
    this.semanticLabel,
    this.named = false,
  }) : assert(
         (onTap == null && day == null) || semanticLabel != null || named,
         'What can be tapped needs a semanticLabel, or to be named.',
       );

  /// Which one; null for the one that fits the theme.
  final Mascot? mascot;
  final MascotPose pose;

  /// Has it choose its pose by itself, instead of [pose]. It can then be tapped
  /// also without [onTap], which wakes it.
  final MascotDay? day;

  /// Which way it stands and walks.
  final MascotFacing facing;

  /// Its width and height. It shrinks to the room it gets. Seen from the side it
  /// reaches a third further to both sides, over what is beside it.
  final double size;
  final MascotController? controller;

  /// Called for a tap on the mascot, besides its own reaction.
  final VoidCallback? onTap;

  /// Whether it can be touched.
  final bool interactive;

  /// Whether its eyes follow a mouse or a pen that hovers.
  final bool followPointer;

  /// What a screen reader calls it. Without one it is decoration, unless it is
  /// [named].
  final String? semanticLabel;

  /// Whether a screen reader calls it by the [Mascot.label] of the one it shows,
  /// where there is no [semanticLabel].
  final bool named;

  /// Reads the artwork of [mascot] ahead, so that a view of it shows it from
  /// its first frame.
  static Future<void> preload(Mascot mascot) => _MascotViewState._read(mascot);

  @override
  State<MascotView> createState() => _MascotViewState();
}

/// Gives a [MascotModel] its frames, its timer and what happens in the app.
class _MascotViewState extends State<MascotView>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// Read once and kept.
  static final _arts = <Mascot, MotionArt>{};

  static Future<void> _read(Mascot mascot) async {
    if (_arts.containsKey(mascot)) return;
    final data = await rootBundle.load(mascot.asset);
    final json = jsonDecode(utf8.decode(Uint8List.sublistView(data)));
    if (kIsWeb) return _readInSlices(mascot, json as Map<String, Object?>);
    _arts[mascot] ??= MotionArt.fromJson(json as Map<String, Object?>);
  }

  /// How long one step of reading holds the thread, in milliseconds.
  static const _sliceMs = 8;

  /// [_read] on the web, where it shares the thread with the page: a page that
  /// is being opened still answers in between.
  static Future<void> _readInSlices(
    Mascot mascot,
    Map<String, Object?> json,
  ) async {
    final spent = Stopwatch()..start();
    for (final art in MotionArt.reading(json)) {
      if (art != null) {
        _arts[mascot] ??= art;
      } else if (spent.elapsedMilliseconds >= _sliceMs) {
        await Future<void>.delayed(Duration.zero);
        spent.reset();
      }
    }
  }

  final _art = MotionArtController();
  Mascot? _mascot;
  MotionArt? _shown;
  bool _focused = false;

  late final MascotModel _model;
  final _elapsed = clock.stopwatch()..start();
  Timer? _timer;
  Duration? _armed;
  bool _settling = false;

  final _x = ValueNotifier<double>(0);
  late final Ticker _walk = createTicker(
    (at) => _do((model) => model.travel(at)),
  );

  /// What of the app it hears.
  bool _pointers = false, _keys = false;

  @override
  void initState() {
    super.initState();
    widget.controller?._view = this;
    _model = MascotModel(
      art: _art,
      clock: () => _elapsed.elapsed,
      size: () => _box?.size,
      toGlobal: (local) => _box!.localToGlobal(local),
      changed: _changed,
      armed: _arm,
      pose: widget.pose,
      facing: widget.facing,
      followPointer: widget.followPointer,
      day: widget.day,
    );
    _listen(widget.followPointer, widget.day != null);
  }

  RenderBox? get _box => switch (context.findRenderObject()) {
    final RenderBox box when box.hasSize => box,
    _ => null,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _choose();
    _do(
      (model) => model.surroundings(
        reduced: Motion.of(context).reduced,
        // Its place in the window is what may have moved.
        width: widget.day == null
            ? null
            // ignore: bb_lints/no_window_size
            : MediaQuery.maybeSizeOf(context)?.width,
      ),
    );
  }

  @override
  void didUpdateWidget(MascotView old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      if (old.controller?._view == this) old.controller?._view = null;
      widget.controller?._view = this;
    }
    _listen(widget.followPointer, widget.day != null);
    _choose();
    // The hands are gone with it, so none of them is left to let go.
    if (!widget.interactive) _letGo();
    _do(
      (model) => model.update(
        pose: widget.pose,
        facing: widget.facing,
        day: widget.day,
        followPointer: widget.followPointer,
      ),
    );
  }

  @override
  void dispose() {
    if (widget.controller?._view == this) widget.controller?._view = null;
    _listen(false, false);
    _model.dispose();
    _timer?.cancel();
    _walk.dispose();
    _x.dispose();
    super.dispose();
  }

  void _choose() {
    final mascot = widget.mascot ?? Mascot.fitting(dark: context.colors.dark);
    _model.mascot = mascot;
    if (mascot == _mascot) return;
    _mascot = mascot;
    if (!_arts.containsKey(mascot)) unawaited(_load(mascot));
  }

  Future<void> _load(Mascot mascot) async {
    await _read(mascot);
    if (mounted) setState(() {});
  }

  // ---- To and from the model.

  /// Asks something of the model, and shows where that leaves it.
  T _do<T>(T Function(MascotModel model) ask) {
    final answer = ask(_model);
    _x.value = _model.x;
    if (_model.going && !_walk.isActive) {
      unawaited(_walk.start());
    } else if (!_model.going && _walk.isActive) {
      _walk.stop();
    }
    _arm();
    return answer;
  }

  /// Sets the timer for when the model wants to hear of the time again.
  void _arm() {
    final at = _model.wakeAt;
    if (at == _armed) return;
    _armed = at;
    _timer?.cancel();
    if (at == null) return;
    _timer = Timer(at - _elapsed.elapsed, () {
      _armed = null;
      _do((model) => model.tick(_elapsed.elapsed));
    });
  }

  void _changed() {
    setState(() {});
    // The artwork knows its new state from the end of the frame that brings it.
    _settleLater();
  }

  /// It takes frames for the artwork to get there, so this asks for none.
  void _settleLater() {
    if (_settling) return;
    _settling = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _settling = false;
      if (mounted && _do((model) => model.settle())) _settleLater();
    });
  }

  // ---- The app around it.

  void _listen(bool follows, bool day) {
    final pointers = follows || day;
    if (pointers != _pointers) {
      final router = GestureBinding.instance.pointerRouter;
      _pointers = pointers;
      pointers
          ? router.addGlobalRoute(_pointed)
          : router.removeGlobalRoute(_pointed);
    }
    if (day == _keys) return;
    _keys = day;
    if (day) {
      WidgetsBinding.instance.addObserver(this);
      HardwareKeyboard.instance.addHandler(_typed);
    } else {
      WidgetsBinding.instance.removeObserver(this);
      HardwareKeyboard.instance.removeHandler(_typed);
    }
  }

  void _pointed(PointerEvent event) => _do(
    (model) => model.pointer(
      event.position,
      touch: event.kind == PointerDeviceKind.touch,
      moves: event is PointerHoverEvent || event is PointerMoveEvent,
      ends: event is PointerUpEvent || event is PointerCancelEvent,
    ),
  );

  bool _typed(KeyEvent event) {
    _do((model) => model.typed());
    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _do((model) => model.resumed(state == AppLifecycleState.resumed));

  // ---- Hands.

  void _down(MotionArtTouch touch) => _do((model) => model.down(touch));

  void _tapped() {
    if (_do((model) => model.tapped())) widget.onTap?.call();
  }

  void _pressed() {
    _do((model) => model.pressed());
    widget.onTap?.call();
  }

  void _held() => _do((model) => model.held());

  void _letGo() => _do((model) => model.released());

  void _stroked() => _do((model) => model.held(stroking: true));

  @override
  Widget build(BuildContext context) {
    final MascotView(:size, :onTap, :day, :interactive) = widget;
    // The one before stays until the next one's artwork is read.
    final art = _shown = _arts[_mascot] ?? _shown;
    if (art == null) return SizedBox.square(dimension: size);
    final tappable = interactive && (onTap != null || day != null);
    final label =
        widget.semanticLabel ?? (widget.named ? _mascot?.label : null);
    Widget placed(Widget mascot) => ValueListenableBuilder(
      valueListenable: _x,
      builder: (_, x, child) =>
          Transform.translate(offset: Offset(x, 0), child: child),
      child: mascot,
    );
    final Widget view = MotionArtView(
      art: art,
      state: _model.step.state,
      loop: _model.step.loop,
      controller: _art,
      onTouch: interactive ? _down : null,
      fingerReach: MascotModel.fingerReach,
      width: size,
      height: size,
      semanticLabel: tappable ? null : label,
    );
    if (!interactive) return placed(IgnorePointer(child: view));
    final Widget touched = MascotHands(
      onCat: () => _model.strokable,
      onTap: _tapped,
      onHold: _held,
      onStroke: _stroked,
      onLetGo: _letGo,
      child: view,
    );
    if (!tappable) return placed(touched);
    return placed(
      Semantics(
        button: true,
        label: label,
        onTap: _pressed,
        child: FocusableActionDetector(
          onShowFocusHighlight: (shown) => setState(() => _focused = shown),
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) => _pressed(),
            ),
          },
          child: CustomPaint(
            foregroundPainter: _focused
                ? _FocusFrame(context.colors.focus)
                : null,
            child: touched,
          ),
        ),
      ),
    );
  }
}

class _FocusFrame extends CustomPainter {
  const _FocusFrame(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = Stroke.bold,
  );

  @override
  bool shouldRepaint(_FocusFrame old) => old.color != color;
}
