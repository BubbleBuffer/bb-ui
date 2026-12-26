// Room for a finger around the small text actions of the chat.

import 'package:bb_ui/bb_ui.dart' show ControlSize, TouchArea;
import 'package:flutter/widgets.dart';

import '../theme/theme.dart';

/// Room around a control in the chat. By touch the child is at least
/// `ControlSize.md` tall; with [tall] it keeps its drawn size and takes taps in
/// an area `ControlSize.xl` tall around it.
class TouchRoom extends StatelessWidget {
  const TouchRoom({super.key, this.tall = false, required this.child});

  /// Whether the transcript's text actions take taps in a 44 dp area on touch.
  /// Off, the child is at least `ControlSize.md` tall (rows with a fixed
  /// height).
  final bool tall;

  final Widget child;

  @override
  Widget build(BuildContext context) => !context.bb.touch
      ? child
      : tall
      ? TouchArea(minHeight: ControlSize.xl.height, child: child)
      : ConstrainedBox(
          constraints: BoxConstraints(minHeight: ControlSize.md.height),
          child: child,
        );
}
