// One row of code: how it is drawn, and which character is where in it.

import 'package:flutter/widgets.dart';

import '../icons/icons.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'code_language.dart';
import 'code_mark.dart';
import 'code_rows.dart';
import 'code_tokens.dart';

/// The code font's style with its measured sizes, and the colours.
class CodeLineStyle {
  CodeLineStyle._(this.colors, this.style, this.scaler, this.cell, this.height);

  factory CodeLineStyle.of(BuildContext context) {
    final colors = context.colors;
    final spec = context.type.code;
    final scaler = MediaQuery.textScalerOf(context);
    final key = (colors, spec, scaler, monoFamily);
    if (_made case (final made, final style) when made == key) return style;
    final (style, height) = codeRowStyle(spec, colors.textPrimary, scaler);
    final painter = TextPainter(
      text: TextSpan(text: 'M' * _measured, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final cell = painter.width / _measured;
    painter.dispose();
    final made = CodeLineStyle._(colors, style, scaler, cell, height);
    _made = (key, made);
    return made;
  }

  /// The one in use. A font that loads later asks for a new one.
  static (Object, CodeLineStyle)? _made;

  /// Forgets the measured sizes, for when a font has loaded.
  static void reset() => _made = null;

  static const _measured = 20;

  final AppColors colors;
  final TextStyle style;
  final TextScaler scaler;

  /// The width of a character and the height of a row.
  final double cell, height;

  late final StrutStyle _strut = StrutStyle.fromTextStyle(
    style,
    forceStrutHeight: true,
  );

  static Color _fill(CodeMarkKind kind, AppColors c) => switch (kind) {
    CodeMarkKind.error => c.dangerBg,
    CodeMarkKind.warning => c.attnBg,
    CodeMarkKind.changed => c.okBg,
  };

  static Color ink(CodeMarkKind kind, AppColors c) => switch (kind) {
    CodeMarkKind.error => KitInks.of(c).danger,
    CodeMarkKind.warning => KitInks.of(c).attention,
    CodeMarkKind.changed => KitInks.of(c).constructive,
  };

  /// What a row with such a mark stands on.
  Color? tint(CodeMarkKind? kind) => kind == null
      ? null
      : Color.alphaBlend(
          _thin(_fill(kind, colors), CodeSizes.markTint),
          colors.bgSecondary,
        );

  static Color _thin(Color color, double by) =>
      color.withValues(alpha: color.a * by);

  /// Characters that draw nothing or break a row, and those that turn the
  /// reading direction and can make code look like other code.
  static final _hidden = RegExp(
    '[\\x00-\\x08\\x0b-\\x1f\\x7f\\x85\\u2028\\u2029'
    '\\u200e\\u200f\\u202a-\\u202e\\u2066-\\u2069\\ufeff]',
  );
  static const _shown = '\ufffd', _tab = 0x09;

  /// How many spaces the tab at [at] is drawn as.
  static int _spacesOf(String line, CodeRow row, int at) {
    final before = CodeRows.cells(line, row.start, at);
    return CodeRows.tab - before % CodeRows.tab;
  }

  /// The place in the drawn text of [column], which a tab before it moves on.
  static int _drawnAt(String line, CodeRow row, int column) {
    var at = column - row.start;
    for (var i = row.start; i < column; i++) {
      if (line.codeUnitAt(i) == _tab) at += _spacesOf(line, row, i) - 1;
    }
    return at;
  }

  /// The row's text as spans.
  TextSpan _spans(
    String line,
    CodeRow row,
    List<CodeRun> runs, {
    CodeMarkKind? mark,
    CodeSelection? selection,
    Iterable<CodeSelection> found = const [],
    CodeSelection? composing,
  }) {
    final cuts = <int>{row.start, row.end};
    for (final run in runs) {
      if (run.start > row.start && run.start < row.end) cuts.add(run.start);
    }
    int within(CodePosition place) => place.line < row.line
        ? row.start
        : place.line > row.line
        ? row.end
        : place.column.clamp(row.start, row.end);
    var from = 0, to = 0;
    if (selection != null) {
      from = within(selection.start);
      to = within(selection.end);
      cuts
        ..add(from)
        ..add(to);
    }
    final places = [
      for (final place in found) (within(place.start), within(place.end)),
    ];
    for (final (start, end) in places) {
      cuts
        ..add(start)
        ..add(end);
    }
    var composed = 0, composedTo = 0;
    if (composing != null) {
      composed = within(composing.start);
      composedTo = within(composing.end);
      cuts
        ..add(composed)
        ..add(composedTo);
    }
    for (var i = row.start; i < row.end; i++) {
      if (line.codeUnitAt(i) == _tab) {
        cuts
          ..add(i)
          ..add(i + 1);
      }
    }
    final at = cuts.toList()..sort();
    final behind = tint(mark);
    final onRow = CodeColors.of(colors, background: behind);
    final selected = CodeColors.of(
      colors,
      background: Color.alphaBlend(
        colors.textSelection,
        behind ?? colors.bgSecondary,
      ),
    );
    final foundFill = _thin(colors.attnBg, CodeSizes.foundTint);
    final foundOn = CodeColors.of(
      colors,
      background: Color.alphaBlend(foundFill, behind ?? colors.bgSecondary),
    );
    // The place the search stands at is a block in the attention ink.
    final current = KitInks.of(colors).attention;
    final spans = <InlineSpan>[];
    var run = 0;
    for (var i = 0; i + 1 < at.length; i++) {
      final start = at[i], end = at[i + 1];
      while (run + 1 < runs.length && runs[run].end <= start) {
        run++;
      }
      final token = runs.isEmpty ? CodeToken.plain : runs[run].token;
      final inSelection = selection != null && start >= from && end <= to;
      final inFound = places.any((p) => start >= p.$1 && end <= p.$2);
      final isTab = line.codeUnitAt(start) == _tab;
      final (palette, fill) = inSelection && inFound
          ? (null, current)
          : inSelection
          ? (selected, colors.textSelection)
          : inFound
          ? (foundOn, foundFill)
          : (onRow, null);
      spans.add(
        TextSpan(
          text: isTab
              ? ' ' * _spacesOf(line, row, start)
              : line.substring(start, end).replaceAll(_hidden, _shown),
          style: TextStyle(
            color: palette?[token] ?? colors.bgSecondary,
            backgroundColor: fill,
            decoration: start >= composed && end <= composedTo
                ? TextDecoration.underline
                : null,
          ),
        ),
      );
    }
    // The line break is selected too.
    if (selection != null &&
        row.last &&
        selection.end.line > row.line &&
        !(CodePosition(row.line, row.end) < selection.start)) {
      spans.add(
        TextSpan(
          text: ' ',
          style: TextStyle(backgroundColor: colors.textSelection),
        ),
      );
    }
    return TextSpan(style: style, children: spans);
  }

  Widget text(
    String line,
    CodeRow row,
    List<CodeRun> runs, {
    CodeMarkKind? mark,
    CodeSelection? selection,
    Iterable<CodeSelection> found = const [],
    CodeSelection? composing,
  }) => Text.rich(
    _spans(
      line,
      row,
      runs,
      mark: mark,
      selection: selection,
      found: found,
      composing: composing,
    ),
    softWrap: false,
    maxLines: 1,
    textDirection: TextDirection.ltr,
    strutStyle: _strut,
  );

  Widget message(String text) => Text(
    text,
    softWrap: false,
    maxLines: 1,
    strutStyle: _strut,
    style: style,
  );

  T _laidOut<T>(String line, CodeRow row, T Function(TextPainter) read) {
    final painter = TextPainter(
      text: _spans(line, row, const []),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      strutStyle: _strut,
      maxLines: 1,
    )..layout();
    final value = read(painter);
    painter.dispose();
    return value;
  }

  /// Where [column] is in its row.
  double xOf(String line, CodeRow row, int column) {
    // The caret, a handle and a bracket ask for the same places over and over.
    final key = (line, row.start, row.end, column);
    if (_xs[key] case final x?) return x;
    if (_xs.length >= _keep) _xs.clear();
    return _xs[key] = _laidOut(
      line,
      row,
      (painter) => painter
          .getOffsetForCaret(
            TextPosition(offset: _drawnAt(line, row, column)),
            Rect.zero,
          )
          .dx,
    );
  }

  final _xs = <(String, int, int, int), double>{};
  static const _keep = 16;

  /// The column next to [x] in a row.
  int columnAt(String line, CodeRow row, double x) {
    final drawn = _laidOut(
      line,
      row,
      (painter) => painter.getPositionForOffset(Offset(x, height / 2)).offset,
    );
    var column = row.start, at = 0;
    while (column < row.end) {
      final wide = line.codeUnitAt(column) == _tab
          ? _spacesOf(line, row, column)
          : 1;
      if (at + (wide + 1) ~/ 2 > drawn) break;
      at += wide;
      column++;
    }
    return column;
  }
}

/// The start of a row: its line's number and mark.
class CodeGutter extends StatelessWidget {
  const CodeGutter({
    super.key,
    required this.width,
    required this.style,
    required this.number,
    required this.mark,
    required this.icons,
    this.current = false,
  });

  final double width;
  final CodeLineStyle style;

  /// Null in a row that goes on with a line, or that holds a message.
  final int? number;
  final CodeMark? mark;

  /// Whether there is room for icons.
  final bool icons;

  /// Whether the caret is in this line.
  final bool current;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mark = this.mark;
    final kind = mark?.kind;
    final number = this.number;
    final gutter = Container(
      width: width,
      height: style.height,
      color: style.tint(kind) ?? c.bgSecondary,
      child: Row(
        children: [
          SizedBox(
            width: CodeSizes.markBar,
            height: style.height,
            child: kind == null
                ? null
                : ColoredBox(color: CodeLineStyle.ink(kind, c)),
          ),
          const Gap(Space.sm),
          if (icons) ...[
            SizedBox(
              width: IconSize.xs.px,
              child: number == null || kind == null
                  ? null
                  : switch (kind) {
                      CodeMarkKind.error => Icon20(
                        Ico.circleAlert,
                        size: IconSize.xs,
                        color: CodeLineStyle.ink(kind, c),
                      ),
                      CodeMarkKind.warning => Icon20(
                        Ico.triangleAlert,
                        size: IconSize.xs,
                        color: CodeLineStyle.ink(kind, c),
                      ),
                      CodeMarkKind.changed => null,
                    },
            ),
            const Gap(Space.xxs),
          ],
          Expanded(
            child: Text(
              number == null ? '' : '$number',
              textAlign: TextAlign.right,
              softWrap: false,
              maxLines: 1,
              style: style.style.copyWith(
                color: kind == null && !current
                    ? c.textTertiary
                    : c.textPrimary,
              ),
            ),
          ),
          const Gap(Space.sm),
        ],
      ),
    );
    if (kind == null || number == null) return ExcludeSemantics(child: gutter);
    return Semantics(
      container: true,
      label: switch (kind) {
        CodeMarkKind.error => 'Error in line $number',
        CodeMarkKind.warning => 'Warning in line $number',
        CodeMarkKind.changed => 'Line $number changed',
      },
      excludeSemantics: true,
      child: gutter,
    );
  }
}
