import 'dart:ui' show SemanticsValidationResult;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../foundation/control_size.dart';
import '../icons/icons.dart';
import '../status/spinner.dart';
import '../tokens.dart';
import 'field_box.dart';
import 'fields.dart';

/// The framed text field. As tall as a filled [Button], so the two fit in one
/// row.
///
/// ```dart
/// Field(label: 'Name', initialValue: name, onBlur: rename)
/// Field(label: 'Password', controller: password, obscured: true)
/// ```
///
/// It keeps its own text and focus unless given a [controller] or a
/// [focusNode]. A screen reader reads the [label], the [hint] and the [error]
/// with the field. `PlainField` is the same input without a frame.
class Field extends StatefulWidget {
  const Field({
    super.key,
    this.controller,
    this.focusNode,
    this.initialValue,
    this.label,
    this.placeholder = '',
    this.hint,
    this.error,
    this.keepHint = false,
    this.invalid = false,
    this.semanticLabel,
    this.obscured = false,
    this.leading,
    this.trailing,
    this.mono = false,
    this.minLines,
    this.maxLines = 1,
    this.readOnly = false,
    this.enabled = true,
    this.busy = false,
    this.onChanged,
    this.onSubmitted,
    this.onBlur,
    this.clearOnEscape = false,
    this.autofocus = false,
    this.textInputAction,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.autocorrect = true,
    this.keyboardType,
    this.size,
    this.fieldKey,
  }) : assert(controller == null || initialValue == null),
       assert(!obscured || maxLines == 1),
       assert(minLines == null || maxLines == null || minLines <= maxLines);

  /// The text, for an owner that reads or changes it. Without one the field
  /// keeps its own, which starts as [initialValue].
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? initialValue;

  /// The field's name, above it.
  final String? label;

  /// Shows inside the field while it is empty.
  final String placeholder;

  /// Help with what to enter, below the field.
  final String? hint;

  /// What is wrong with the text, below the field in place of the [hint]. The
  /// frame turns red, and a screen reader announces it.
  final String? error;

  /// Keeps the [hint] where it is while there is an [error], which then stands
  /// below it. For a hint the person needs to correct the text, such as the
  /// allowed characters.
  final bool keepHint;

  /// Turns the frame red without an [error] to read, where something else says
  /// what is wrong: one message for two fields, for example.
  final bool invalid;

  /// Read instead of the [label]. Without either it is the [placeholder].
  final String? semanticLabel;

  /// Hides the text, for a password: it cannot be copied, the keyboard learns
  /// nothing from it, and a button at the end shows and hides it.
  final bool obscured;

  /// An icon before the text.
  final Ico? leading;

  /// Something after the text, inside the frame: a button, or fixed text such
  /// as a unit.
  final Widget? trailing;

  /// Draws the text in the code font.
  final bool mono;

  /// The lines the field takes while the text is shorter. Defaults to one.
  final int? minLines;

  /// The most lines the field grows to; the text scrolls beyond that. Null
  /// grows with the text, without a limit.
  final int? maxLines;

  /// The text is dimmed and can be selected, but not changed.
  final bool readOnly;

  /// False dims the field and takes it out of the focus order.
  final bool enabled;

  /// Shows a spinner at the end; the text cannot be changed until it is done.
  /// The field keeps the focus.
  final bool busy;
  final ValueChanged<String>? onChanged;

  /// Called with the text on Enter. On one line Enter also leaves the field,
  /// so [onBlur] follows.
  final ValueChanged<String>? onSubmitted;

  /// Called with the text when the focus leaves the field.
  final ValueChanged<String>? onBlur;

  /// Esc empties the field and calls [onChanged]. In an empty field it goes on
  /// to what is around it, so a second Esc closes the panel.
  final bool clearOnEscape;
  final bool autofocus;

  /// The keyboard's action key. Done on one line, a new line on several.
  final TextInputAction? textInputAction;

  /// Rewrites each edit, for example to upper-case or group a code.
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;

  /// False for identifiers and codes: no suggestions or corrections.
  final bool autocorrect;
  final TextInputType? keyboardType;

  /// The height of a field with one line; null fits the density.
  final ControlSize? size;

  /// The key of the `PlainField` inside.
  final Key? fieldKey;

  @override
  State<Field> createState() => _FieldState();
}

class _FieldState extends State<Field> {
  TextEditingController? _ownText;
  FocusNode? _ownFocus;
  bool _focused = false, _shown = false;

  TextEditingController get _text =>
      widget.controller ??
      (_ownText ??= TextEditingController(text: widget.initialValue));
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(Field old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      (old.focusNode ?? _ownFocus)?.removeListener(_focusChanged);
      if (widget.focusNode != null) {
        _ownFocus?.dispose();
        _ownFocus = null;
      }
      _focus.addListener(_focusChanged);
      _focused = _focus.hasFocus;
    }
    if (widget.controller != null) {
      _ownText?.dispose();
      _ownText = null;
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_focusChanged);
    _ownFocus?.dispose();
    _ownText?.dispose();
    super.dispose();
  }

  void _focusChanged() {
    final left = _focused && !_focus.hasFocus;
    _focused = _focus.hasFocus;
    if (left) widget.onBlur?.call(_text.text);
  }

  Widget? _trailing(BuildContext context) {
    final parts = [
      ?widget.trailing,
      if (widget.obscured)
        Button.icon(
          _shown ? Ico.eyeOff : Ico.eye,
          size: ControlSize.xs,
          glyph: IconSize.sm,
          semanticLabel: _shown ? 'Hide text' : 'Show text',
          intent: Run(
            widget.enabled ? () => setState(() => _shown = !_shown) : null,
          ),
        ),
      if (widget.busy)
        Spinner(size: IconSize.sm, color: context.colors.iconTertiary),
    ];
    if (parts.length < 2) return parts.firstOrNull;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: Space.sm,
      children: parts,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final m = context.metrics;
    final Field(:label, :error, :enabled) = widget;
    final multiline = widget.maxLines != 1;
    final wrong = error != null || widget.invalid;
    final below = Below(widget.hint, error, keepHint: widget.keepHint);
    return LabelledColumn(
      label: label,
      below: below,
      // Keyed, so a label or an error that comes or goes leaves the text and
      // the focus alone.
      child: Opacity(
        key: const ValueKey(FieldBox),
        opacity: enabled && !widget.readOnly ? 1 : Alpha.muted,
        child: IgnorePointer(
          ignoring: !enabled,
          child: FieldBox(
            height: (widget.size ?? context.blockSize).height,
            padding: EdgeInsets.symmetric(
              horizontal: Space.md,
              vertical: multiline ? Space.xs : 0,
            ),
            gap: Space.sm,
            danger: wrong,
            focusNode: _focus,
            leading: widget.leading == null
                ? null
                : Icon20(
                    widget.leading!,
                    size: m.iconSmall,
                    color: c.iconTertiary,
                  ),
            input: Semantics(
              hint: below.spoken,
              validationResult: wrong
                  ? SemanticsValidationResult.invalid
                  : SemanticsValidationResult.none,
              child: ClearOnEscape(
                controller: _text,
                enabled:
                    widget.clearOnEscape &&
                    enabled &&
                    !widget.readOnly &&
                    !widget.busy,
                onChanged: widget.onChanged,
                child: PlainField(
                  key: widget.fieldKey,
                  controller: _text,
                  focusNode: _focus,
                  style: widget.mono
                      ? ts(ty.code, c.textPrimary, mono: true)
                      : ts(ty.item, c.textPrimary, weight: Weight.regular),
                  placeholder: widget.placeholder,
                  semanticLabel: widget.semanticLabel ?? label,
                  obscured: widget.obscured,
                  revealed: _shown,
                  minLines: widget.minLines,
                  maxLines: widget.maxLines,
                  readOnly: widget.readOnly || widget.busy,
                  enabled: enabled,
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted,
                  autofocus: widget.autofocus,
                  textInputAction:
                      widget.textInputAction ??
                      (multiline ? null : TextInputAction.done),
                  inputFormatters: widget.inputFormatters,
                  textCapitalization: widget.textCapitalization,
                  autocorrect: widget.autocorrect,
                  keyboardType: widget.keyboardType,
                ),
              ),
            ),
            trailing: _trailing(context),
          ),
        ),
      ),
    );
  }
}
