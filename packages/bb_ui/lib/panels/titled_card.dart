import 'package:flutter/widgets.dart';

import '../icons/icons.dart';
import '../layout/layout.dart';
import '../layout/lines.dart';
import '../tokens.dart';

/// A card with a [title] and the rows that belong to it (`SettingsRow`,
/// `SliderRow`, `PropertyRow`), with a hairline between them.
class TitledCard extends StatelessWidget {
  const TitledCard({
    super.key,
    required this.title,
    required this.children,
    this.icon,
    this.action,
    this.tone = Tone.neutral,
    this.divided = true,
  });
  final String title;
  final List<Widget> children;

  /// Before the title.
  final Ico? icon;

  /// At the end of the title's line, such as a `Button.quiet`.
  final Widget? action;

  /// The card's colour.
  final Tone tone;

  /// Whether there is a hairline between the rows.
  final bool divided;

  @override
  Widget build(BuildContext context) => BlockCard(
    tone: tone,
    padding: const EdgeInsets.fromLTRB(Space.lg, Space.md, Space.lg, Space.md),
    child: Builder(
      builder: (context) {
        final c = context.colors;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Icon20(icon!, size: IconSize.md, color: c.iconPrimary),
                  const Gap(Space.sm),
                ],
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: tsDisplay(
                        context.type.h3,
                        c.textPrimary,
                        weight: Weight.displayStrong,
                      ),
                    ),
                  ),
                ),
                if (action != null) ...[const Gap(Space.md), action!],
              ],
            ),
            const Gap(Space.xs),
            for (final (i, child) in children.indexed) ...[
              if (divided && i > 0) const HLine(),
              child,
            ],
          ],
        );
      },
    ),
  );
}
