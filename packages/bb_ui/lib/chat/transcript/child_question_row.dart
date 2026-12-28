// ChildQuestionRow: a question a child agent asked its parent (`.cq` in the
// mockup, scene A). It is a quiet inline row, not a card, and not for the
// user: the parent agent answers it. There is no "needs you" treatment here.
//
//   head      the child's task (bold), "asked the agent" (faint) and the
//             status: "Asking parent · 40s", "Answered" or "Cancelled"
//   question  in body type, then the child's suggested options as outline
//             chips (suggestions, not buttons)
//   answered  the reply on a `surface-2` strip, "Agent" or "You"
//   pending   "Waiting for the agent to answer", Open child and, when the
//             backend can take it, Answer yourself
//
// "Answer yourself" opens a small field under the row; Send calls
// [ChildQuestionRow.onAnswer]. Without the callback (the backend lacks the
// capability) the button is not drawn. There is no state for a parent that
// is not running.

import 'dart:async';

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../chat_model.dart';
import '../shared/format.dart';
import '../shared/kit_parts.dart' show KitButton, KitButtonKind;
import '../shared/row_parts.dart';
import '../shared/touch_room.dart';
import '../status/status.dart';
import '../theme/theme.dart';

const Ico _glyphBot = Ico.bot;
const Ico _glyphReply = Ico.reply;

/// The row for [item].
class ChildQuestionRow extends StatefulWidget {
  const ChildQuestionRow(
    this.item, {
    super.key,
    this.now,
    this.onOpenChild,
    this.onAnswer,
    this.initialComposing = false,
  });

  final ChildQuestionItem item;

  /// Replaces the wall clock for the wait time (tests, the gallery).
  final DateTime? now;

  /// Open the child's chat. Gets the child's id.
  final ValueChanged<String>? onOpenChild;

  /// Send the user's answer: `(childId, questionId, text)`. Null leaves
  /// "Answer yourself" out.
  final void Function(String childId, String questionId, String text)? onAnswer;

  /// Starts with the answer field open.
  final bool initialComposing;

  @override
  State<ChildQuestionRow> createState() => _ChildQuestionRowState();
}

class _ChildQuestionRowState extends State<ChildQuestionRow> {
  late bool _composing = widget.initialComposing;
  final _text = TextEditingController();
  final _focus = FocusNode();
  Timer? _tick;

  ChildQuestion get _q => widget.item.question;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
    if (widget.now == null && _q.isPending) {
      _tick = Timer.periodic(const Duration(minutes: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _composing = !_composing);
    if (_composing) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    widget.onAnswer?.call(_q.childId, _q.id, text);
    setState(() => _composing = false);
  }

  String _wait() {
    final now = widget.now ?? DateTime.now();
    final d = now.difference(_q.askedAt);
    final s = d.isNegative ? 0 : d.inSeconds;
    if (s < secondsPerMinute) return '${s < 1 ? 1 : s}s';
    final m = s ~/ secondsPerMinute;
    if (m < minutesPerHour) return '${m}m';
    return '${m ~/ minutesPerHour}h ${twoDigits(m % minutesPerHour)}m';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    final q = _q;
    final compact = sizeClassOf(context).isCompact;
    final task = widget.item.task.isEmpty ? 'A child agent' : widget.item.task;
    final pending = q.isPending;
    final answered = q.state == ChildQuestionState.answered;
    final cancelled = q.state == ChildQuestionState.cancelled;

    final Widget status;
    if (pending) {
      status = StatusMark.askingParent(label: 'Asking parent · ${_wait()}');
    } else if (answered) {
      status = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon20(glyphCheck, size: IconSize.xs, color: t.muted),
          const Gap(Space.xxs),
          Text(
            'Answered',
            style: ts(t.typeScale.uiSmall, t.muted, weight: Weight.strong),
          ),
        ],
      );
    } else {
      status = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon20(glyphCircleX, size: IconSize.xs, color: t.muted),
          const Gap(Space.xxs),
          Text(
            'Cancelled',
            style: ts(t.typeScale.uiSmall, t.muted, weight: Weight.strong),
          ),
        ],
      );
    }

    final note = ts(t.typeScale.uiSmall, t.faint, weight: Weight.regular);
    final canAnswer = widget.onAnswer != null;
    final actions = <Widget>[
      if (widget.onOpenChild != null)
        TouchRoom(
          tall: true,
          child: Button.quiet(
            label: 'Open child',
            icon: Ico.arrowRight,
            color: t.muted,
            size: ControlSize.xs,
            intent: Run(() => widget.onOpenChild!(q.childId)),
          ),
        ),
      if (canAnswer)
        _Expandable(
          expanded: _composing,
          child: TouchRoom(
            tall: true,
            child: Button.quiet(
              label: 'Answer yourself',
              color: t.muted,
              size: ControlSize.xs,
              intent: Run(_toggle),
            ),
          ),
        ),
    ];

    return Semantics(
      container: true,
      label: 'Question from $task to the agent',
      child: Padding(
        padding: const EdgeInsets.only(left: Space.xs),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: t.seam, width: Stroke.bold),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.md,
              Space.hair,
              0,
              Space.hair,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon20(
                            _glyphBot,
                            size: IconSize.xs,
                            color: t.colors.iconSecondary,
                          ),
                          const Gap(Space.sm),
                          Flexible(
                            child: Text(
                              task,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ts(
                                t.typeScale.ui,
                                t.ink,
                                weight: Weight.strong,
                              ),
                            ),
                          ),
                          if (!compact) ...[
                            const Gap(Space.sm),
                            Text(
                              'asked the agent',
                              maxLines: 1,
                              style: ts(
                                t.typeScale.ui,
                                t.faint,
                                weight: Weight.regular,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Gap(Space.sm),
                    status,
                  ],
                ),
                const Gap(Space.xxs),
                Text(q.text, style: ts(t.typeScale.body, t.ink)),
                if (q.options.isNotEmpty) ...[
                  const Gap(Space.xxs),
                  Wrap(
                    spacing: Space.xs,
                    runSpacing: Space.xs,
                    children: [
                      for (final o in q.options)
                        DecoratedBox(
                          decoration: BlockDecoration(
                            borderRadius: Radii.pill,
                            border: Border.all(color: t.seam),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.sm,
                              vertical: Space.hair,
                            ),
                            child: Text(
                              o,
                              style: ts(
                                t.typeScale.uiSmall,
                                t.muted,
                                weight: Weight.regular,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                if (answered && q.answer != null) ...[
                  const Gap(Space.xs),
                  DecoratedBox(
                    decoration: BlockDecoration(
                      color: t.surface2,
                      borderRadius: context.shape.field,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Space.md,
                        vertical: Space.xs,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: Space.xxs),
                            child: Icon20(
                              _glyphReply,
                              size: IconSize.xs,
                              color: t.colors.iconSecondary,
                            ),
                          ),
                          const Gap(Space.sm),
                          Padding(
                            padding: const EdgeInsets.only(top: Space.hair),
                            child: Text(
                              q.answeredBy == AnsweredBy.user ? 'You' : 'Agent',
                              style: ts(
                                t.typeScale.uiSmall,
                                t.muted,
                                weight: Weight.strong,
                              ),
                            ),
                          ),
                          const Gap(Space.sm),
                          Expanded(
                            child: Text(
                              q.answer!,
                              style: ts(t.typeScale.body, t.ink),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (cancelled) ...[
                  const Gap(Space.hair),
                  Padding(
                    padding: const EdgeInsets.only(left: 0),
                    child: Text('The child was cancelled', style: note),
                  ),
                ],
                if (pending) ...[
                  const Gap(Space.hair),
                  if (compact) ...[
                    Text('Waiting for the agent to answer', style: note),
                    if (actions.isNotEmpty)
                      Transform.translate(
                        offset: const Offset(-Space.sm, 0),
                        child: Wrap(children: actions),
                      ),
                  ] else
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: ControlSize.sm.height,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Waiting for the agent to answer',
                              style: note,
                            ),
                          ),
                          ...actions,
                        ],
                      ),
                    ),
                  if (_composing && canAnswer) ...[
                    const Gap(Space.xs),
                    _AnswerField(
                      controller: _text,
                      focusNode: _focus,
                      hint: 'Your answer',
                    ),
                    const Gap(Space.xs),
                    // The note beside the buttons, or above them when
                    // compact.
                    Flex(
                      direction: compact ? Axis.vertical : Axis.horizontal,
                      crossAxisAlignment: compact
                          ? CrossAxisAlignment.end
                          : CrossAxisAlignment.center,
                      spacing: compact ? Space.xs : Space.sm,
                      children: [
                        if (compact)
                          SizedBox(
                            width: double.infinity,
                            child: Text(_answerNote, style: note),
                          )
                        else
                          Expanded(child: Text(_answerNote, style: note)),
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: Space.xs,
                          runSpacing: Space.xxs,
                          children: [
                            KitButton(
                              label: 'Cancel',
                              kind: KitButtonKind.quiet,
                              onTap: _toggle,
                            ),
                            KitButton(
                              label: 'Send',
                              semanticLabel: 'Send answer',
                              kind: KitButtonKind.primary,
                              onTap: _text.text.trim().isEmpty ? null : _send,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Marks a button as one that expands something (`aria-expanded`).
class _Expandable extends StatelessWidget {
  const _Expandable({required this.expanded, required this.child});

  final bool expanded;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Semantics(expanded: expanded, child: child);
}

class _AnswerField extends StatelessWidget {
  const _AnswerField({
    required this.controller,
    required this.focusNode,
    required this.hint,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    return FieldFrame(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.md,
        vertical: Space.sm,
      ),
      child: PlainField(
        controller: controller,
        focusNode: focusNode,
        style: ts(t.typeScale.body, t.ink),
        placeholder: hint,
        semanticLabel: 'Your answer to the child',
        minLines: 2,
        maxLines: 6,
      ),
    );
  }
}

/// The note under the answer field.
const _answerNote =
    'Goes to the child as the answer. The agent is told you answered.';
