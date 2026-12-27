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
    return Padding(
      padding: const EdgeInsets.all(Space.xs),
      child: Row(
        children: [
          key(Ico.outdent, 'Outdent', onOutdent),
          const Gap(Space.xs),
          key(Ico.indent, 'Indent', onIndent),
          const Gap(Space.xs),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (i, sign) in signs.indexed) ...[
                    if (i > 0) const Gap(Space.xs),
                    KeyButton(label: sign, intent: Run(() => onSign(sign))),
                  ],
                ],
              ),
            ),
          ),
          const Gap(Space.xs),
          key(Ico.arrowLeft, 'Left', () => onMove(-1), repeats: true),
          const Gap(Space.xs),
          key(Ico.arrowRight, 'Right', () => onMove(1), repeats: true),
        ],
      ),
    );
  }
}
