import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../board/board.dart';

/// Builds an app's own widget from the `data` of a `part` in the board.
typedef PartBuilder = Widget Function(BuildContext context, Json data);

/// What an app adds to the board: its own widgets by name, and its colours.
class AppParts extends InheritedWidget {
  const AppParts({
    super.key,
    required this.builders,
    required this.profile,
    required super.child,
  });

  final Map<String, PartBuilder> builders;

  /// The screens' theme. The board around them keeps the kit's.
  final ThemeProfile profile;

  static AppParts? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType();

  static ThemeProfile profileOf(BuildContext context) =>
      maybeOf(context)?.profile ?? ThemeProfile.standard;

  @override
  bool updateShouldNotify(AppParts old) =>
      old.builders != builders || old.profile != profile;
}
