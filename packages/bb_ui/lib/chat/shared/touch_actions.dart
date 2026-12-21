// How a chat widget places a control that only runs a closure it was given: a
// LocalIntent, answered here, with room for a finger on touch.

import 'package:bb_ui/bb_ui.dart' show ControlSize, TouchArea;
import 'package:flutter/widgets.dart';

import '../../foundation/local_intent.dart';
import '../theme/theme.dart';

/// [LocalActions] around a control in the chat. By touch the child is at
/// least `ControlSize.md` tall; with [tall] it keeps its drawn size and takes
/// taps in an area `ControlSize.xl` tall around it.
class TouchActions extends StatelessWidget {
  const TouchActions({
    super.key,
    this.enabled = true,
    this.tall = false,
    required this.child,
  });

  /// False draws the controls below disabled.
  final bool enabled;

  /// Whether the transcript's text actions take taps in a 44 dp area on touch.
  /// Off, the child is at least `ControlSize.md` tall (rows with a fixed
  /// height).
  final bool tall;

  final Widget child;

  @override
  Widget build(BuildContext context) => LocalActions(
    enabled: enabled,
    child: context.bb.touch
        ? (tall
              ? TouchArea(minHeight: ControlSize.xl.height, child: child)
              : ConstrainedBox(
                  constraints: BoxConstraints(minHeight: ControlSize.md.height),
                  child: child,
                ))
        : child,
  );
}
