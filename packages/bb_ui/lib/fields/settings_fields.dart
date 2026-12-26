import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../buttons/settings_buttons.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'fields.dart';

/// A bordered single-line text field (light fill, 1 px border, radius 6).
///
/// With a [label] the field gets its name above it, and an [error] adds a
/// line below in the danger colour and a danger border. A [trailing] widget
/// sits inside the frame after the text (a button, or fixed text such as a
/// domain). A [readOnly] field is dimmed and cannot be edited.
class SettingsField extends StatefulWidget {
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
  State<SettingsField> createState() => _SettingsFieldState();
}

class _SettingsFieldState extends State<SettingsField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final style = widget.mono
        ? ts(ty.code, c.textPrimary, mono: true)
        : ts(ty.item, c.textPrimary, weight: Weight.regular);
    final label = widget.label;
    final error = widget.error;
    final trailing = widget.trailing;
    final input = PlainField(
      key: widget.fieldKey,
      controller: widget.controller,
      focusNode: _focus,
      style: style,
      placeholder: widget.placeholder,
      semanticLabel: label,
      onSubmitted: widget.onSubmitted,
      onChanged: widget.onChanged,
      autofocus: widget.autofocus,
      textInputAction: TextInputAction.done,
      readOnly: widget.readOnly,
    );
    Widget field = GestureDetector(
      onTap: widget.readOnly ? null : _focus.requestFocus,
      child: FieldFrame(
        height: context.metrics.field.height,
        padding: const EdgeInsets.symmetric(horizontal: Space.md),
        child: trailing == null
            ? input
            : Row(
                children: [
                  Expanded(child: input),
                  const Gap(Space.sm),
                  trailing,
                ],
              ),
      ),
    );
    if (error != null) {
      field = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BlockDecoration(
          borderRadius: context.shape.field,
          border: Border.all(color: c.palette.dangerInk),
        ),
        child: field,
      );
    }
    if (widget.readOnly) {
      field = Opacity(opacity: Alpha.muted, child: field);
    }
    if (label == null && error == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(
            label,
            style: ts(ty.uiSmall, c.textPrimary, weight: Weight.strong),
          ),
          const Gap(Space.xs),
        ],
        field,
        if (error != null) ...[
          const Gap(Space.xs),
          Text(
            error,
            style: ts(ty.uiSmall, c.palette.dangerInk, weight: Weight.regular),
          ),
        ],
      ],
    );
  }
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
