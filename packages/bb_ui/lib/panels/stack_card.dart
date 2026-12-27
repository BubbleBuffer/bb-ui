// A card that folds: a coloured edge, a label, a title and a peek line on its
// face; a down-chevron opens the body and the footer. A group stacks paper
// sheets behind its face. Generic: the caller supplies the text and actions.

import 'package:flutter/widgets.dart';

import '../foundation/hover.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../tokens.dart';

/// A folding card. Folded it shows the label, title and [peek]; open it shows
/// [body]. [footer] sits below either state (return null to show nothing).
/// [stacked] draws two sheets behind the face. Open state is internal unless
/// [open] is given, then the caller owns it and [onOpenChanged] reports taps.

/// A chevron's rotation when its section is open.
const _halfTurn = .5;

/// A stack's title wraps to two lines before it ellipsises.
const _titleLines = 2;

class FoldableStackCard extends StatefulWidget {
  const FoldableStackCard({
    super.key,
    required this.edge,
    required this.title,
    this.label,
    this.faceKey,
    this.peek,
    this.body,
    this.footer,
    this.stacked = false,
    this.initiallyOpen = false,
    this.open,
    this.onOpenChanged,
    this.titleMaxLines = _titleLines,
  });

  /// The colour of the left edge.
  final Color edge;

  /// Small text above the title, such as a breadcrumb; one line.
  final String? label;
  final String title;

  /// The caller chooses how many lines the title can occupy.
  final int titleMaxLines;

  /// Key for the fold header, the part that toggles the card.
  final Key? faceKey;

  /// Shown under the title while folded.
  final Widget? peek;

  /// Shown while open, under the face.
  final Widget? body;

  /// Shown under the body in both states when it returns a widget. Gets the
  /// open state so an action can appear only while open.
  final Widget? Function(bool open)? footer;

  /// Two paper sheets behind the face (a group).
  final bool stacked;
  final bool initiallyOpen;

  /// When non-null the caller owns the open state; tapping only reports it.
  final bool? open;
  final ValueChanged<bool>? onOpenChanged;

  @override
  State<FoldableStackCard> createState() => _FoldableStackCardState();
}

class _FoldableStackCardState extends State<FoldableStackCard> {
  late bool _openState = widget.initiallyOpen;

  bool get _isOpen => widget.open ?? _openState;

  void _toggle() {
    final next = !_isOpen;
    if (widget.open == null) setState(() => _openState = next);
    widget.onOpenChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final open = _isOpen;

    final header = Hover(
      key: widget.faceKey,
      radius: Radii.md,
      onTap: _toggle,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.label != null) ...[
                  Text(
                    widget.label!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(ty.uiSmall, c.textTertiary),
                  ),
                  const Gap(Space.hair),
                ],
                Text(
                  widget.title,
                  maxLines: widget.titleMaxLines,
                  overflow: TextOverflow.ellipsis,
                  style: tsDisplay(ty.h3, c.textPrimary),
                ),
                if (!open && widget.peek != null) ...[
                  const Gap(Space.xxs),
                  widget.peek!,
                ],
              ],
            ),
          ),
          const Gap(Space.md),
          Padding(
            padding: const EdgeInsets.only(top: Space.hair),
            child: AnimatedRotation(
              turns: open ? _halfTurn : 0,
              duration: Motion.of(context).standard,
              child: Container(
                width: ControlSize.xs.height,
                height: ControlSize.xs.height,
                alignment: Alignment.center,
                decoration: BlockDecoration(
                  borderRadius: context.shape.ctl,
                  border: Border.all(color: c.edge),
                ),
                child: Icon20(
                  Ico.chevronDown,
                  size: IconSize.xs,
                  color: c.iconSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final body = widget.body;
    final foot = widget.footer?.call(open);
    final below = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (open && body != null)
          Padding(
            padding: const EdgeInsets.only(top: Space.sm),
            child: body,
          ),
        ?foot,
      ],
    );

    final face = BlockCard(
      depth: Blocks.depth,
      borderRadius: context.shape.panel,
      child: BlockClip(
        borderRadius: context.shape.panel,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: Sizes.edge,
              child: ColoredBox(color: widget.edge),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.lg,
                Space.md,
                Space.md,
                Space.md,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  header,
                  // AnimatedSize breaks layout with a zero duration.
                  if (Motion.of(context).reduced)
                    below
                  else
                    AnimatedSize(
                      duration: Motion.standard,
                      curve: Motion.ease,
                      alignment: Alignment.topCenter,
                      child: below,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(
        top: widget.stacked ? Space.md : 0,
        bottom: Space.xs,
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Later children paint on top, so the farthest sheet comes first. A
          // sheet is as tall as the face, so its corners are cut as far and
          // their edges run on in one line.
          if (widget.stacked) ...[
            Positioned(
              top: -Space.md,
              left: Space.md,
              right: Space.md,
              bottom: Space.md,
              child: _PaperSheet(colour: c.bgTertiary, border: c.edge),
            ),
            Positioned(
              top: -Space.xs,
              left: Space.xs,
              right: Space.xs,
              bottom: Space.xs,
              child: _PaperSheet(colour: c.bgSecondary, border: c.edge),
            ),
          ],
          face,
        ],
      ),
    );
  }
}

class _PaperSheet extends StatelessWidget {
  const _PaperSheet({required this.colour, required this.border});
  final Color colour;
  final Color border;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BlockDecoration(
      color: colour,
      borderRadius: context.shape.panel,
      border: Border.all(color: border, width: Stroke.bold),
    ),
  );
}
