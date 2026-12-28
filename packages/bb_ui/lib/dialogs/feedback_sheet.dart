// The feedback sheet: what happened, the screenshot, the exact text that goes
// with it, and Send. The app brings the contents and does the sending.

import 'dart:typed_data';

import 'package:flutter/services.dart' show TextCapitalization;
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../choices/settings_controls.dart';
import '../choices/stacks_checkbox.dart';
import '../fields/field.dart';
import '../foundation/pressable.dart';
import '../icons/icons.dart';
import '../status/feedback.dart';
import '../status/spinner.dart';
import '../tokens.dart';
import 'modal.dart';
import 'sheet.dart';

/// What a person sends from a [FeedbackSheet].
class FeedbackMessage {
  const FeedbackMessage({
    required this.text,
    required this.details,
    this.screenshot,
    this.kind = 0,
    this.attachment,
  });

  /// What they typed, as they typed it: run it through your filter.
  final String text;

  /// The details, exactly as the sheet showed them.
  final String details;

  /// The screenshot; null when there was none or it was removed.
  final Uint8List? screenshot;

  /// The index of the picked kind; 0 when the sheet had none.
  final int kind;

  /// The attachment's text, exactly as the sheet showed it; null when it was
  /// not ticked.
  final String? attachment;
}

/// Something more a person may add to their feedback, off until they tick it.
class FeedbackAttachment {
  const FeedbackAttachment({
    required this.label,
    required this.title,
    required this.load,
  });

  /// The checkbox: `Attach the last 20 messages`.
  final String label;

  /// The heading its text folds under: `Messages`.
  final String title;

  /// Reads the text when the box is ticked. When this throws, the sheet says so
  /// and the box stays empty.
  final Future<String> Function() load;
}

/// Shows a [FeedbackSheet]: a bottom sheet on a compact screen, a centred panel
/// elsewhere. Take the screenshot before you call this. Completes with true
/// once [onSend] has succeeded, and with false when the person closed it, also
/// when it was still sending.
///
/// ```dart
/// final sent = await showFeedbackSheet(
///   context,
///   screenshot: png,
///   details: redactText(diagnostics),
///   onSend: (message) => upload(message.text, message.screenshot, message.details),
/// );
/// ```
///
/// The parameters are those of [FeedbackSheet].
Future<bool> showFeedbackSheet(
  BuildContext context, {
  required String details,
  required Future<void> Function(FeedbackMessage message) onSend,
  Uint8List? screenshot,
  List<String> kinds = const [],
  FeedbackAttachment? attachment,
  Pattern? mark,
  String sendLabel = 'Send',
  String failure = FeedbackSheet.defaultFailure,
  bool? autofocus,
}) async {
  final compact = context.windowSizeClass.isCompact;
  Widget sheet(BuildContext context) => FeedbackSheet(
    details: details,
    onSend: onSend,
    screenshot: screenshot,
    kinds: kinds,
    attachment: attachment,
    mark: mark,
    sendLabel: sendLabel,
    failure: failure,
    autofocus: autofocus,
    panel: !compact,
  );
  final sent = compact
      ? await showSheet<bool>(context, sheet)
      : await showModalPanel<bool>(
          context,
          sheet,
          width: Widths.sheet,
          shrink: true,
        );
  return sent ?? false;
}

/// Where a person writes feedback; [showFeedbackSheet] opens it. It pops with
/// true once [onSend] has succeeded.
///
/// Send needs some text or a screenshot. It shows busy while [onSend] is at
/// work. When that throws, the sheet stays open with everything in it and shows
/// [failure], so log the reason yourself.
class FeedbackSheet extends StatefulWidget {
  const FeedbackSheet({
    super.key,
    required this.details,
    required this.onSend,
    this.screenshot,
    this.kinds = const [],
    this.attachment,
    this.mark,
    this.sendLabel = 'Send',
    this.failure = defaultFailure,
    this.panel = false,
    this.autofocus,
  });

  static const defaultFailure = 'Your feedback was not sent. Try again.';

  /// The text that goes with the feedback, folded under "Diagnostics". The
  /// sheet changes nothing in it: filter it before.
  final String details;
  final Future<void> Function(FeedbackMessage message) onSend;

  /// The picture to send along, as PNG or another format Flutter reads. The
  /// person can take it out and put it back.
  final Uint8List? screenshot;

  /// What the feedback can be, such as `Bug` and `Idea`; the first is picked.
  /// Empty shows no choice.
  final List<String> kinds;

  /// Something more to offer, or null.
  final FeedbackAttachment? attachment;

  /// Highlighted in the texts that are sent: what your filter puts in place of
  /// a secret.
  final Pattern? mark;

  /// The button that sends: `Save` where nothing leaves the device.
  final String sendLabel;

  /// What the sheet says when [onSend] throws.
  final String failure;

  /// Whether it is drawn for a centred panel instead of a bottom sheet.
  final bool panel;

  /// Whether the text field has the focus from the start. Null: only where that
  /// does not open a keyboard over the sheet, so not on touch.
  final bool? autofocus;

  @override
  State<FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<FeedbackSheet> {
  static const _lines = 3;

  final _text = TextEditingController();
  late bool _withShot = widget.screenshot != null;
  int _kind = 0;
  String? _attached;
  bool _loading = false, _loadFailed = false;
  bool _sending = false, _failed = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    if (_attached != null) return setState(() => _attached = null);
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    String? text;
    try {
      text = await widget.attachment!.load();
    } on Exception {
      // Shown below the checkbox.
    } finally {
      if (mounted) {
        setState(() {
          _attached = text;
          _loading = false;
          _loadFailed = text == null;
        });
      }
    }
  }

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _failed = false;
    });
    var sent = false;
    try {
      await widget.onSend(
        FeedbackMessage(
          text: _text.text,
          details: widget.details,
          screenshot: _withShot ? widget.screenshot : null,
          kind: _kind,
          attachment: _attached,
        ),
      );
      sent = true;
    } on Exception {
      // Shown above the buttons. An Error is a bug, so it also goes on.
    } finally {
      // Closed meanwhile, it may still be sliding away: a pop now would close
      // the page behind it.
      if (mounted && (ModalRoute.of(context)?.isActive ?? true)) {
        if (sent) {
          Navigator.of(context).pop(true);
        } else {
          setState(() {
            _sending = false;
            _failed = true;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = Semantics(
      header: true,
      child: Text(
        'Send feedback',
        style: tsDisplay(
          context.type.h3,
          context.colors.textPrimary,
          weight: Weight.display,
        ),
      ),
    );
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        if (!widget.panel) title,
        if (widget.kinds.isNotEmpty) _kinds(),
        Field(
          fieldKey: const ValueKey('feedback-text'),
          label: 'What happened?',
          controller: _text,
          minLines: _lines,
          maxLines: null,
          readOnly: _sending,
          autofocus: widget.autofocus ?? !context.touch,
          textCapitalization: TextCapitalization.sentences,
        ),
        if (widget.screenshot case final shot?) _screenshot(context, shot),
        if (widget.attachment case final more?) _attachment(context, more),
        _Fold(
          id: 'feedback-details',
          title: 'Diagnostics',
          text: widget.details,
          mark: widget.mark,
        ),
      ],
    );
    final foot = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        if (_failed)
          NoticeBanner(
            key: const ValueKey('feedback-failure'),
            kind: NoticeKind.danger,
            message: widget.failure,
          ),
        Row(
          spacing: Space.sm,
          children: [
            const Expanded(
              child: Button.secondary(
                key: ValueKey('feedback-cancel'),
                label: 'Cancel',
                expand: true,
                intent: DismissIntent(),
              ),
            ),
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: _text,
                builder: (context, value, _) => Button.primary(
                  key: const ValueKey('feedback-send'),
                  label: widget.sendLabel,
                  expand: true,
                  intent: Run(
                    !_loading && (_withShot || value.text.trim().isNotEmpty)
                        ? _send
                        : null,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
    if (!widget.panel) {
      return SheetSurface(
        footer: foot,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Layout.gutter),
            child: body,
          ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.xl,
            Space.xl,
            Space.xl,
            Space.md,
          ),
          child: title,
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: Space.xl),
            child: body,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.xl,
            Space.lg,
            Space.xl,
            Space.xl,
          ),
          child: foot,
        ),
      ],
    );
  }

  /// Equal shares in the panel; on a phone each as wide as its word, and more
  /// than fit scroll.
  Widget _kinds() {
    final choice = Segmented<int>(
      key: const ValueKey('feedback-kind'),
      expand: widget.panel,
      value: _kind,
      options: [
        for (final (i, kind) in widget.kinds.indexed)
          SegmentOption(value: i, label: kind),
      ],
      intent: (i) => Run(_sending ? null : () => setState(() => _kind = i)),
    );
    if (widget.panel) return choice;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: choice,
      ),
    );
  }

  /// The picture at its own proportions, with its remove button in the corner;
  /// once removed, a way to put it back.
  Widget _screenshot(BuildContext context, Uint8List shot) {
    final c = context.colors;
    final toggle = Run(
      _sending ? null : () => setState(() => _withShot = !_withShot),
    );
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: !_withShot
          ? Button.quiet(
              key: const ValueKey('feedback-add-screenshot'),
              label: 'Add screenshot',
              icon: Ico.image,
              intent: toggle,
            )
          : Stack(
              children: [
                Container(
                  decoration: BlockDecoration(
                    border: Border.all(color: c.border),
                    borderRadius: context.shape.ctl,
                  ),
                  padding: const EdgeInsets.all(Stroke.regular),
                  constraints: const BoxConstraints(
                    minWidth: Heights.previewMin,
                    minHeight: Heights.previewMin,
                    maxHeight: Heights.preview,
                  ),
                  child: BlockClip(
                    borderRadius: context.shape.ctl,
                    child: Image.memory(
                      shot,
                      key: const ValueKey('feedback-screenshot'),
                      semanticLabel: 'Screenshot',
                      gaplessPlayback: true,
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: Space.xxs,
                  end: Space.xxs,
                  child: DecoratedBox(
                    decoration: BlockDecoration(
                      color: c.bgPrimary,
                      borderRadius: context.shape.ctl,
                    ),
                    child: Button.icon(
                      Ico.close,
                      key: const ValueKey('feedback-remove-screenshot'),
                      semanticLabel: 'Remove screenshot',
                      intent: toggle,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _attachment(BuildContext context, FeedbackAttachment more) {
    final c = context.colors;
    final text = _attached;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.xs,
      children: [
        Pressable(
          intent: Run(_sending ? null : _attach),
          control: FeedbackSheet,
          controlKey: const ValueKey('feedback-attachment'),
          key: const ValueKey('feedback-attachment'),
          label: more.label,
          isValue: true,
          checked: text != null,
          borderRadius: context.shape.ctl,
          padding: const EdgeInsets.symmetric(vertical: Space.xs),
          builder: (context, state) => Row(
            spacing: Space.sm,
            children: [
              if (state.busy)
                const SizedBox.square(
                  dimension: Sizes.checkbox,
                  child: Center(child: Spinner(size: IconSize.sm)),
                )
              else
                StacksCheckbox(checked: text != null),
              Expanded(
                child: Text(
                  more.label,
                  style: ts(context.type.ui, c.textPrimary),
                ),
              ),
            ],
          ),
        ),
        if (_loadFailed)
          Semantics(
            liveRegion: true,
            child: Text(
              'This could not be attached. Try again.',
              key: const ValueKey('feedback-attachment-failure'),
              style: ts(context.type.uiSmall, c.palette.dangerInk),
            ),
          ),
        if (text != null)
          _Fold(
            id: 'feedback-attachment-text',
            title: more.title,
            text: text,
            mark: widget.mark,
          ),
      ],
    );
  }
}

/// [text] in the code font under a [title] that opens and closes it.
class _Fold extends StatefulWidget {
  const _Fold({
    required this.id,
    required this.title,
    required this.text,
    this.mark,
  });

  final String id, title, text;
  final Pattern? mark;

  @override
  State<_Fold> createState() => _FoldState();
}

class _FoldState extends State<_Fold> {
  bool _open = false;

  List<TextSpan> _spans(AppColors c) {
    final text = widget.text, mark = widget.mark;
    if (mark == null) return [TextSpan(text: text)];
    final style = TextStyle(
      color: c.palette.attentionInk,
      backgroundColor: c.attnBg,
    );
    final spans = <TextSpan>[];
    text.splitMapJoin(
      mark,
      onMatch: (m) {
        spans.add(TextSpan(text: m[0], style: style));
        return '';
      },
      onNonMatch: (rest) {
        spans.add(TextSpan(text: rest));
        return '';
      },
    );
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.xs,
      children: [
        Pressable(
          key: ValueKey('${widget.id}-toggle'),
          intent: Run(() => setState(() => _open = !_open)),
          control: FeedbackSheet,
          controlKey: ValueKey('${widget.id}-toggle'),
          label: widget.title,
          expanded: _open,
          borderRadius: context.shape.ctl,
          padding: const EdgeInsets.symmetric(vertical: Space.xs),
          builder: (context, _) => Row(
            spacing: Space.xs,
            children: [
              Icon20(
                _open ? Ico.chevronDown : Ico.chevronRight,
                size: IconSize.sm,
                color: c.iconSecondary,
              ),
              Expanded(
                child: Text(
                  widget.title,
                  style: ts(context.type.ui, c.textPrimary),
                ),
              ),
            ],
          ),
        ),
        if (_open)
          Container(
            key: ValueKey(widget.id),
            constraints: const BoxConstraints(maxHeight: Heights.log),
            decoration: BlockDecoration(
              color: c.bgSecondary,
              borderRadius: context.shape.ctl,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Space.md),
              child: Text.rich(
                TextSpan(children: _spans(c)),
                style: ts(
                  context.type.uiSmall,
                  c.textSecondary,
                  mono: true,
                  weight: Weight.regular,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
