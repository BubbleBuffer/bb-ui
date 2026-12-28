import 'package:flutter/widgets.dart';

/// Lets the labels of the buttons in [child] take a second line, for a layout
/// that gives them a row of their own when they do not fit next to each other.
/// Such a layout does not know that before it has measured them.
class TwoLineLabels extends InheritedWidget {
  const TwoLineLabels({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TwoLineLabels>() != null;

  @override
  bool updateShouldNotify(TwoLineLabels oldWidget) => false;
}
