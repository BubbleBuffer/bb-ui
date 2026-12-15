// Tooling code, not UI: the token-scale lint does not apply.
// ignore_for_file: bb_lints/no_magic_numbers

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Real pointer events fed through the gesture binding, as the engine would.
/// Positions are logical pixels.
class PointerDriver {
  static int _nextPointer = 1000;
  bool _added = false;

  int get _viewId =>
      RendererBinding.instance.renderViews.first.flutterView.viewId;

  Duration get _now =>
      Duration(microseconds: DateTime.now().microsecondsSinceEpoch);

  void _send(PointerEvent e) => GestureBinding.instance.handlePointerEvent(e);

  void _ensureMouse(Offset at) {
    if (_added) return;
    _added = true;
    _send(
      PointerAddedEvent(
        viewId: _viewId,
        timeStamp: _now,
        kind: PointerDeviceKind.mouse,
        device: 1,
        position: at,
      ),
    );
  }

  void hover(Offset at) {
    _ensureMouse(at);
    _send(
      PointerHoverEvent(
        viewId: _viewId,
        timeStamp: _now,
        kind: PointerDeviceKind.mouse,
        device: 1,
        position: at,
      ),
    );
  }

  Future<void> _frame() async {
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame.timeout(
      const Duration(milliseconds: 250),
      onTimeout: () {},
    );
  }

  Future<void> press(
    Offset at, {
    int buttons = kPrimaryButton,
    Duration hold = const Duration(milliseconds: 40),
  }) async {
    hover(at);
    // Rows that rebuild on hover (MouseRegion + setState) must have rebuilt
    // before the press, or the rebuild swallows the tap.
    await _frame();
    final p = _nextPointer++;
    _send(
      PointerDownEvent(
        viewId: _viewId,
        timeStamp: _now,
        kind: PointerDeviceKind.mouse,
        device: 1,
        pointer: p,
        position: at,
        buttons: buttons,
      ),
    );
    await Future<void>.delayed(hold);
    _send(
      PointerUpEvent(
        viewId: _viewId,
        timeStamp: _now,
        kind: PointerDeviceKind.mouse,
        device: 1,
        pointer: p,
        position: at,
      ),
    );
  }

  Future<void> tap(Offset at) => press(at);
  Future<void> secondaryTap(Offset at) =>
      press(at, buttons: kSecondaryMouseButton);
  Future<void> longPress(Offset at) =>
      press(at, hold: const Duration(milliseconds: 650));
  Future<void> doubleTap(Offset at) async {
    await press(at, hold: const Duration(milliseconds: 20));
    await Future<void>.delayed(const Duration(milliseconds: 40));
    await press(at, hold: const Duration(milliseconds: 20));
  }

  /// Presses at the first point, moves through the rest spread over
  /// [duration], releases at the last.
  Future<void> drag(
    List<Offset> points,
    Duration duration, {
    int buttons = kPrimaryButton,
  }) async {
    assert(points.length >= 2);
    hover(points.first);
    final p = _nextPointer++;
    _send(
      PointerDownEvent(
        viewId: _viewId,
        timeStamp: _now,
        kind: PointerDeviceKind.mouse,
        device: 1,
        pointer: p,
        position: points.first,
        buttons: buttons,
      ),
    );
    final segments = points.length - 1;
    final stepsPer = 6;
    final total = segments * stepsPer;
    final stepDelay = Duration(microseconds: duration.inMicroseconds ~/ total);
    var last = points.first;
    for (var s = 0; s < segments; s++) {
      for (var i = 1; i <= stepsPer; i++) {
        final pos = Offset.lerp(points[s], points[s + 1], i / stepsPer)!;
        _send(
          PointerMoveEvent(
            viewId: _viewId,
            timeStamp: _now,
            kind: PointerDeviceKind.mouse,
            device: 1,
            pointer: p,
            position: pos,
            delta: pos - last,
            buttons: buttons,
          ),
        );
        last = pos;
        await Future<void>.delayed(stepDelay);
      }
    }
    _send(
      PointerUpEvent(
        viewId: _viewId,
        timeStamp: _now,
        kind: PointerDeviceKind.mouse,
        device: 1,
        pointer: p,
        position: last,
      ),
    );
  }

  void scroll(Offset at, Offset delta) {
    hover(at);
    _send(
      PointerScrollEvent(
        viewId: _viewId,
        timeStamp: _now,
        kind: PointerDeviceKind.mouse,
        device: 1,
        position: at,
        scrollDelta: delta,
      ),
    );
  }
}

/// Puts [text] into the focused text field the way an input method would.
/// Returns false when no text field has focus.
bool enterText(String text, {bool replace = false}) {
  final ctx = FocusManager.instance.primaryFocus?.context;
  if (ctx == null) return false;
  final state = ctx is StatefulElement && ctx.state is EditableTextState
      ? ctx.state as EditableTextState
      : ctx.findAncestorStateOfType<EditableTextState>();
  if (state == null) return false;
  final cur = state.textEditingValue;
  final sel = cur.selection;
  final String full;
  final int caret;
  if (replace || !sel.isValid) {
    full = replace ? text : cur.text + text;
    caret = full.length;
  } else {
    full = cur.text.replaceRange(sel.start, sel.end, text);
    caret = sel.start + text.length;
  }
  state.userUpdateTextEditingValue(
    TextEditingValue(
      text: full,
      selection: TextSelection.collapsed(offset: caret),
    ),
    SelectionChangedCause.keyboard,
  );
  return true;
}

final _logicalByName = <String, LogicalKeyboardKey>{};
final _physicalByDebug = <String, PhysicalKeyboardKey>{};

const _aliases = {
  'ctrl': 'control left',
  'control': 'control left',
  'shift': 'shift left',
  'alt': 'alt left',
  'meta': 'meta left',
  'cmd': 'meta left',
  'win': 'meta left',
  'esc': 'escape',
  'return': 'enter',
  'del': 'delete',
  'up': 'arrow up',
  'down': 'arrow down',
  'left': 'arrow left',
  'right': 'arrow right',
  'pgup': 'page up',
  'pgdn': 'page down',
};

void _initKeys() {
  if (_logicalByName.isNotEmpty) return;
  for (final k in LogicalKeyboardKey.knownLogicalKeys) {
    final n = k.keyLabel.length == 1 ? k.keyLabel.toLowerCase() : k.debugName;
    if (n != null) _logicalByName.putIfAbsent(n.toLowerCase(), () => k);
    final d = k.debugName;
    if (d != null) {
      _logicalByName.putIfAbsent(d.toLowerCase(), () => k);
      // `ArrowDown` as well as `Arrow Down`, as journey files spell it.
      _logicalByName.putIfAbsent(d.toLowerCase().replaceAll(' ', ''), () => k);
    }
  }
  for (final k in PhysicalKeyboardKey.knownPhysicalKeys) {
    final d = k.debugName;
    if (d != null) _physicalByDebug[d.toLowerCase()] = k;
  }
}

/// Parses `ctrl+shift+s` into the modifier keys and the main key. Throws a
/// FormatException on an unknown key name.
({List<LogicalKeyboardKey> mods, LogicalKeyboardKey key}) parseChord(
  String chord,
) {
  _initKeys();
  LogicalKeyboardKey one(String raw) {
    var n = raw.trim().toLowerCase();
    n = _aliases[n] ?? n;
    final k =
        _logicalByName[n] ??
        _logicalByName['key $n'] ??
        _logicalByName['digit $n'];
    if (k == null) throw FormatException('unknown key "$raw"');
    return k;
  }

  final parts = chord.split('+');
  if (chord.endsWith('++')) {
    parts
      ..removeLast()
      ..removeLast()
      ..add('+');
  }
  final keys = [for (final p in parts) one(p)];
  return (mods: keys.sublist(0, keys.length - 1), key: keys.last);
}

Future<void> sendKey(String chord, {bool down = true, bool up = true}) async {
  final c = parseChord(chord);
  final shift = c.mods.any((m) => m.debugName == 'Shift Left');
  final textual = !c.mods.any(
    (m) =>
        m.debugName == 'Control Left' ||
        m.debugName == 'Meta Left' ||
        m.debugName == 'Alt Left',
  );
  void ev(LogicalKeyboardKey k, bool isDown, {bool withChar = false}) {
    final phys = _physicalByDebug[(k.debugName ?? '').toLowerCase()];
    if (phys == null) {
      throw FormatException('no physical key for ${k.debugName}');
    }
    String? ch;
    if (withChar && isDown && textual && k.keyLabel.length == 1) {
      ch = shift ? k.keyLabel.toUpperCase() : k.keyLabel.toLowerCase();
    }
    final stamp = Duration(microseconds: DateTime.now().microsecondsSinceEpoch);
    final event = isDown
        ? KeyDownEvent(
            physicalKey: phys,
            logicalKey: k,
            character: ch,
            timeStamp: stamp,
          )
        : KeyUpEvent(physicalKey: phys, logicalKey: k, timeStamp: stamp);
    // Update the pressed-key state, then deliver to the focus tree the way
    // the key event manager does.
    HardwareKeyboard.instance.handleKeyEvent(event);
    // ignore: deprecated_member_use
    ServicesBinding.instance.keyEventManager.keyMessageHandler?.call(
      // ignore: deprecated_member_use
      KeyMessage([event], null),
    );
  }

  if (down) {
    for (final m in c.mods) {
      ev(m, true);
    }
    ev(c.key, true, withChar: true);
  }
  if (up) {
    ev(c.key, false);
    for (final m in c.mods.reversed) {
      ev(m, false);
    }
  }
}
