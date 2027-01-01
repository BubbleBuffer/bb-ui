// Messages and lines: the user's bubble, the assistant's prose, system and
// notice lines (`.turn-user`, `.bubble`, `.prose` in the mockup).

import 'dart:math' as math;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../../chat_model.dart';
import '../shared/row_parts.dart';
import '../theme/kit_tokens.dart';
import '../theme/theme.dart';
import 'markdown.dart';

/// What the user sent: attached context as chips above, then the bubble,
/// right-aligned.
class UserBubble extends StatefulWidget {
  const UserBubble(this.message, {super.key, this.onRefTap, this.onRewind});

  final UserMessage message;

  /// A context chip was tapped.
  final ValueChanged<KitRef>? onRefTap;

  /// "Rewind from here"; null leaves it out. With a pointer it sits left of the
  /// bubble when there is room, so the layout does not move, and shows while the
  /// pointer is over the message or the action has focus. Without room, and with
  /// touch, it is drawn under the bubble (touch always shows it).
  final VoidCallback? onRewind;

  @override
  State<UserBubble> createState() => _UserBubbleState();
}

/// The width the action needs beside the bubble.
const _rewindRoom = 130.0;

/// The gap between the rewind action and the bubble.
const _rewindGap = 6.0;

/// A prompt longer than this many lines is folded to this many, with "Show
/// more".
const _foldLines = 8;

class _UserBubbleState extends State<UserBubble> {
  bool _hovered = false;
  bool _focused = false;
  bool _expanded = false;

  Widget _rewind(BbTheme t, {required bool visible}) {
    final button = Pressable(
      intent: Run(widget.onRewind),
      control: UserBubble,
      touchTarget: false,
      lift: 0,
      borderRadius: context.shape.ctl,
      padding: const EdgeInsets.symmetric(
        horizontal: Space.xs,
        vertical: Space.hair,
      ),
      semanticLabel: 'Rewind from here',
      builder: (context, state) => Text(
        'Rewind from here',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: ts(t.typeScale.uiSmall, t.muted),
      ),
    );
    return Opacity(
      opacity: visible ? KitAlpha.opaque : 0,
      child: Focus(
        onFocusChange: (focused) => setState(() => _focused = focused),
        child: t.touch
            ? TouchArea(
                minWidth: ControlSize.xl.height,
                minHeight: ControlSize.xl.height,
                child: button,
              )
            : button,
      ),
    );
  }

  /// The prompt's text, folded to [_foldLines] lines when it is longer, with
  /// Show more / Show less.
  Widget _text(BuildContext context, BbTheme t, String text, double width) {
    final toggle = TouchArea(
      minHeight: t.touch ? ControlSize.xl.height : 0,
      child: Pressable(
        intent: Run(() => setState(() => _expanded = !_expanded)),
        control: UserBubble,
        touchTarget: false,
        lift: 0,
        borderRadius: Radii.uneven(Radii.sm),
        padding: const EdgeInsets.symmetric(vertical: Space.xxs),
        semanticLabel: _expanded ? 'Show less' : 'Show more',
        builder: (context, state) => Text(
          _expanded ? 'Show less' : 'Show more',
          style: ts(t.typeScale.uiSmall, t.muted, weight: Weight.strong),
        ),
      ),
    );
    return _folded(
      text,
      ts(t.typeScale.body, t.ink),
      width,
      _expanded,
      toggle,
      context,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    final message = widget.message;
    final touch = t.touch;
    final tapRefs = touch && widget.onRefTap != null;
    final rewind = widget.onRewind != null;
    final chips = message.refs
        .where((r) => r.start == null)
        .toList(growable: false);
    // Asked outside the Align, where the width is the parent's own to give.
    return LayoutBuilder(
      builder: (context, constraints) {
        const bubbleSize = KitSizes.userBubble;
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : bubbleSize.max / bubbleSize.share;
        final max = math.min(bubbleSize.max, width * bubbleSize.share);
        final bubble = ConstrainedBox(
          constraints: BoxConstraints(maxWidth: max),
          child: DecoratedBox(
            decoration: BlockDecoration(
              color: t.surface2,
              borderRadius: context.shape.panel,
              patch: t.colors.attnBg,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.lg,
                vertical: Space.sm,
              ),
              child: _text(context, t, message.text, max - 2 * Space.lg),
            ),
          ),
        );
        final beside =
            rewind &&
            !touch &&
            constraints.hasBoundedWidth &&
            width - max - _rewindGap >= _rewindRoom;
        // Takes the whole width: a parent that centres its child, as the
        // transcript does, would put a short message in the middle.
        return Align(
          alignment: Alignment.centerRight,
          heightFactor: 1,
          child: MouseRegion(
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (chips.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(bottom: tapRefs ? 0 : Space.xs),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: Space.xs,
                      runSpacing: tapRefs ? 0 : Space.xs,
                      children: [
                        for (final ref in chips)
                          _ContextChip(ref: ref, onTap: widget.onRefTap),
                      ],
                    ),
                  ),
                if (!rewind)
                  bubble
                else if (beside)
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: _rewind(t, visible: _hovered || _focused),
                        ),
                      ),
                      const Gap(Space.xs),
                      bubble,
                    ],
                  )
                else ...[
                  bubble,
                  Padding(
                    padding: EdgeInsets.only(top: touch ? 0 : Space.xxs),
                    child: _rewind(t, visible: touch || _hovered || _focused),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// [text] with [toggle] under it when it is longer than [_foldLines] lines.
/// Apart, since the web learns that from its own layout.
Widget _folded(
  String text,
  TextStyle style,
  double width,
  bool expanded,
  Widget toggle,
  BuildContext context,
) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: _foldLines,
  )..layout(maxWidth: math.max(width, 0));
  final long = painter.didExceedMaxLines;
  painter.dispose();
  if (!long) return Text(text, style: style);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        text,
        maxLines: expanded ? null : _foldLines,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
      toggle,
    ],
  );
}

class _ContextChip extends StatelessWidget {
  const _ContextChip({required this.ref, this.onTap});

  final KitRef ref;
  final ValueChanged<KitRef>? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    final tap = onTap;
    final chip = Pressable(
      intent: tap == null ? null : Run(() => tap(ref)),
      control: _ContextChip,
      touchTarget: false,
      lift: 0,
      borderRadius: Radii.pill,
      border: Border.all(color: t.colors.borderSubtle),
      padding: const EdgeInsets.symmetric(
        horizontal: Space.sm,
        vertical: Space.xxs,
      ),
      semanticLabel: ref.label,
      builder: (context, state) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon20(glyphFileText, size: IconSize.xs, color: t.muted),
          const Gap(Space.xxs),
          Flexible(
            child: Text(
              ref.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(t.typeScale.uiSmall, t.muted),
            ),
          ),
        ],
      ),
    );
    return t.touch && tap != null
        ? TouchArea(
            minWidth: ControlSize.xl.height,
            minHeight: ControlSize.xl.height,
            child: chip,
          )
        : chip;
  }
}

/// The assistant's prose, rendered by [renderer].
class AssistantProse extends StatelessWidget {
  const AssistantProse(
    this.message, {
    super.key,
    this.renderer = const LeanMarkdownRenderer(),
    this.onLinkTap,
    this.onPathTap,
  });

  final AssistantMessage message;
  final MarkdownRenderer renderer;
  final ValueChanged<String>? onLinkTap;

  /// An inline code span that is a file path was pressed: its path and line.
  final void Function(String path, int? line)? onPathTap;

  @override
  Widget build(BuildContext context) {
    final prose = renderer.build(
      context,
      message.markdown,
      streaming: message.streaming,
      onLinkTap: onLinkTap,
    );
    final tap = onPathTap;
    return tap == null ? prose : PathTapScope(onPathTap: tap, child: prose);
  }
}

/// A system line: small, centred, faint ("Context compacted").
class SystemLineView extends StatelessWidget {
  const SystemLineView(this.line, {super.key});

  final SystemLine line;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.hair),
      child: Text(
        line.text,
        textAlign: TextAlign.center,
        style: ts(t.typeScale.uiSmall, t.faint),
      ),
    );
  }
}

/// A notice line: an icon and text in the tone's ink. Only success and
/// danger carry an icon; info is muted text and warning uses the attention
/// ink (the warm accent stays with "needs you").
class NoticeLineView extends StatelessWidget {
  const NoticeLineView(this.line, {super.key});

  final NoticeLine line;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    final ink = switch (line.tone) {
      NoticeTone.info => t.muted,
      NoticeTone.success => t.constructiveInk,
      NoticeTone.warning => t.attentionInk,
      NoticeTone.danger => t.dangerInk,
    };
    final glyph = switch (line.tone) {
      NoticeTone.success => glyphCircleCheck,
      NoticeTone.danger => glyphCircleX,
      _ => null,
    };
    return Semantics(
      container: true,
      label: line.text,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (glyph != null)
            Padding(
              padding: const EdgeInsets.only(top: Space.hair, right: Space.xs),
              child: Icon20(glyph, size: IconSize.xs, color: ink),
            ),
          Expanded(
            child: Text(
              line.text,
              style: ts(t.typeScale.uiSmall, ink, weight: Weight.strong),
            ),
          ),
        ],
      ),
    );
  }
}
