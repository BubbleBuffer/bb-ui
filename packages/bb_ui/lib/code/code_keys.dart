// The row of keys above a phone's keyboard, for the signs code is full of.

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../devices/keys.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../tokens.dart';

class CodeKeys extends StatelessWidget {
  const CodeKeys({
    super.key,
    required this.signs,
    required this.onSign,
    required this.onIndent,
    required this.onOutdent,
    required this.onMove,
  });
  final List<String> signs;
  final ValueChanged<String> onSign;
  final VoidCallback onIndent, onOutdent;

  /// Moves the caret back or on by a character.
  final ValueChanged<int> onMove;

  @override
  Widget build(BuildContext context) {
    Widget key(
      Ico icon,
      String label,
      VoidCallback run, {
      bool repeats = false,
    }) => KeyButton(
      icon: icon,
      semanticLabel: label,
      repeats: repeats,
      intent: Run(run),
    );
    final keys = [
      key(Ico.indent, 'Indent', onIndent),
      key(Ico.arrowLeft, 'Left', () => onMove(-1), repeats: true),
      key(Ico.arrowRight, 'Right', () => onMove(1), repeats: true),
      for (final sign in signs)
        KeyButton(label: sign, intent: Run(() => onSign(sign))),
      key(Ico.outdent, 'Outdent', onOutdent),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(Space.xs),
      child: Row(
        children: [
          for (final (i, key) in keys.indexed) ...[
            if (i > 0) const Gap(Space.xs),
            key,
          ],
        ],
      ),
    );
  }
}
