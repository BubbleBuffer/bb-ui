import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/pressable.dart';
import '../tokens.dart';

/// A small block for a card's foot, filled with the accent when [main]. With no enabled Action for [intent] it is inert.
class FooterAction extends StatelessWidget {
  const FooterAction({
    super.key,
    required this.label,
    required this.intent,
    this.main = false,
  });
  final String label;
  final Intent intent;
  final bool main;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final control = Pressable(
      intent: intent,
      control: runtimeType,
      controlKey: key,
      label: label,
      touchTarget: false,
      radius: Radii.md,
      border: Border.all(color: c.edge, width: Stroke.regular),
      depth: Space.hair,
      background: main ? c.accent : c.bgElevated,
      hoverBackground: main ? c.accentHover : null,
      pressedBackground: main ? c.accentHover : null,
      padding: const EdgeInsets.symmetric(
        horizontal: Space.md,
        vertical: Space.xxs,
      ),
      builder: (context, _) => Text(
        label,
        style: ts(context.type.uiSmall, main ? c.accentInk : c.textPrimary),
      ),
    );
    return Opacity(
      opacity: intentHandler(context, intent) == null ? Alpha.muted : 1,
      child: control,
    );
  }
}
