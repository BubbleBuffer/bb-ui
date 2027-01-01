// The hands on the web. A finger on the cat keeps the page still while it
// strokes; beside it, and everywhere else, the page scrolls as ever.
import 'dart:async';

import 'package:bb_web_core/web.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'mascot_hands.dart';
import 'mascot_model.dart';

Widget webMascotHands(BuildContext context, MascotHands widget) =>
    _WebHands(widget);

class _WebHands extends StatefulWidget {
  const _WebHands(this.hands);
  final MascotHands hands;

  @override
  State<_WebHands> createState() => _WebHandsState();
}

class _WebHandsState extends State<_WebHands> {
  int? _pointer;
  Offset _from = Offset.zero;
  Timer? _hold;
  var _held = false, _stroked = false, _cat = false;

  /// The hand moved off before it held anything: it is let go and no tap.
  var _gone = false;

  /// How far a mouse moves before it no longer holds or taps, and a finger.
  static const _mouseSlop = 1.0, _fingerSlop = 18.0;

  void _down(PointerDownEvent event) {
    if (_pointer != null || event.buttons != kPrimaryButton) return;
    _held = _stroked = _gone = false;
    // A hold and a let go are heard beside the cat too, a stroke only on it.
    _cat = widget.hands.onCat();
    _pointer = event.pointer;
    _from = event.position;
    _hold = Timer(kLongPressTimeout, () {
      _held = true;
      widget.hands.onHold();
    });
    // Wherever it goes from here.
    GestureBinding.instance.pointerRouter.addGlobalRoute(_route);
  }

  void _route(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent && !_stroked && !_gone) {
      final moved = (event.position - _from).distance;
      final mouse = event.kind == PointerDeviceKind.mouse;
      if (_cat || _held) {
        if (moved > MascotModel.strokeSlop(mouse: !_held && mouse)) {
          _stroked = true;
          _hold?.cancel();
          widget.hands.onStroke();
        }
      } else if (moved > (mouse ? _mouseSlop : _fingerSlop)) {
        _gone = true;
        _hold?.cancel();
        widget.hands.onLetGo();
      }
    }
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _stop();
      if (!_gone) widget.hands.onLetGo();
    }
  }

  void _stop() {
    _hold?.cancel();
    if (_pointer != null)
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_route);
    _pointer = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _down,
    child: Merge(
      css: const {
        'touch-action': 'manipulation',
        'user-select': 'none',
        '-webkit-user-select': 'none',
        '-webkit-touch-callout': 'none',
      },
      on: {
        'touchmove': (event) {
          if (_pointer != null && _cat) keepFocus(event);
        },
        // The press of a hand that held, stroked or moved off is no tap.
        'click': (event) {
          if (!_held && !_stroked && !_gone) widget.hands.onTap();
        },
        'contextmenu': (event) {
          if (_pointer != null) keepFocus(event);
        },
      },
      child: widget.hands.child,
    ),
  );
}
