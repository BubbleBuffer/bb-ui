// The size a control has when it is not given one.

import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// The default size of the kit's controls, larger for a finger.
extension DefaultControlSize on BuildContext {
  /// A filled or outlined button, and a field beside one.
  ControlSize get blockSize => touch ? ControlSize.xxl : ControlSize.lg;

  /// A quiet or icon-only button.
  ControlSize get quietSize => touch ? ControlSize.lg : ControlSize.sm;
}
