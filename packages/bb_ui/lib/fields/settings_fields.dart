import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../buttons/settings_buttons.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'field.dart';

/// A [Field] at the height of a settings row; kept until apps have moved to
/// `Field`.
class SettingsField extends StatelessWidget {
  const SettingsField({
    super.key,
    required this.controller,
    this.placeholder = '',
    this.onSubmitted,
    this.onChanged,
    this.mono = false,
    this.fieldKey,
    this.autofocus = false,
    this.label,
    this.error,
    this.trailing,
    this.readOnly = false,
  });
  final TextEditingController controller;
  final String placeholder;
  final String? label;

  /// What is wrong with the text; null when nothing is.
  final String? error;
  final Widget? trailing;
  final bool readOnly;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool mono;
  final Key? fieldKey;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => Field(
    controller: controller,
    placeholder: placeholder,
    onSubmitted: onSubmitted,
    onChanged: onChanged,
    mono: mono,
    fieldKey: fieldKey,
    autofocus: autofocus,
    label: label,
    error: error,
    trailing: trailing,
    readOnly: readOnly,
    size: context.metrics.field,
  );
}

/// Monospace text that can be copied, with a "Copy" button. An [inline] one
/// has no box: the text with a small copy icon after it, for identifiers
/// in running layouts. [type] is the text's role, `context.type.code` when
/// null.
class CopyableText extends StatefulWidget {
  const CopyableText(
    this.text, {
    super.key,
    this.textKey,
    this.inline = false,
    this.type,
    this.color,
  });
  final String text;
  final Key? textKey;
  final bool inline;
  final TypeSpec? type;
  final Color? color;

  @override
  State<CopyableText> createState() => _CopyableTextState();
}

class _CopyableTextState extends State<CopyableText> {
  bool _copied = false;
  int _presses = 0;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (!mounted) return;
    final press = ++_presses;
    setState(() => _copied = true);
    await Future<void>.delayed(Motion.confirm);
    if (mounted && press == _presses) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = ts(
      widget.type ?? context.type.code,
      widget.color ?? c.textPrimary,
      mono: true,
    );
    if (widget.inline) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(widget.text, key: widget.textKey, style: style),
          ),
          const Gap(Space.xxs),
          CopyButton(widget.text),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(
        Space.md,
        Space.xs,
        Space.xxs,
        Space.xs,
      ),
      decoration: BlockDecoration(
        color: c.bgSecondary,
        borderRadius: context.shape.field,
        border: Border.all(color: c.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(widget.text, key: widget.textKey, style: style),
          ),
          const Gap(Space.sm),
          TextBtn(
            _copied ? 'Copied' : 'Copy',
            // Not busy while it says "Copied".
            intent: Run(() => unawaited(_copy())),
            color: c.textSecondary,
          ),
        ],
      ),
    );
  }
}
