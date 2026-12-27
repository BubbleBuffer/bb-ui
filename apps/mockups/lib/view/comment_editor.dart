// Writing a comment, its numbered mark, and what one can do with it.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../board/board_controller.dart';
import '../board/comments.dart';

/// Asks for a comment beside [anchor]; null when nothing is to be kept.
Future<String?> showCommentEditor(
  BuildContext context,
  Rect anchor, {
  String text = '',
}) => showPopover<String>(context, anchor, (_) => _CommentEditor(text));

class _CommentEditor extends StatefulWidget {
  const _CommentEditor(this.text);
  final String text;

  @override
  State<_CommentEditor> createState() => _CommentEditorState();
}

class _CommentEditorState extends State<_CommentEditor> {
  static const _lines = 3, _mostLines = 8;

  late final _text = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MenuSurface(
    width: Widths.dialog,
    // Inside the surface's clip, which would cut the field's focus ring.
    child: Padding(
      padding: const EdgeInsets.all(Space.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          Field(
            fieldKey: const ValueKey('comment-text'),
            controller: _text,
            label: 'Comment',
            minLines: _lines,
            maxLines: _mostLines,
            autofocus: true,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: Space.sm,
            children: [
              const Button.quiet(
                key: ValueKey('comment-cancel'),
                label: 'Cancel',
                intent: DismissIntent(),
              ),
              ValueListenableBuilder(
                valueListenable: _text,
                builder: (context, value, _) => Button.primary(
                  key: const ValueKey('comment-save'),
                  label: 'Save',
                  intent: Run(
                    value.text.trim().isEmpty
                        ? null
                        : () => Navigator.of(context).pop(value.text.trim()),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// The number of a comment on the part it is about.
class CommentMark extends StatelessWidget {
  const CommentMark(this.controller, this.comment, {super.key});

  final BoardController controller;
  final Comment comment;

  @override
  Widget build(BuildContext context) {
    final intent = Run.open(
      () => showPopover<void>(
        context,
        globalRectOf(context),
        (popover) => MenuSurface(
          width: Widths.dialog,
          child: Padding(
            padding: const EdgeInsets.all(Space.md),
            child: CommentCard(
              controller,
              comment,
              onDone: () => Navigator.of(popover).pop(),
            ),
          ),
        ),
      ),
    );
    final key = ValueKey('mark-${comment.number}');
    final label = 'Comment ${comment.number}';
    return comment.resolved
        ? Button.secondary(
            key: key,
            label: '${comment.number}',
            semanticLabel: '$label, resolved',
            size: ControlSize.xs,
            touchTarget: false,
            intent: intent,
          )
        : Button.primary(
            key: key,
            label: '${comment.number}',
            semanticLabel: label,
            size: ControlSize.xs,
            touchTarget: false,
            intent: intent,
          );
  }
}

/// A comment with its text and what one can do with it.
class CommentCard extends StatelessWidget {
  const CommentCard(
    this.controller,
    this.comment, {
    super.key,
    this.onDone,
    this.onShow,
  });

  final BoardController controller;
  final Comment comment;

  /// Called when the comment has changed or is gone.
  final VoidCallback? onDone;

  /// Opens the screen the comment is on.
  final VoidCallback? onShow;

  String get _place {
    final board = controller.board;
    final version = board?.version(comment.version)?.name ?? comment.version;
    final screen =
        board?.screens
            .where((s) => s.id == comment.screen)
            .firstOrNull
            ?.title ??
        comment.screen;
    return '$version, $screen';
  }

  String get _time => comment.time
      .toLocal()
      .toIso8601String()
      .substring(0, 'yyyy-MM-ddTHH:mm'.length)
      .replaceFirst('T', ' ');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final quiet = ts(context.type.uiSmall, c.textSecondary);
    final n = comment.number;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.xxs,
      children: [
        Text('$n · $_place', style: quiet),
        Text(
          comment.text,
          style: ts(
            context.type.ui,
            comment.resolved ? c.textSecondary : c.textPrimary,
          ),
        ),
        Text('${comment.part} · $_time', style: quiet),
        Wrap(
          children: [
            if (onShow case final show?)
              Button.quiet(
                key: ValueKey('show-$n'),
                label: 'Show',
                intent: Run(show),
              ),
            Builder(
              builder: (context) => Button.quiet(
                key: ValueKey('edit-$n'),
                label: 'Edit',
                intent: Run.open(() async {
                  final text = await showCommentEditor(
                    context,
                    globalRectOf(context),
                    text: comment.text,
                  );
                  if (text == null) return;
                  controller.changeComment(comment.copyWith(text: text));
                  onDone?.call();
                }),
              ),
            ),
            Button.quiet(
              key: ValueKey('resolve-$n'),
              label: comment.resolved ? 'Reopen' : 'Resolve',
              intent: Run(() {
                controller.changeComment(
                  comment.copyWith(resolved: !comment.resolved),
                );
                onDone?.call();
              }),
            ),
            Button.quiet(
              key: ValueKey('delete-$n'),
              label: 'Delete',
              intent: Run.open(() async {
                final sure = await showConfirm(
                  context,
                  title: 'Delete comment $n?',
                  confirmLabel: 'Delete',
                  danger: true,
                );
                if (!sure) return;
                controller.deleteComment(comment);
                onDone?.call();
              }),
            ),
          ],
        ),
      ],
    );
  }
}
