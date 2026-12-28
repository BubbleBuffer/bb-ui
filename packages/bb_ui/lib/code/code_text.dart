// Code as one coloured text, for a block that shows all of it.

import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'code_language.dart';
import 'code_rows.dart';
import 'code_tokens.dart';

/// [line] in the colours of its [runs], and its tabs up to their stops.
List<InlineSpan> codeSpans(
  String line,
  List<CodeRun> runs,
  CodeColors colors,
) => [
  for (final run in runs)
    TextSpan(
      text: CodeRows.spaced(
        line.substring(run.start, run.end),
        line.contains('\t') ? CodeRows.cells(line, 0, run.start) : 0,
      ),
      style: run.token == CodeToken.plain
          ? null
          : TextStyle(color: colors[run.token]),
    ),
];

/// [code] in the colours of [language]. While the text grows at its end only
/// the lines that changed are coloured again.
class CodeText extends StatefulWidget {
  const CodeText(this.code, {super.key, required this.language, this.style});

  final String code;
  final CodeLanguage language;

  /// The kit's code style when it is not given.
  final TextStyle? style;

  @override
  State<CodeText> createState() => _CodeTextState();
}

class _CodeTextState extends State<CodeText> {
  late CodeColoring _coloring = widget.language.color();
  List<String> _lines = const [];
  CodeColors? _colors;

  /// One span for each line, with its line break.
  final List<TextSpan> _spans = [];

  @override
  void didUpdateWidget(CodeText old) {
    super.didUpdateWidget(old);
    if (!identical(old.language, widget.language)) {
      _coloring = widget.language.color();
      _lines = const [];
      _spans.clear();
    }
  }

  void _color(CodeColors colors) {
    if (!identical(colors, _colors)) _spans.clear();
    _colors = colors;
    final lines = widget.code.split('\n');
    var same = 0;
    // The last line is done anew when another one follows: it gets a break.
    final kept = _spans.length < lines.length ? _spans.length - 1 : 0;
    while (same < kept && _lines[same] == lines[same]) {
      same++;
    }
    if (_spans.length == lines.length) {
      while (same < lines.length && _lines[same] == lines[same]) {
        same++;
      }
    }
    if (same == lines.length) return;
    _spans.length = same;
    _coloring.setLines(lines);
    _lines = lines;
    for (var i = same; i < lines.length; i++) {
      _spans.add(
        TextSpan(
          children: [
            ...codeSpans(lines[i], _coloring.runs(i), colors),
            if (i < lines.length - 1) const TextSpan(text: '\n'),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    _color(CodeColors.of(context.colors));
    return Text.rich(
      TextSpan(children: [..._spans]),
      softWrap: false,
      style:
          widget.style ??
          codeStyle(context.type.code, context.colors.textPrimary),
    );
  }
}
