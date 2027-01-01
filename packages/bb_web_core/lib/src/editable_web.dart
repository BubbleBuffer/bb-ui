// What EditableText asks of its <textarea> or <input>.
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'text.dart';

extension type _Field(JSObject _) implements JSObject {
  external String get value;
  external set value(String text);
  external String get defaultValue;
  external int? get selectionStart;
  external int? get selectionEnd;
  external String? get selectionDirection;
  external void setSelectionRange(int start, int end, String direction);
}

extension type _Composed(JSObject _) implements JSObject {
  external String? get data;
}

@JS('document.activeElement')
external JSObject? get _active;

bool fieldFocused(Object element) => identical(_active, element);

/// Takes [element] for a field: true where it already holds what was typed
/// before the script ran, which is not to be written over.
bool claimField(Object element) {
  final field = element as _Field;
  if (field.has('bbField')) return false;
  field.setProperty('bbField'.toJS, true.toJS);
  return field.value != field.defaultValue;
}

({String text, TextSelection selection}) readField(Object element) {
  final field = element as _Field;
  final text = field.value;
  final start = field.selectionStart ?? text.length;
  final end = field.selectionEnd ?? start;
  final back = field.selectionDirection == 'backward';
  return (
    text: text,
    selection: TextSelection(
      baseOffset: back ? end : start,
      extentOffset: back ? start : end,
    ),
  );
}

/// Writes the text, the selection, or both. Where nothing is selected the
/// caret is put at the end, as Flutter does.
void writeField(Object element, String? text, TextSelection? selection) {
  final field = element as _Field;
  if (text != null && field.value != text) field.value = text;
  final length = field.value.length;
  if (selection == null) {
    if (text != null && text.isNotEmpty && !fieldFocused(element))
      field.setSelectionRange(length, length, 'none');
    return;
  }
  final start = selection.start.clamp(0, length);
  final end = selection.end.clamp(0, length);
  if (field.selectionStart == start && field.selectionEnd == end) return;
  field.setSelectionRange(
    start,
    end,
    selection.baseOffset > selection.extentOffset ? 'backward' : 'none',
  );
}

/// What an input method is composing.
String compositionData(Object? event) => (event! as _Composed).data ?? '';
