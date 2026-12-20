// A canvas: a surface that pans and zooms its content and turns mouse, touch,
// pen and trackpad input into viewport moves, or hands it to the active tool.
// The viewport model lives in viewport.dart and works without this file.

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'actions.dart';
import 'canvas/parts.dart';
import 'viewport.dart';

export 'viewport.dart';

const _stepDefault = 1.25;
const _zoomEpsilon = 1e-6;

/// What the mouse wheel does.
enum BbWheelAction {
  /// Zoom about the pointer.
  zoom,

  /// Move the content; a wheel turn of 100 moves it 100 pixels.
  pan,

  /// Leave the wheel to whatever is under the canvas (a scrolling page).
  none,
}

/// One pointer event, as a [BbCanvasTool] receives it.
@immutable
class BbCanvasPointer {
  const BbCanvasPointer({
    required this.position,
    required this.screenPosition,
    required this.delta,
    required this.kind,
    required this.buttons,
    required this.pressure,
    required this.pointer,
    required this.timeStamp,
    required this.contentPerPixel,
    this.shift = false,
    this.control = false,
    this.alt = false,
    this.meta = false,
  });

  /// Where the pointer is, in content coordinates.
  final Offset position;

  /// Where the pointer is, in the canvas's own logical pixels.
  final Offset screenPosition;

  /// How far it moved since its previous event, in content units; zero for
  /// the first event.
  final Offset delta;

  /// Mouse, touch, stylus or trackpad.
  final PointerDeviceKind kind;

  /// The buttons held, as `kPrimaryButton` and its siblings. A touch contact
  /// and a pen tip count as primary. Zero on the event that ends a gesture.
  final int buttons;

  /// The pressure from 0 to 1, or 1 for a device that reports none.
  final double pressure;

  /// The id of the pointer, the same for every event of a gesture.
  final int pointer;
  final Duration timeStamp;

  /// How many content units one logical pixel is at the current zoom. Use it
  /// for slop and hit tolerances that must stay the same size on screen.
  final double contentPerPixel;

  /// The modifier keys down when the event came.
  final bool shift, control, alt, meta;

  bool get isTouch => kind == PointerDeviceKind.touch;
  bool get isMouse => kind == PointerDeviceKind.mouse;
  bool get isStylus =>
      kind == PointerDeviceKind.stylus ||
      kind == PointerDeviceKind.invertedStylus;
  bool get isPrimary => buttons & kPrimaryButton != 0;
  bool get isSecondary => buttons & kSecondaryButton != 0;
}

/// What the app does with pointer input on the canvas. The kit ships no tool:
/// drawing, selection and snapping belong to the app, which gets content
/// coordinates and decides.
///
/// For one gesture the calls are [down], any number of [move], then [up] or
/// [cancel]. [hover] comes between gestures.
abstract class BbCanvasTool {
  const BbCanvasTool();

  /// The mouse cursor over [pointer]; null keeps the canvas's own (a hand
  /// while panning).
  MouseCursor? cursor(BbCanvasPointer pointer) => null;

  /// A mouse or pen moves over the canvas with no button down.
  void hover(BbCanvasPointer pointer) {}

  /// A gesture starts. Return true to take it. Return false to leave it to
  /// the canvas, which pans on a drag of the kinds in
  /// [BbCanvasInput.unclaimedDragPans].
  bool down(BbCanvasPointer pointer) => true;

  void move(BbCanvasPointer pointer) {}

  /// The gesture ends where [pointer] is.
  void up(BbCanvasPointer pointer) {}

  /// The gesture ends without a result: Escape, the system took the pointer,
  /// a second finger came down, or the tool or canvas changed. Undo anything
  /// the gesture started.
  void cancel() {}
}

/// How the canvas reads input. Every field has a standard default; an app
/// changes the ones where it differs.
@immutable
class BbCanvasInput {
  const BbCanvasInput({
    this.wheel = BbWheelAction.zoom,
    this.ctrlWheel = BbWheelAction.zoom,
    this.shiftWheel = BbWheelAction.pan,
    this.wheelZoomPerPixel = defaultWheelZoomPerPixel,
    this.trackpad = true,
    this.touch = true,
    this.middleButtonPans = true,
    this.panKeys,
    this.unclaimedDragPans = const {
      PointerDeviceKind.touch,
      PointerDeviceKind.mouse,
    },
    this.escapeCancels = true,
  });

  /// The wheel with no modifier, with Ctrl or Cmd, and with Shift. Ctrl wins
  /// over Shift. A pan with Shift moves sideways.
  final BbWheelAction wheel, ctrlWheel, shiftWheel;

  /// How much a wheel zoom changes per pixel of wheel delta: the factor is
  /// `exp(-delta * wheelZoomPerPixel)`, so a notch of 100 zooms by about 1.4.
  final double wheelZoomPerPixel;

  /// The wheel zoom rate that gives about 1.4 for one notch of 100.
  static const defaultWheelZoomPerPixel = 1 / 300;

  /// Trackpad two-finger pan and pinch move the viewport (and a scroll event
  /// from a trackpad pans; with Ctrl it zooms).
  final bool trackpad;

  /// Two touches pan and zoom, and cancel a tool's drag.
  final bool touch;

  /// A drag with the middle button pans, wherever it starts.
  final bool middleButtonPans;

  /// A primary drag while one of these keys is down pans; Space when null.
  final Set<LogicalKeyboardKey>? panKeys;

  Set<LogicalKeyboardKey> get _panKeys => panKeys ?? {LogicalKeyboardKey.space};

  /// The device kinds whose drag pans when no tool takes it.
  final Set<PointerDeviceKind> unclaimedDragPans;

  /// Escape cancels the tool's drag or the pan in progress.
  final bool escapeCancels;
}

/// A surface that pans and zooms the picture [builder] draws and routes
/// pointer input.
///
/// [builder] draws in the canvas's own pixels, for a painter that maps with
/// the viewport itself; for a widget laid out in content units, wrap it in
/// [BbViewportTransform]. Input handled by the canvas:
///
/// - Wheel, Ctrl-wheel and Shift-wheel by [BbCanvasInput].
/// - Trackpad pan and pinch.
/// - Two touches pan and zoom; the second finger cancels the tool's drag.
/// - Middle button and Space (or [BbCanvasInput.panKeys]) with a drag pan.
/// - Everything else goes to [tool]. A pointer stays with its gesture when it
///   leaves the canvas. Escape, a cancelled pointer or a mouse that reports
///   hovering mid-drag (the up was lost) cancel the gesture.
///
/// Put controls on top of the canvas in [overlay], not in [builder]: a press
/// inside [builder] is a press on the canvas.
class BbCanvas extends StatefulWidget {
  const BbCanvas({
    super.key,
    required this.viewport,
    required this.builder,
    this.tool,
    this.input = const BbCanvasInput(),
    this.parts = const [],
    this.overlay,
    this.semanticLabel,
  });

  final BbViewport viewport;

  /// Draws the canvas; called again whenever the viewport changes.
  final Widget Function(BuildContext context, BbViewport viewport) builder;

  /// The active tool; null leaves a drag to pan.
  final BbCanvasTool? tool;
  final BbCanvasInput input;

  /// The parts of the picture, with rects in content coordinates, published
  /// through [BbParts] at their place on screen.
  final List<BbPart> parts;

  /// Drawn over the canvas and outside its input handling.
  final Widget? overlay;
  final String? semanticLabel;

  @override
  State<BbCanvas> createState() => _BbCanvasState();
}

class _Contact {
  _Contact(this.position, this.kind);
  Offset position;
  final PointerDeviceKind kind;
}

class _BbCanvasState extends State<BbCanvas> with WidgetsBindingObserver {
  final _contacts = <int, _Contact>{};
  int? _toolPointer, _panPointer;
  final _pinchIds = <int>[];
  Offset _pinchMid = Offset.zero;
  double _pinchDist = 1;
  Offset _padPan = Offset.zero;
  double _padScale = 1;
  MouseCursor? _toolCursor;
  bool _hovering = false, _panKeyDown = false;

  BbViewport get _viewport => widget.viewport;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    WidgetsBinding.instance.addObserver(this);
  }

  /// The window lost focus or went away: no pointer-up will follow, so the
  /// drag ends here.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _cancelAll(widget.tool);
  }

  @override
  void didUpdateWidget(BbCanvas old) {
    super.didUpdateWidget(old);
    if (old.tool != widget.tool) _cancelAll(old.tool);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_onKey);
    _cancelTool(widget.tool);
    super.dispose();
  }

  // Keys -------------------------------------------------------------------

  bool _panKeysDown() => widget.input._panKeys.any(
    HardwareKeyboard.instance.logicalKeysPressed.contains,
  );

  bool _onKey(KeyEvent event) {
    final down = _panKeysDown();
    if (down != _panKeyDown) {
      _panKeyDown = down;
      if (_hovering && mounted) setState(() {});
    }
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        widget.input.escapeCancels &&
        (_toolPointer != null || _panPointer != null || _pinchIds.isNotEmpty)) {
      _cancelAll(widget.tool);
      return true;
    }
    return false;
  }

  // Gestures ---------------------------------------------------------------

  BbCanvasPointer _make(PointerEvent e, {Offset? delta, int? buttons}) {
    final kb = HardwareKeyboard.instance;
    final range = e.pressureMax - e.pressureMin;
    return BbCanvasPointer(
      position: _viewport.toContent(e.localPosition),
      screenPosition: e.localPosition,
      delta: delta ?? e.localDelta / _viewport.zoom,
      kind: e.kind,
      buttons: buttons ?? e.buttons,
      pressure: range > 0
          ? ((e.pressure - e.pressureMin) / range).clamp(0.0, 1.0)
          : 1.0,
      pointer: e.pointer,
      timeStamp: e.timeStamp,
      contentPerPixel: 1 / _viewport.zoom,
      shift: kb.isShiftPressed,
      control: kb.isControlPressed,
      alt: kb.isAltPressed,
      meta: kb.isMetaPressed,
    );
  }

  Iterable<MapEntry<int, _Contact>> get _touches =>
      _contacts.entries.where((c) => c.value.kind == PointerDeviceKind.touch);

  void _onDown(PointerDownEvent e) {
    _contacts[e.pointer] = _Contact(e.localPosition, e.kind);
    final input = widget.input;
    if (e.kind == PointerDeviceKind.touch && input.touch) {
      final touches = _touches.toList();
      if (touches.length >= 2 && _pinchIds.isEmpty) {
        _cancelTool(widget.tool);
        _panPointer = null;
        _pinchIds
          ..clear()
          ..addAll([touches[0].key, touches[1].key]);
        _measurePinch();
        return;
      }
      if (_pinchIds.isNotEmpty) return;
    }
    if (_toolPointer != null || _panPointer != null) return;
    final middle = e.buttons & kMiddleMouseButton != 0;
    final primary = e.buttons & kPrimaryButton != 0;
    if ((middle && input.middleButtonPans) ||
        (primary && e.kind == PointerDeviceKind.mouse && _panKeysDown())) {
      _panPointer = e.pointer;
      setState(() {});
      return;
    }
    final tool = widget.tool;
    if (tool != null && tool.down(_make(e, delta: Offset.zero))) {
      _toolPointer = e.pointer;
    } else if (primary && input.unclaimedDragPans.contains(e.kind)) {
      _panPointer = e.pointer;
    }
    setState(() {});
  }

  void _onMove(PointerMoveEvent e) {
    final c = _contacts[e.pointer];
    if (c == null) return;
    c.position = e.localPosition;
    if (_pinchIds.contains(e.pointer)) {
      _movePinch();
    } else if (e.pointer == _toolPointer) {
      widget.tool?.move(_make(e));
    } else if (e.pointer == _panPointer) {
      _viewport.panBy(e.localDelta);
    }
  }

  void _onUp(PointerUpEvent e) => _end(e, cancelled: false);
  void _onCancel(PointerCancelEvent e) => _end(e, cancelled: true);

  void _end(PointerEvent e, {required bool cancelled}) {
    if (_contacts.remove(e.pointer) == null) return;
    if (_pinchIds.contains(e.pointer)) {
      _pinchIds.clear();
      // A finger that stays on pans on from there; it does not start a tool.
      final rest = _touches.toList();
      _panPointer = rest.isEmpty ? null : rest.first.key;
    } else if (e.pointer == _toolPointer) {
      _toolPointer = null;
      final tool = widget.tool;
      if (cancelled) {
        tool?.cancel();
      } else {
        tool?.up(_make(e, buttons: 0));
      }
    } else if (e.pointer == _panPointer) {
      _panPointer = null;
    }
    if (mounted) setState(() {});
  }

  void _onHover(PointerHoverEvent e) {
    if (e.kind == PointerDeviceKind.mouse) {
      // The mouse hovers, so a button came up where we did not see it.
      _contacts.removeWhere((_, c) => c.kind == PointerDeviceKind.mouse);
      if (_toolPointer != null || _panPointer != null) _cancelAll(widget.tool);
    }
    final tool = widget.tool;
    if (tool == null || _toolPointer != null || _panPointer != null) return;
    final p = _make(e);
    tool.hover(p);
    final cursor = tool.cursor(p);
    if (cursor != _toolCursor) setState(() => _toolCursor = cursor);
  }

  void _cancelTool(BbCanvasTool? tool) {
    if (_toolPointer == null) return;
    _toolPointer = null;
    tool?.cancel();
  }

  /// Ends every gesture in progress without a result. Pointers that are still
  /// down are ignored until they lift.
  void _cancelAll(BbCanvasTool? tool) {
    _cancelTool(tool);
    _panPointer = null;
    _pinchIds.clear();
    if (mounted) setState(() {});
  }

  // Two touches ------------------------------------------------------------

  void _measurePinch() {
    final a = _contacts[_pinchIds[0]]!.position;
    final b = _contacts[_pinchIds[1]]!.position;
    _pinchMid = (a + b) / 2;
    _pinchDist = (a - b).distance;
  }

  void _movePinch() {
    final before = (_pinchMid, _pinchDist);
    _measurePinch();
    _viewport.panBy(_pinchMid - before.$1);
    if (before.$2 > 0 && _pinchDist > 0) {
      _viewport.zoomBy(_pinchMid, _pinchDist / before.$2);
    }
  }

  // Trackpad and wheel -----------------------------------------------------

  void _onPadStart(PointerPanZoomStartEvent e) {
    _padPan = Offset.zero;
    _padScale = 1;
  }

  void _onPadUpdate(PointerPanZoomUpdateEvent e) {
    if (!widget.input.trackpad) return;
    _viewport.panBy(e.pan - _padPan);
    if (_padScale > 0 && e.scale > 0) {
      _viewport.zoomBy(e.localPosition, e.scale / _padScale);
    }
    _padPan = e.pan;
    _padScale = e.scale;
  }

  void _onSignal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    final input = widget.input;
    final kb = HardwareKeyboard.instance;
    final ctrl = kb.isControlPressed || kb.isMetaPressed;
    final action = e.kind == PointerDeviceKind.trackpad && input.trackpad
        ? (ctrl ? BbWheelAction.zoom : BbWheelAction.pan)
        : ctrl
        ? input.ctrlWheel
        : kb.isShiftPressed
        ? input.shiftWheel
        : input.wheel;
    if (action == BbWheelAction.none) return;
    final sideways = kb.isShiftPressed && !ctrl && e.scrollDelta.dx == 0;
    GestureBinding.instance.pointerSignalResolver.register(e, (_) {
      if (action == BbWheelAction.zoom) {
        _viewport.zoomBy(
          e.localPosition,
          math.exp(-e.scrollDelta.dy * input.wheelZoomPerPixel),
        );
      } else {
        _viewport.panBy(
          sideways ? Offset(-e.scrollDelta.dy, 0) : -e.scrollDelta,
        );
      }
    });
  }

  // Build ------------------------------------------------------------------

  MouseCursor get _cursor {
    if (_panPointer != null) return SystemMouseCursors.grabbing;
    if (_panKeyDown) return SystemMouseCursors.grab;
    return _toolCursor ?? MouseCursor.defer;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = Size(
        box.hasBoundedWidth ? box.maxWidth : box.minWidth,
        box.hasBoundedHeight ? box.maxHeight : box.minHeight,
      );
      if (_viewport.resize(size, notify: false)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _viewport.notifyChanged();
        });
      }
      final surface = MouseRegion(
        cursor: _cursor,
        onEnter: (_) => _hovering = true,
        onExit: (_) {
          _hovering = false;
          _toolCursor = null;
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onDown,
          onPointerMove: _onMove,
          onPointerUp: _onUp,
          onPointerCancel: _onCancel,
          onPointerHover: _onHover,
          onPointerSignal: _onSignal,
          onPointerPanZoomStart: _onPadStart,
          onPointerPanZoomUpdate: _onPadUpdate,
          child: ClipRect(
            child: ListenableBuilder(
              listenable: _viewport,
              builder: (context, _) {
                final body = SizedBox.expand(
                  child: widget.builder(context, _viewport),
                );
                if (widget.parts.isEmpty) return body;
                return BbParts(
                  parts: [
                    for (final p in widget.parts)
                      BbPart(
                        identifier: p.identifier,
                        label: p.label,
                        value: p.value,
                        rect: _viewport.rectToScreen(p.rect),
                        tapPoint: p.tapPoint == null
                            ? null
                            : _viewport.toScreen(p.tapPoint!),
                      ),
                  ],
                  child: body,
                );
              },
            ),
          ),
        ),
      );
      return Semantics(
        container: true,
        label: widget.semanticLabel,
        child: widget.overlay == null
            ? surface
            : Stack(fit: StackFit.expand, children: [surface, widget.overlay!]),
      );
    },
  );
}

/// Lays [child] out in content units and draws it through [viewport]: a
/// picture, a video or a widget tree that pans and zooms with the canvas.
/// Use it inside a [BbCanvas] builder, or on its own with a [BbViewport].
class BbViewportTransform extends StatelessWidget {
  const BbViewportTransform({
    super.key,
    required this.viewport,
    required this.child,
  });
  final BbViewport viewport;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: viewport,
    builder: (context, _) => ClipRect(
      child: Transform(
        transform: viewport.matrix,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: 0,
          minHeight: 0,
          maxWidth: double.infinity,
          maxHeight: double.infinity,
          child: child,
        ),
      ),
    ),
  );
}

/// Answers the zoom Intents ([ZoomInIntent], [ZoomOutIntent],
/// [ZoomResetIntent] and [ZoomFitIntent]) for [viewport], so a `ZoomControl`
/// or a key binding below it works with the canvas. Steps zoom about the
/// centre of the view, multiplicatively by [step]; zoom in and out are
/// disabled at the limits in force.
class BbViewportActions extends StatelessWidget {
  const BbViewportActions({
    super.key,
    required this.viewport,
    required this.child,
    this.step = _stepDefault,
    this.fitPadding = EdgeInsets.zero,
    this.fitMaxZoom,
  }) : assert(step > 1);
  final BbViewport viewport;
  final Widget child;
  final double step;

  /// The space [ZoomFitIntent] leaves around the content, and the highest
  /// zoom it sets (a small drawing stays at its size).
  final EdgeInsets fitPadding;
  final double? fitMaxZoom;

  @override
  Widget build(BuildContext context) => Actions(
    actions: {
      ZoomInIntent: _ViewportAction<ZoomInIntent>(
        viewport,
        () => viewport.zoomAtCenter(viewport.zoom * step),
        enabled: () => viewport.zoom < viewport.highestZoom - _zoomEpsilon,
      ),
      ZoomOutIntent: _ViewportAction<ZoomOutIntent>(
        viewport,
        () => viewport.zoomAtCenter(viewport.zoom / step),
        enabled: () => viewport.zoom > viewport.lowestZoom + _zoomEpsilon,
      ),
      ZoomResetIntent: _ViewportAction<ZoomResetIntent>(
        viewport,
        viewport.reset,
      ),
      ZoomFitIntent: _ViewportAction<ZoomFitIntent>(
        viewport,
        () => viewport.fit(padding: fitPadding, maxZoom: fitMaxZoom),
        enabled: () => viewport.fitZoom(padding: fitPadding) != null,
      ),
    },
    child: child,
  );
}

class _ViewportAction<T extends Intent> extends Action<T> {
  _ViewportAction(this.viewport, this.run, {this.enabled});
  final BbViewport viewport;
  final VoidCallback run;
  final bool Function()? enabled;

  @override
  bool isEnabled(T intent, [BuildContext? context]) => enabled?.call() ?? true;

  @override
  Object? invoke(T intent) {
    run();
    return null;
  }
}
