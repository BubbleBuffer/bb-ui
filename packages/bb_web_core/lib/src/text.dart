// What a text field and a list are written against. The browser does the
// editing and the scrolling; these only carry the values.
import 'dart:math' as math;

import 'canvas.dart';
import 'draw.dart';
import 'foundation.dart';
import 'painting.dart';
import 'ui.dart';
import 'widgets.dart' show TextScaler;

class TextRange {
  const TextRange({required this.start, required this.end});
  static const empty = TextRange(start: -1, end: -1);
  final int start, end;
  bool get isValid => start >= 0 && end >= 0;
  bool get isCollapsed => start == end;
  @override
  bool operator ==(Object other) =>
      other is TextRange && other.start == start && other.end == end;
  @override
  int get hashCode => Object.hash(start, end);
}

class TextSelection {
  const TextSelection({required this.baseOffset, required this.extentOffset});
  const TextSelection.collapsed({required int offset})
    : baseOffset = offset,
      extentOffset = offset;
  final int baseOffset, extentOffset;
  int get start => math.min(baseOffset, extentOffset);
  int get end => math.max(baseOffset, extentOffset);
  bool get isValid => start >= 0;
  bool get isCollapsed => baseOffset == extentOffset;
  @override
  bool operator ==(Object other) =>
      other is TextSelection &&
      other.baseOffset == baseOffset &&
      other.extentOffset == extentOffset;
  @override
  int get hashCode => Object.hash(baseOffset, extentOffset);
}

class TextEditingValue {
  const TextEditingValue({
    this.text = '',
    this.selection = const TextSelection.collapsed(offset: -1),
    this.composing = TextRange.empty,
  });
  final String text;
  final TextSelection selection;
  final TextRange composing;

  TextEditingValue copyWith({
    String? text,
    TextSelection? selection,
    TextRange? composing,
  }) => TextEditingValue(
    text: text ?? this.text,
    selection: selection ?? this.selection,
    composing: composing ?? this.composing,
  );

  @override
  bool operator ==(Object other) =>
      other is TextEditingValue &&
      other.text == text &&
      other.selection == selection &&
      other.composing == composing;
  @override
  int get hashCode => Object.hash(text, selection, composing);
}

class TextEditingController extends ValueNotifier<TextEditingValue> {
  TextEditingController({String? text})
    : super(TextEditingValue(text: text ?? ''));
  TextEditingController.fromValue(TextEditingValue value) : super(value);

  String get text => value.text;
  set text(String next) => value = TextEditingValue(text: next);

  TextSelection get selection => value.selection;
  set selection(TextSelection next) {
    final composing = value.composing;
    value = value.copyWith(
      selection: next,
      composing: next.start >= composing.start && next.end <= composing.end
          ? composing
          : TextRange.empty,
    );
  }

  void clear() => value = const TextEditingValue(
    selection: TextSelection.collapsed(offset: 0),
  );

  void clearComposing() => value = value.copyWith(composing: TextRange.empty);
}

enum TextInputAction { none, done, go, search, send, next, previous, newline }

enum TextCapitalization { words, sentences, characters, none }

class TextInputType {
  const TextInputType._(this.mode);

  /// The `inputmode` of the field.
  final String mode;
  static const text = TextInputType._('text');
  static const multiline = TextInputType._('text');
  static const visiblePassword = TextInputType._('text');
  static const number = TextInputType._('decimal');
  const TextInputType.numberWithOptions({
    bool signed = false,
    bool decimal = false,
  }) : mode = decimal ? 'decimal' : 'numeric';
  static const emailAddress = TextInputType._('email');
  static const url = TextInputType._('url');
  static const phone = TextInputType._('tel');
}

abstract class TextInputFormatter {
  const TextInputFormatter();

  /// What the field is to hold after the person changed [oldValue] to
  /// [newValue].
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  );
}

class FilteringTextInputFormatter extends TextInputFormatter {
  FilteringTextInputFormatter.allow(this.filterPattern)
    : allow = true,
      replacementString = '';
  FilteringTextInputFormatter.deny(
    this.filterPattern, {
    this.replacementString = '',
  }) : allow = false;

  static final digitsOnly = FilteringTextInputFormatter.allow(RegExp('[0-9]'));

  final Pattern filterPattern;
  final bool allow;
  final String replacementString;

  String _filter(String text) => allow
      ? filterPattern.allMatches(text).map((m) => m[0]!).join()
      : text.replaceAll(filterPattern, replacementString);

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = _filter(newValue.text);
    if (text == newValue.text) return newValue;
    // The caret stays after what is kept of what was before it.
    int at(int offset) => offset < 0
        ? offset
        : _filter(newValue.text.substring(0, offset)).length;
    return TextEditingValue(
      text: text,
      selection: TextSelection(
        baseOffset: at(newValue.selection.baseOffset),
        extentOffset: at(newValue.selection.extentOffset),
      ),
    );
  }
}

typedef InlineSpan = TextSpan;

class TextSpan {
  const TextSpan({this.text, this.style, this.children});
  final String? text;
  final TextStyle? style;
  final List<TextSpan>? children;
}

/// One line of words, measured by the browser. The written page has no font to
/// measure with: there the width is a guess.
class TextPainter {
  TextPainter({
    this.text,
    this.textAlign = TextAlign.start,
    this.textDirection,
    this.textScaler = TextScaler.noScaling,
    this.maxLines,
  });
  TextSpan? text;
  TextAlign textAlign;
  TextDirection? textDirection;
  TextScaler textScaler;
  int? maxLines;
  double _width = 0, _height = 0, _baseline = 0;

  String get _words {
    final span = text!;
    if (span.children != null)
      throw UnsupportedError('TextPainter: spans of several styles');
    final words = span.text ?? '';
    if (words.contains('\n'))
      throw UnsupportedError('TextPainter: more than one line');
    return words;
  }

  void layout({double minWidth = 0, double maxWidth = double.infinity}) {
    final (width, height, baseline) = measureText(
      _words,
      text!.style ?? const TextStyle(),
    );
    if (width > maxWidth && !guessedText)
      throw UnsupportedError('TextPainter: text that wraps or is cut short');
    _width = math.max(width, minWidth);
    _height = height;
    _baseline = baseline;
  }

  double get width => _width;
  double get height => _height;
  Size get size => Size(_width, _height);
  bool get didExceedMaxLines => false;
  void paint(Canvas canvas, Offset offset) => canvas.drawText(
    _words,
    text!.style ?? const TextStyle(),
    offset,
    _baseline,
  );
  void dispose() {}
}
