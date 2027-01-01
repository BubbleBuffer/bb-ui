// EditableText over a real <textarea> or <input>: the caret, selection, undo
// and composed input are the browser's. The Dart code is told each edit; only
// what the code changed by itself is written into the field.
import 'editable_vm.dart' if (dart.library.js_interop) 'editable_web.dart';
import 'events_vm.dart' if (dart.library.js_interop) 'events_web.dart';
import 'framework.dart';
import 'node.dart';
import 'painting.dart';
import 'selection.dart';
import 'text.dart';
import 'ui.dart';
import 'widgets.dart';

class EditableText extends StatefulWidget {
  /// One without a key is known by its controller, so the field stays the same
  /// element, focused and composing, when what stands beside it comes or goes.
  EditableText({
    Key? key,
    required this.controller,
    required this.focusNode,
    required this.style,
    required this.cursorColor,
    required this.backgroundCursorColor,
    this.selectionColor,
    this.cursorWidth = 2,
    this.autofocus = false,
    this.readOnly = false,
    this.obscureText = false,
    this.minLines,
    this.maxLines = 1,
    TextInputType? keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.enableInteractiveSelection = true,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.selectionControls,
  }) : keyboardType =
           keyboardType ??
           (maxLines == 1 ? TextInputType.text : TextInputType.multiline),
       _own = null,
       super(key: key ?? ObjectKey(controller));

  /// Around a web part that has a field of its own, so that the kit finds an
  /// EditableText around what is typed into, as in Flutter. Draws [child] and
  /// nothing else.
  const EditableText.around({
    super.key,
    required this.controller,
    required this.focusNode,
    required Widget child,
  }) : _own = child,
       style = const TextStyle(),
       cursorColor = const Color(0x00000000),
       backgroundCursorColor = const Color(0x00000000),
       selectionColor = null,
       cursorWidth = 2,
       autofocus = false,
       readOnly = false,
       obscureText = false,
       minLines = null,
       maxLines = 1,
       keyboardType = TextInputType.text,
       textInputAction = null,
       textCapitalization = TextCapitalization.none,
       autocorrect = true,
       enableSuggestions = true,
       enableInteractiveSelection = true,
       inputFormatters = null,
       onChanged = null,
       onSubmitted = null,
       selectionControls = null;

  final Widget? _own;

  final TextEditingController controller;
  final FocusNode focusNode;
  final TextStyle style;

  /// [backgroundCursorColor] is iOS's floating cursor, which the browser draws.
  final Color cursorColor, backgroundCursorColor;
  final Color? selectionColor;

  /// The browser's caret has its own width; this is the room Flutter leaves it.
  final double cursorWidth;
  final bool autofocus, readOnly, obscureText, autocorrect, enableSuggestions;
  final bool enableInteractiveSelection;
  final int? minLines, maxLines;
  final TextInputType keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final void Function(String value)? onChanged, onSubmitted;

  /// The selection's handles and menu are the browser's.
  final TextSelectionControls? selectionControls;

  @override
  State<EditableText> createState() => EditableTextState();
}

class EditableTextState extends State<EditableText> implements Shows {
  Object? _element;

  /// What the element holds, as last read or written.
  TextEditingValue? _told;

  /// While an input method composes: where it began, how long it is, and what
  /// was there before.
  TextEditingValue? _before;
  int _from = 0, _length = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_write);
  }

  @override
  void didUpdateWidget(EditableText old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_write);
      widget.controller.addListener(_write);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_write);
    _element = null;
    super.dispose();
  }

  @override
  void show(Object element) {
    if (!identical(element, _element)) {
      _element = element;
      _before = null;
      _told = null;
      // Typed into before the script ran: the page's own `input` event, given
      // again once it is taken over, tells the controller.
      if (claimField(element)) _told = widget.controller.value;
    }
    _write();
  }

  /// Writes what the code changed since the element was last read.
  void _write() {
    final element = _element;
    if (element == null) return;
    final value = widget.controller.value, told = _told;
    final text = told == null || value.text != told.text;
    final selection =
        value.selection.isValid &&
        (text || _before == null && value.selection != told.selection);
    _told = value;
    if (!text && !selection) return;
    writeField(
      element,
      text ? value.text : null,
      selection ? value.selection : null,
    );
  }

  void _read() {
    final element = _element;
    if (element == null) return;
    final last = widget.controller.value;
    final read = readField(element);
    final composing = _before != null;
    var next = TextEditingValue(
      text: read.text,
      selection: read.selection,
      composing: composing && _length > 0
          ? TextRange(
              start: _from.clamp(0, read.text.length),
              end: (_from + _length).clamp(0, read.text.length),
            )
          : TextRange.empty,
    );
    _told = next;
    if (!composing && next.text != last.text) next = _formatted(last, next);
    _tell(last.text, next);
  }

  TextEditingValue _formatted(TextEditingValue old, TextEditingValue next) {
    for (final formatter
        in widget.inputFormatters ?? const <TextInputFormatter>[]) {
      next = formatter.formatEditUpdate(old, next);
    }
    return next;
  }

  void _tell(String was, TextEditingValue next) {
    widget.controller.value = next;
    // A formatter may have given the old value back, which notifies nobody.
    _write();
    if (widget.controller.text != was)
      widget.onChanged?.call(widget.controller.text);
  }

  /// The caret moved, or what is selected.
  void _selected() {
    final element = _element;
    if (element == null || !fieldFocused(element)) return;
    final read = readField(element);
    final value = widget.controller.value;
    // Text not yet read comes with its `input` event.
    if (read.text != value.text || read.selection == value.selection) return;
    _told = value.copyWith(selection: read.selection);
    widget.controller.value = _told!;
  }

  void _composition(Object? event, {bool start = false, bool end = false}) {
    final element = _element;
    if (element == null) return;
    if (start) {
      _before = widget.controller.value;
      final at = readField(element).selection;
      _from = at.start;
      _length = 0;
    } else if (end) {
      final before = _before;
      if (before == null) return;
      _before = null;
      final last = widget.controller.value;
      final read = readField(element);
      var next = TextEditingValue(text: read.text, selection: read.selection);
      _told = next;
      if (next.text != before.text) next = _formatted(before, next);
      _tell(last.text, next);
    } else {
      _length = compositionData(event).length;
    }
  }

  TextInputAction get _action =>
      widget.textInputAction ??
      (widget.maxLines == 1 ? TextInputAction.done : TextInputAction.newline);

  /// Whether Enter alone submits instead of breaking the line.
  bool get _submits =>
      widget.maxLines == 1 || _action != TextInputAction.newline;

  void _key(Object? event) {
    if (!submits(event)) return;
    // Flutter leaves the field on submit, unless the key breaks lines.
    if (_action != TextInputAction.newline) leave(event);
    widget.onSubmitted?.call(widget.controller.text);
  }

  VNode _node(Element element) {
    if (!widget.enableInteractiveSelection && !widget.obscureText)
      throw UnsupportedError('EditableText.enableInteractiveSelection: false');
    final lines = widget.maxLines;
    final multiline = lines != 1;
    if (multiline && widget.obscureText)
      throw UnsupportedError('EditableText: obscureText of several lines');
    final least = widget.minLines ?? lines ?? 1;
    // As in Flutter, the label around the field is the field's own.
    final label = element.findAncestorWidgetOfExactType<Semantics>();
    final mode = widget.keyboardType.mode;
    return VNode(
        multiline ? 'textarea' : 'input',
        attrs: {
          // A keyed field is found by its key, as a keyed control is.
          if (widget.key case final ValueKey<String> key) 'id': key.value,
          if (!multiline) 'type': widget.obscureText ? 'password' : 'text',
          if (multiline) 'rows': '$least',
          if (label != null && !label.container && !label.explicitChildNodes)
            'aria-label': ?label.label,
          if (widget.readOnly) 'readonly': '',
          if (_submits) 'data-submit': '',
          'enterkeyhint': switch (_action) {
            TextInputAction.newline => 'enter',
            TextInputAction.done || TextInputAction.none => 'done',
            TextInputAction.go => 'go',
            TextInputAction.next => 'next',
            TextInputAction.previous => 'previous',
            TextInputAction.search => 'search',
            TextInputAction.send => 'send',
          },
          if (!widget.autocorrect) ...{
            'autocorrect': 'off',
            'spellcheck': 'false',
          },
          if (!widget.enableSuggestions) 'autocomplete': 'off',
          'autocapitalize': switch (widget.textCapitalization) {
            TextCapitalization.none => 'off',
            TextCapitalization.sentences => 'sentences',
            TextCapitalization.words => 'words',
            TextCapitalization.characters => 'characters',
          },
          if (mode != 'text') 'inputmode': mode,
        },
        css: {
          ...widget.style.css,
          'display': 'block',
          // Over what a stack holds before it, such as a placeholder.
          'position': 'relative',
          'width': '100%',
          'padding': '0 ${px(widget.cursorWidth + 1)} 0 0',
          'border': '0',
          'outline': 'none',
          'caret-color': widget.cursorColor.css,
          if (widget.selectionColor case final color?)
            '::selection|background-color': color.css,
          if (multiline) ...{
            'field-sizing': 'content',
            'min-height': '${least}lh',
            if (lines != null) 'max-height': '${lines}lh',
            'overflow-y': 'auto',
            // As the kit's other fields on the web: Flutter shows no bar at rest.
            'scrollbar-width': 'none',
          } else
            'height': '1lh',
        },
        on: {
          'input': (_) => _read(),
          'compositionstart': (e) => _composition(e, start: true),
          'compositionupdate': _composition,
          'compositionend': (e) => _composition(e, end: true),
          'selectionchange': (_) => _selected(),
          'select': (_) => _selected(),
          'keyup': (_) => _selected(),
          'pointerup': (_) => _selected(),
          'focus': (_) => _selected(),
          if (_submits) 'keydown': _key,
        },
      )
      // What the written page holds; never a password.
      ..value = widget.obscureText ? null : widget.controller.text
      ..own = this
      ..fill = true
      ..from = EditableText;
  }

  @override
  Widget build(BuildContext context) => widget._own ?? _field();

  Widget _field() => Focus(
    focusNode: widget.focusNode,
    autofocus: widget.autofocus,
    child: _Editable(this),
  );
}

class _Editable extends NodeWidget {
  const _Editable(this.state);
  final EditableTextState state;

  @override
  VNode render(Element element) => state._node(element);
}
