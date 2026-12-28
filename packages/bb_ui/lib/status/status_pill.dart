// A short status label: a dot (or ring) and a word in a pill.

import 'package:flutter/widgets.dart';

import '../icons/icons.dart';
import '../tokens.dart';
import '../layout/layout.dart';

/// What a [StatusPill] reports. The word always says it; the mark and colour
/// only repeat it.
enum StatusKind {
  /// Reachable now: a filled dot.
  online,

  /// Not reachable: an empty ring.
  offline,

  /// Doing the host's job right now: a dot in the grounding colour.
  active,

  /// Needs the person's attention: the attention tint.
  attention,

  /// Failed or refused: the danger tint.
  danger,

  /// Went well: the constructive tint.
  positive,

  /// No mark of its own.
  neutral,
}

/// A status in a pill: "Online", "Offline", "Hosting", "1 request".
///
/// With [icon] the pill leads with that glyph, in the kind's mark colour,
/// instead of the dot or ring.
///
/// Pills are for statuses only; use a button for anything that acts.
class StatusPill extends StatelessWidget {
  const StatusPill(
    this.label, {
    super.key,
    this.kind = StatusKind.neutral,
    this.icon,
    this.tone = Tone.neutral,
  });
  final String label;
  final StatusKind kind;

  /// A glyph before the label, replacing the kind's dot or ring.
  final Ico? icon;

  /// The colour behind the quiet kinds. The kinds with a colour of their own
  /// (attention, danger, positive) keep it.
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = c.palette;
    // On a dark bar the hover tint is nearly invisible, so the quiet kinds
    // fill with a wash of the ink colour there.
    final quiet = c.dark
        ? c.textPrimary.withValues(alpha: Alpha.tint)
        : c.bgHover;
    final (Color fill, Color ink, Color mark) = switch (kind) {
      StatusKind.online => (quiet, c.textSecondary, p.statusDoneMark),
      StatusKind.offline => (quiet, c.textSecondary, c.textTertiary),
      StatusKind.active => (quiet, c.textSecondary, p.spaceMoss),
      StatusKind.attention => (
        c.statusFill(p.statusNeedsYouBg),
        p.statusNeedsYouInk,
        p.statusNeedsYouMark,
      ),
      StatusKind.danger => (c.statusFill(p.danger), c.onDanger, p.dangerInk),
      StatusKind.positive => (
        c.statusFill(p.constructive),
        c.onOk,
        p.constructiveInk,
      ),
      StatusKind.neutral => (quiet, c.textSecondary, c.textTertiary),
    };
    final t = tone == Tone.neutral ? null : c.tone(tone);
    final toned =
        t != null &&
        switch (kind) {
          StatusKind.attention ||
          StatusKind.danger ||
          StatusKind.positive => false,
          _ => true,
        };
    final plain = kind == StatusKind.neutral || kind == StatusKind.offline;
    return Container(
      constraints: const BoxConstraints(minHeight: Sizes.pill),
      padding: const EdgeInsets.symmetric(horizontal: Space.sm),
      decoration: BlockDecoration(
        color: toned ? t.fill : fill,
        borderRadius: Radii.pill,
        border: Border.all(color: c.edge, width: Stroke.regular),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon20(
              icon!,
              size: IconSize.sm,
              color: toned && plain ? t.quiet : mark,
            ),
            const Gap(Space.xs),
          ] else if (kind != StatusKind.neutral) ...[
            _Mark(
              color: toned && plain ? t.quiet : mark,
              ring: kind == StatusKind.offline,
            ),
            const Gap(Space.xs),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(
                context.type.uiSmall,
                toned ? t.ink : ink,
                weight: Weight.strong,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.color, required this.ring});
  final Color color;
  final bool ring;

  @override
  Widget build(BuildContext context) => Container(
    width: Sizes.dot,
    height: Sizes.dot,
    decoration: BlockDecoration(
      shape: BoxShape.circle,
      color: ring ? null : color,
      border: ring ? Border.all(color: color, width: Stroke.regular) : null,
    ),
  );
}
