// What a text field and a list are written against. The browser does the
// editing and the scrolling; these only carry the values.
import 'dart:math' as math;

import 'canvas.dart';
import 'draw.dart';
import 'foundation.dart';
import 'painting.dart';
import 'ui.dart';
import 'widgets.dart' show TextScaler;

class TextEditingController extends ChangeNotifier {
  TextEditingController({String? text}) : _text = text ?? '';
  String _text;
  String get text => _text;
  set text(String next) {
    if (next == _text) return;
    _text = next;
    notifyListeners();
  }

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
