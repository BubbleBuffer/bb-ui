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
}

class TextEditingController extends ChangeNotifier {
  TextEditingController({String? text}) : _text = text ?? '';
  TextEditingController.fromValue(TextEditingValue value)
    : _text = value.text,
      selection = value.selection;
  String _text;

  /// What is selected where the field first takes the focus.
  TextSelection selection = const TextSelection.collapsed(offset: -1);
  String get text => _text;
  set text(String next) {
    if (next == _text) return;
    _text = next;
    notifyListeners();
  }

  TextEditingValue get value =>
      TextEditingValue(text: _text, selection: selection);

  void clear() => text = '';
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
  static const emailAddress = TextInputType._('email');
  static const url = TextInputType._('url');
  static const phone = TextInputType._('tel');
}

class TextInputFormatter {
  const TextInputFormatter();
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
