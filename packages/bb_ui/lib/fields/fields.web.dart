// The fields on the web: a real input or textarea, so the caret, selection,
// undo and composed input are the browser's. The Dart code is told each edit;
// only a text the code changed by itself is written back.
import 'package:bb_web_core/web.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../foundation/block.web.dart';
import '../icons/icons.dart';
import '../tokens.dart';
import 'fields.dart';

Widget webPlainField(BuildContext context, PlainField field) =>
    _WebPlainField(field);

class _WebPlainField extends StatefulWidget {
  const _WebPlainField(this.field);
  final PlainField field;
  @override
  State<_WebPlainField> createState() => _WebPlainFieldState();
}

class _WebPlainFieldState extends State<_WebPlainField> {
  /// What the element holds, as last told or written.
  late String _typed = widget.field.controller.text;

  @override
  void initState() {
    super.initState();
    widget.field.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(_WebPlainField old) {
    super.didUpdateWidget(old);
    if (old.field.controller != widget.field.controller) {
      old.field.controller.removeListener(_changed);
      widget.field.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.field.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (widget.field.controller.text == _typed) return;
    setState(() => _typed = widget.field.controller.text);
  }

  /// What of the text is selected, as the browser is told.
  String get _selected {
    final selection = widget.field.controller.selection;
    return selection.isValid
        ? '${selection.start},${selection.end}'
        : 'this.value.length,this.value.length';
  }

  void _input(Object? event) {
    final text = eventValue(event);
    if (text == null) return;
    _typed = text;
    widget.field.controller.text = text;
    widget.field.onChanged?.call(text);
  }

  @override
  Widget build(BuildContext context) {
    final field = widget.field;
    if (field.inputFormatters?.isNotEmpty ?? false)
      throw UnsupportedError('PlainField.inputFormatters');
    final c = context.colors;
    final multiline = field.maxLines != 1;
    final action =
        field.textInputAction ??
        (multiline ? TextInputAction.newline : TextInputAction.search);
    final submits_ = !multiline || action != TextInputAction.newline;
    final leading = field.leading;
    final inset = leading == null ? 0.0 : IconSize.sm.px + Space.sm;
    final mode = field.keyboardType?.mode;
    final input = Dom(
      tag: multiline ? 'textarea' : 'input',
      value: field.controller.text,
      fill: true,
      attrs: {
        // A keyed field is found by its key, as a keyed control is.
        if (field.key case final ValueKey<String> key) 'id': key.value,
        if (!multiline)
          'type': field.obscured && !field.revealed ? 'password' : 'text',
        if (multiline) 'rows': '${field.minLines ?? 1}',
        'placeholder': field.placeholder,
        'aria-label': field.semanticLabel ?? field.placeholder,
        if (field.readOnly) 'readonly': '',
        if (!field.enabled) 'disabled': '',
        // The browser puts the caret at the start; Flutter at the end, or
        // where the controller has its selection.
        if (field.autofocus) ...{
          'autofocus': '',
          'onfocus': 'this.onfocus=null;this.setSelectionRange($_selected)',
        },
        if (submits_) 'data-submit': '',
        'enterkeyhint': switch (action) {
          TextInputAction.newline => 'enter',
          TextInputAction.done => 'done',
          TextInputAction.go => 'go',
          TextInputAction.next => 'next',
          TextInputAction.previous => 'previous',
          TextInputAction.search => 'search',
          _ => 'send',
        },
        if (!field.autocorrect) ...{
          'autocorrect': 'off',
          'spellcheck': 'false',
        },
        'autocapitalize': switch (field.textCapitalization) {
          TextCapitalization.none => 'off',
          TextCapitalization.sentences => 'sentences',
          TextCapitalization.words => 'words',
          TextCapitalization.characters => 'characters',
        },
        if (mode != null && mode != 'text') 'inputmode': mode,
      },
      on: {
        'input': _input,
        if (submits_)
          'keydown': (event) {
            if (!submits(event)) return;
            final text = eventValue(event)!;
            // Flutter leaves the field on submit, unless the key breaks lines.
            if (action != TextInputAction.newline) leave(event);
            field.onSubmitted?.call(text);
          },
      },
      css: {
        ...field.style.css,
        'display': 'block',
        'width': '100%',
        'padding': inset == 0 ? '0' : '0 0 0 ${px(inset)}',
        'border': '0',
        'caret-color': c.textPrimary.css,
        '::placeholder|color': c.textTertiary.css,
        '::selection|background-color': c.textSelection.css,
        if (multiline) ...{
          'field-sizing': 'content',
          'min-height': '${field.minLines ?? 1}lh',
          if (field.maxLines != null) 'max-height': '${field.maxLines}lh',
          'overflow-y': 'auto',
          'scrollbar-width': 'none',
        } else
          'height': '1lh',
      },
    );
    final text = EditableText.around(
      controller: field.controller,
      focusNode: field.focusNode,
      child: Focus(focusNode: field.focusNode, child: input),
    );
    if (leading == null) return text;
    return Dom(
      fill: true,
      css: const {'position': 'relative'},
      children: [
        text,
        Dom(
          css: {
            'position': 'absolute',
            'left': '0',
            'top': multiline ? '0' : '50%',
            if (!multiline) 'transform': 'translateY(-50%)',
            'pointer-events': 'none',
          },
          children: [Icon20(leading, size: IconSize.sm, color: c.iconTertiary)],
        ),
      ],
    );
  }
}

Widget webFieldFrame(BuildContext context, FieldFrame frame) {
  final c = context.colors;
  final corners = context.shape.field;
  Widget face({bool hovered = false, bool focused = false}) => Dom(
    fill: true,
    css: const {'position': 'relative', 'cursor': 'text'},
    children: [
      Container(
        height: frame.height,
        padding: frame.padding,
        constraints: BoxConstraints(minHeight: frame.minHeight ?? 0),
        alignment: frame.minHeight == null ? Alignment.centerLeft : null,
        decoration: BlockDecoration(
          color: c.bgSecondary,
          borderRadius: corners,
          border: Border.all(
            color: frame.danger
                ? c.palette.dangerInk
                : hovered
                ? c.threadStrong
                : c.thread,
            width: Stroke.bold,
          ),
        ),
        child: frame.child,
      ),
      // The kit's focus ring: a cut line outside the frame.
      Dom(
        tag: 'span',
        attrs: const {'aria-hidden': 'true', 'data-ring': ''},
        css: {
          'position': 'absolute',
          'inset': px(-(Sizes.focusGap + Stroke.bold / 2)),
          'display': focused ? 'block' : 'none',
          'pointer-events': 'none',
          'container-type': 'size',
        },
        children: [
          Dom(
            tag: 'span',
            css: {
              'position': 'absolute',
              'inset': '0',
              'background-color': c.focus.css,
              'clip-path': between(
                cutCorners(corners, unit: 'cqmin'),
                cutCorners(
                  corners,
                  less: Stroke.bold * .586,
                  inset: Stroke.bold,
                  unit: 'cqmin',
                ),
              ),
            },
          ),
        ],
      ),
    ],
  );
  return States(
    rest: face,
    states: {
      ':hover': () => face(hovered: true),
      ':focus-within': () => face(focused: true),
    },
  );
}
