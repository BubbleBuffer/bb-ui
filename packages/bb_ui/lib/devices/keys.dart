// Keys on the screen, for what an on-screen keyboard does not have: function
// keys, arrows and modifiers for another machine.

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/control_size.dart';
import '../foundation/pressable.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../tokens.dart';

/// How long a key is held before it repeats, and how often it does then.
const _repeatDelay = Duration(milliseconds: 350);
const _repeatEvery = Duration(milliseconds: 40);

/// The state of a modifier key a person taps instead of holding it down.
enum KeyLatch {
  /// Not pressed.
  off,

  /// Goes along with the next key, and is off after it.
  once,

  /// Stays down until it is tapped again.
  locked;

  /// What a tap makes of it: off, once, locked, and off again.
  KeyLatch get tapped => switch (this) {
    off => once,
    once => locked,
    locked => off,
  };

  /// What a long press makes of it: locked at once, or off.
  KeyLatch get longPressed => this == locked ? off : locked;
}

/// One key: a [label] ("F5") or an [icon] (an arrow).
///
/// A tap runs [intent]. A key that [repeats] runs it when the finger comes
/// down, and again and again until it lifts. [release], if there is one, runs
/// once when the key is let go, so an app can hold the same key down on another
/// machine. It always comes after a press, also when the key goes away or is
/// switched off under the finger. A screen reader or the Enter key presses it
/// once and lets go.
///
/// Like every key here, it leaves the keyboard focus alone: a text field keeps
/// it, and the on-screen keyboard stays open.
class KeyButton extends StatefulWidget {
  const KeyButton({
    super.key,
    this.label,
    this.icon,
    this.semanticLabel,
    required this.intent,
    this.repeats = false,
    this.release,
  }) : assert(label != null || icon != null, 'a key needs a label or an icon'),
       assert(
         icon == null || label != null || semanticLabel != null,
         'a key with only an icon needs a semanticLabel',
       );
  final String? label;

  /// Drawn instead of the label.
  final Ico? icon;

  /// Read instead of the label ("Page down" for "PgDn").
  final String? semanticLabel;

  /// What a press does. With no enabled Action for it the key is disabled.
  final Intent intent;

  /// Whether it repeats while it is held.
  final bool repeats;

  /// What letting go does.
  final Intent? release;

  @override
  State<KeyButton> createState() => _KeyButtonState();
}

class _KeyButtonState extends State<KeyButton> {
  Timer? _timer;
  int? _pointer;
  VoidCallback? _press, _release;

  bool get _holds => widget.repeats || widget.release != null;

  void _down(PointerDownEvent event) {
    final press = _press;
    if (_pointer != null || press == null) return;
    if (event.buttons & kPrimaryButton == 0) return;
    setState(() => _pointer = event.pointer);
    _release = lastingHandler(context, widget.release);
    if (widget.repeats) {
      _timer = Timer(_repeatDelay, () {
        _press?.call();
        _timer = Timer.periodic(_repeatEvery, (_) => _press?.call());
      });
    }
    press();
  }

  /// Ends the hold; the release that is still owed.
  VoidCallback? _end() {
    _timer?.cancel();
    _timer = null;
    _pointer = null;
    final release = _release;
    _release = null;
    return release;
  }

  void _up(PointerEvent event) {
    if (event.pointer != _pointer) return;
    final release = _end();
    if (mounted) setState(() {});
    release?.call();
  }

  void _endLater() {
    final release = _end();
    if (release == null) return;
    // The tree is being built or taken down; the app may want to rebuild.
    WidgetsBinding.instance.addPostFrameCallback((_) => release());
  }

  @override
  void dispose() {
    _endLater();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _press = intentHandler(context, widget.intent);
    if (_press == null && _pointer != null) _endLater();
    final face = _KeyFace(
      control: KeyButton,
      controlKey: widget.key,
      label: widget.label,
      icon: widget.icon,
      semanticLabel: widget.semanticLabel,
      intent: widget.intent,
      pushed: _pointer != null,
      wrapHandler: widget.release == null
          ? null
          : (press) => () {
              final release = lastingHandler(context, widget.release);
              press();
              release?.call();
            },
    );
    if (!_holds) return face;
    // The finger belongs to the key from the start: nothing scrolls under a
    // held key, and it stays down when the finger moves a little.
    return RawGestureDetector(
      excludeFromSemantics: true,
      gestures: {
        EagerGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
              EagerGestureRecognizer.new,
              (_) {},
            ),
      },
      child: Listener(
        onPointerDown: _down,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: face,
      ),
    );
  }
}

/// A modifier key a person taps before the key it goes with. [value] is off,
/// on for the next key, or locked. A tap goes to the next of the three, and a
/// long press locks it at once; [intent] gets the new value. The app sets it
/// back to [KeyLatch.off] once a key has taken a [KeyLatch.once] along.
///
/// The state shows in the shape too, not only in the colour: a dot under the
/// label for the next key, a bar and a key that stays pushed in while locked.
class LatchKey extends StatelessWidget {
  const LatchKey({
    super.key,
    required this.label,
    this.semanticLabel,
    required this.value,
    required this.intent,
  });
  final String label;

  /// Read instead of the label ("Control" for "Ctrl").
  final String? semanticLabel;
  final KeyLatch value;

  /// The Intent for a new value.
  final Intent Function(KeyLatch value) intent;

  @override
  Widget build(BuildContext context) {
    final name = semanticLabel ?? label;
    final lock = intentHandler(context, intent(value.longPressed));
    return _KeyFace(
      control: LatchKey,
      controlKey: key,
      label: label,
      semanticLabel: switch (value) {
        KeyLatch.off => name,
        KeyLatch.once => '$name, next key only',
        KeyLatch.locked => '$name, locked',
      },
      intent: intent(value.tapped),
      latch: value,
      pushed: value == KeyLatch.locked,
      onLongPress: lock == null
          ? null
          : () {
              Feedback.forLongPress(context);
              lock();
            },
    );
  }
}

/// How every key looks.
class _KeyFace extends StatelessWidget {
  const _KeyFace({
    required this.control,
    required this.controlKey,
    required this.label,
    this.icon,
    required this.semanticLabel,
    required this.intent,
    required this.pushed,
    this.latch,
    this.wrapHandler,
    this.onLongPress,
  });
  final Type control;
  final Key? controlKey;
  final String? label, semanticLabel;
  final Ico? icon;
  final Intent intent;
  final bool pushed;

  /// Null for a key that has no states.
  final KeyLatch? latch;
  final VoidCallback Function(VoidCallback handler)? wrapHandler;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final latch = this.latch;
    final live = intentHandler(context, intent) != null;
    final (fill, ink) = switch (latch) {
      _ when !live => (c.bgTertiary, c.textDisabled),
      KeyLatch.once => (c.textPrimary, c.bgPrimary),
      KeyLatch.locked => (c.accent, c.onAccent),
      _ => (pushed ? c.bgPressed : c.bgPrimary, c.textPrimary),
    };
    const border = Stroke.bold;
    final height = context.blockSize.height;
    return TextFieldTapRegion(
      child: Pressable(
        intent: intent,
        control: control,
        controlKey: controlKey,
        label: label,
        semanticLabel: semanticLabel,
        icon: icon,
        toggled: latch == null ? null : latch != KeyLatch.off,
        // A pad gives its keys their size.
        touchTarget: false,
        background: fill,
        hoverBackground: latch == null || latch == KeyLatch.off ? null : fill,
        pressedBackground: latch == null || latch == KeyLatch.off ? null : fill,
        border: Border.all(color: live ? c.edge : c.thread, width: border),
        depth: Blocks.depth,
        held: pushed || !live,
        padding: const EdgeInsets.symmetric(horizontal: Space.xxs),
        wrapHandler: wrapHandler,
        onLongPress: onLongPress,
        builder: (context, _) => ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: height - 2 * border - 2 * Space.xxs,
            minHeight: height - 2 * border - Blocks.depth,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon case final icon?)
                  Icon20(icon, size: IconSize.md, color: ink)
                else
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label!,
                      maxLines: 1,
                      style: ts(
                        context.type.uiSmall,
                        ink,
                        weight: Weight.strong,
                        mono: true,
                      ),
                    ),
                  ),
                if (latch != null) ...[
                  const Gap(Space.hair),
                  Container(
                    width: latch == KeyLatch.locked
                        ? Sizes.latchBar
                        : Sizes.latchDot,
                    height: Sizes.latchDot,
                    decoration: latch == KeyLatch.off
                        ? null
                        : BoxDecoration(
                            color: ink,
                            borderRadius: BorderRadius.circular(
                              Sizes.latchDot / 2,
                            ),
                          ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rows of keys ([KeyButton], [LatchKey]) that share the width evenly, so the
/// keys of a row are equally wide and longer rows have narrower keys. Null
/// leaves the place of a key empty.
class KeyPad extends StatelessWidget {
  const KeyPad({super.key, required this.rows});
  final List<List<Widget?>> rows;

  @override
  Widget build(BuildContext context) => TextFieldTapRegion(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.xxs,
      children: [
        for (final row in rows)
          Row(
            spacing: Space.xxs,
            children: [
              for (final key in row)
                Expanded(child: key ?? const SizedBox.shrink()),
            ],
          ),
      ],
    ),
  );
}

/// Four arrows in a cross, with room for a key in the middle and at each
/// corner. The arrows repeat while they are held.
class ArrowPad extends StatelessWidget {
  const ArrowPad({
    super.key,
    required this.intent,
    this.release,
    this.center,
    this.topLeft,
    this.topRight,
    this.bottomLeft,
    this.bottomRight,
  });

  /// What an arrow does when it is pressed, and each time it repeats.
  final Intent Function(AxisDirection arrow) intent;

  /// What letting go of an arrow does (see [KeyButton.release]).
  final Intent Function(AxisDirection arrow)? release;
  final Widget? center, topLeft, topRight, bottomLeft, bottomRight;

  Widget _arrow(AxisDirection arrow) => KeyButton(
    icon: switch (arrow) {
      AxisDirection.up => Ico.arrowUp,
      AxisDirection.right => Ico.arrowRight,
      AxisDirection.down => Ico.arrowDown,
      AxisDirection.left => Ico.arrowLeft,
    },
    semanticLabel: switch (arrow) {
      AxisDirection.up => 'Up',
      AxisDirection.right => 'Right',
      AxisDirection.down => 'Down',
      AxisDirection.left => 'Left',
    },
    intent: intent(arrow),
    release: release?.call(arrow),
    repeats: true,
  );

  @override
  Widget build(BuildContext context) {
    final rows = [
      [topLeft, _arrow(AxisDirection.up), topRight],
      [_arrow(AxisDirection.left), center, _arrow(AxisDirection.right)],
      [bottomLeft, _arrow(AxisDirection.down), bottomRight],
    ];
    return TextFieldTapRegion(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.xxs,
        children: [
          for (final row in rows)
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: Space.xxs,
              children: [
                for (final key in row)
                  SizedBox(
                    width: Sizes.arrowKeyWidth,
                    height: Sizes.arrowKeyHeight,
                    child: key,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
