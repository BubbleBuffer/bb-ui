// The label above a control that is not a Field and the hint and error below it.

import 'dart:ui' show SemanticsValidationResult;

import 'package:flutter/widgets.dart';

import 'field_box.dart';

/// A [label] above a control that is not a `Field`, with a [hint] and an [error]
/// below it, set as `Field` sets its own:
///
/// ```dart
/// Labelled(
///   label: 'Theme',
///   hint: 'Follows the system until you pick one',
///   child: Segmented(value: theme, options: themes, intent: setTheme),
/// )
/// ```
///
/// A screen reader hears [label], [hint] and [error] as the name of the group
/// the [child] is in. The [child] gets the full width; put one that keeps its
/// own width in an `Align`.
class Labelled extends StatelessWidget {
  const Labelled({
    super.key,
    required this.label,
    required this.child,
    this.hint,
    this.error,
    this.keepHint = false,
  });

  /// The control's name, above it.
  final String label;
  final Widget child;

  /// Help with the choice, below the control.
  final String? hint;

  /// What is wrong, below the control in place of the [hint]. A screen reader
  /// announces it.
  final String? error;

  /// Keeps the [hint] while there is an [error], which then stands below it.
  final bool keepHint;

  @override
  Widget build(BuildContext context) {
    final below = Below(hint, error, keepHint: keepHint);
    return LabelledColumn(
      label: label,
      below: below,
      child: Semantics(
        key: const ValueKey(Labelled),
        container: true,
        explicitChildNodes: true,
        label: label,
        hint: below.spoken,
        validationResult: error == null
            ? SemanticsValidationResult.none
            : SemanticsValidationResult.invalid,
        child: child,
      ),
    );
  }
}
