// Speaks with the platform's keyboards and input methods. They see only the
// lines around the caret, so a long text costs as little as a short one.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'code_editor_controller.dart';
import 'code_mark.dart';

/// Where the editor stands on the screen, for the windows of input methods.
typedef CodeInputPlace = ({
  Size size,
  Matrix4 transform,
  Rect caret,

  /// Where the text the platform sees starts.
  Offset start,
});

class CodeInput with TextInputClient {
  CodeInput({
    required this.controller,
    required this.config,
    required this.style,
    required this.place,
    required this.placeAt,
    required this.onClosed,
  });

  final CodeEditorController Function() controller;
  final TextInputConfiguration Function() config;
  final TextInputStyle Function() style;

  /// Null while the editor is not laid out. It is asked with the place where
  /// the text the platform sees starts.
  final CodeInputPlace? Function(CodePosition start) place;

  /// The caret's place after a finger moved it by an offset.
  final CodePosition Function(CodePosition from, Offset by) placeAt;
  final VoidCallback onClosed;

  TextInputConnection? _connection;
  bool get _open => _connection?.attached ?? false;

  /// What the platform has, and where that starts in the text.
  TextEditingValue _sent = TextEditingValue.empty;
  CodePosition _from = const CodePosition(0, 0);

  /// Whether a long selection is sent as one sign that stands for it.
  bool _stands = false;
  bool _reading = false;

  /// At most this much of a line around the caret is sent, and a selection of
  /// at most as many lines.
  static const _most = 500, _mostLines = 50;

  void open() {
    if (!_open) {
      _connection = TextInput.attach(this, config());
      _send();
    }
    _connection!.show();
  }

  void close() {
    if (_open) _connection!.close();
    _connection = null;
  }

  // --- To the platform.

  /// Not in the middle of a character of two units.
  static int _cut(String line, int at) {
    if (at <= 0) return 0;
    if (at >= line.length) return line.length;
    return line.codeUnitAt(at) & _half == _low ? at - 1 : at;
  }

  static const _half = 0xfc00, _low = 0xdc00;

  ({TextEditingValue value, CodePosition from, bool stands}) _window() {
    final code = controller();
    final lines = code.lines;
    final CodeSelection(:start, :end, :base, :extent) = code.selection;
    if (end.line - start.line > _mostLines ||
        start.line == end.line && end.column - start.column > _most) {
      return (
        value: const TextEditingValue(
          text: '\ufffc',
          selection: TextSelection(baseOffset: 0, extentOffset: 1),
        ),
        from: start,
        stands: true,
      );
    }
    final first = math.max(0, start.line - 1);
    final last = math.min(lines.length - 1, end.line + 1);
    final from = CodePosition(
      first,
      first < start.line && lines[first].length <= _most
          ? 0
          : first < start.line
          ? lines[first].length
          : _cut(lines[first], start.column - _most),
    );
    var top = from;
    // In a long line the one before it is left out.
    if (first < start.line && start.column > _most) {
      top = CodePosition(
        start.line,
        _cut(lines[start.line], start.column - _most),
      );
    }
    final cut = _cut(lines[end.line], end.column + _most);
    final to = cut < lines[end.line].length || lines[last].length > _most
        ? CodePosition(end.line, cut)
        : CodePosition(last, last == end.line ? cut : lines[last].length);
    int offset(CodePosition at) => code.textIn(CodeSelection(top, at)).length;
    final composing = code.composing;
    return (
      value: TextEditingValue(
        text: code.textIn(CodeSelection(top, to)),
        selection: TextSelection(
          baseOffset: offset(base),
          extentOffset: offset(extent),
        ),
        composing: composing == null || composing.start < top
            ? TextRange.empty
            : TextRange(
                start: offset(composing.start),
                end: offset(composing.end),
              ),
      ),
      from: top,
      stands: false,
    );
  }

  void _send() {
    final window = _window();
    _sent = window.value;
    _from = window.from;
    _stands = window.stands;
    _connection!.setEditingState(_sent);
  }

  /// Tells the platform when the text or the caret is not what it has.
  void sync() {
    if (!_open || _reading) return;
    // Another text would end what an input method is working on.
    if (controller().composing != null && _same()) return;
    final window = _window();
    if (window.value != _sent) {
      _send();
    } else {
      _from = window.from;
    }
  }

  /// Whether the platform's text and caret stand in the text as it has them.
  bool _same() {
    if (_stands) return false;
    final code = controller();
    final end = _at(_sent.text, _sent.text.length);
    if (end.line >= code.lines.length ||
        end.column > code.lines[end.line].length ||
        _from.column > code.lines[_from.line].length) {
      return false;
    }
    final selection = _sent.selection;
    return code.textIn(CodeSelection(_from, end)) == _sent.text &&
        code.selection.base == _at(_sent.text, selection.baseOffset) &&
        code.selection.extent == _at(_sent.text, selection.extentOffset);
  }

  /// Where the editor is, for the platform. Call it after a frame.
  void moved() {
    if (!_open) return;
    final at = place(_from);
    if (at == null) return;
    var (:size, :transform, :caret, :start) = at;
    if (kIsWeb) {
      // There the platform's own text field lies under the code, and its caret
      // is where the windows of input methods open.
      transform = transform.multiplied(
        Matrix4.translationValues(start.dx, start.dy, 0),
      );
      caret = caret.shift(-start);
    }
    _connection!
      ..setEditableSizeAndTransform(size, transform)
      ..updateStyle(style())
      ..setCaretRect(caret)
      ..setComposingRect(caret);
  }

  // --- From the platform.

  CodePosition _at(String text, int offset) {
    final before = text.substring(0, offset.clamp(0, text.length));
    final last = before.lastIndexOf('\n');
    return last < 0
        ? CodePosition(_from.line, _from.column + before.length)
        : CodePosition(
            _from.line + '\n'.allMatches(before).length,
            before.length - last - 1,
          );
  }

  @override
  void updateEditingValue(TextEditingValue value) {
    final old = _sent;
    _sent = value;
    if (value == old) return;
    _reading = true;
    try {
      value.text == old.text ? _select(value) : _change(old, value);
    } finally {
      _reading = false;
    }
    sync();
  }

  void _select(TextEditingValue value) {
    if (_stands) return;
    final code = controller();
    if (value.selection.isValid) {
      final to = CodeSelection(
        _at(value.text, value.selection.baseOffset),
        _at(value.text, value.selection.extentOffset),
      );
      if (to != code.selection) code.selection = to;
    }
    _compose(value);
  }

  void _compose(TextEditingValue value) {
    final range = value.composing;
    controller().compose(
      range.isValid && !range.isCollapsed
          ? CodeSelection(
              _at(value.text, range.start),
              _at(value.text, range.end),
            )
          : null,
    );
  }

  void _change(TextEditingValue old, TextEditingValue value) {
    final code = controller();
    final a = old.text, b = value.text;
    // What was put in ends at the caret, which tells one "a" of "aaa" from the
    // next.
    final caret = value.selection.isValid
        ? value.selection.extentOffset
        : b.length;
    final least = math.min(a.length, b.length);
    var tail = 0;
    while (tail < math.min(least, b.length - caret) &&
        a.codeUnitAt(a.length - 1 - tail) ==
            b.codeUnitAt(b.length - 1 - tail)) {
      tail++;
    }
    var head = 0;
    while (head < least - tail && a.codeUnitAt(head) == b.codeUnitAt(head)) {
      head++;
    }
    final text = b.substring(head, b.length - tail);
    final place = _stands
        ? code.selection
        : CodeSelection(_at(a, head), _at(a, a.length - tail));
    final composing = value.composing;
    if (!_stands && composing.isValid && !composing.isCollapsed) {
      final CodeSelection(:base, :extent) = _after(value);
      code.edit(
        place,
        text,
        change: CodeChange.composing,
        select: CodeSelection(base, extent),
      );
      _compose(value);
      return;
    }
    final wrote = old.composing;
    if (!_stands && wrote.isValid && !wrote.isCollapsed && !place.isEmpty) {
      // The input method's last word on what it was working on.
      code
        ..edit(place, text, change: CodeChange.composing, select: _after(value))
        ..compose(null);
      return;
    }
    code.compose(null);
    final selected = place == code.selection;
    if (selected && (text == '\n' || text.characters.length == 1)) {
      code.type(text);
    } else if (text.isEmpty &&
        code.selection.isEmpty &&
        place.end == code.selection.extent &&
        place.start == code.step(place.end, -1)) {
      code.backspace();
    } else {
      code.edit(
        place,
        text,
        change: selected && !text.contains('\n')
            ? CodeChange.typing
            : CodeChange.other,
        select: _stands ? null : _after(value),
      );
    }
  }

  CodeSelection _after(TextEditingValue value) => CodeSelection(
    _at(value.text, value.selection.baseOffset),
    _at(value.text, value.selection.extentOffset),
  );

  @override
  TextEditingValue? get currentTextEditingValue => _sent;

  @override
  AutofillScope? get currentAutofillScope => null;

  @override
  void performAction(TextInputAction action) {}

  @override
  void performPrivateCommand(String action, Map<String, dynamic> data) {}

  @override
  void showAutocorrectionPromptRect(int start, int end) {}

  CodePosition? _floating;

  @override
  void updateFloatingCursor(RawFloatingCursorPoint point) {
    switch (point.state) {
      case FloatingCursorDragState.Start:
        _floating = controller().selection.extent;
      case FloatingCursorDragState.Update:
        final from = _floating, by = point.offset;
        if (from == null || by == null) return;
        controller().selection = CodeSelection.at(placeAt(from, by));
      case FloatingCursorDragState.End:
        _floating = null;
    }
  }

  @override
  void connectionClosed() {
    if (_open) _connection!.connectionClosedReceived();
    _connection = null;
    onClosed();
  }
}
