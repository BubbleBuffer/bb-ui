// The diff view: line numbers, added and removed lines on tinted rows, as in
// the Scene D file preview (`.fl` rows in the mockup). Added lines sit on the
// constructive tint, removed lines on the danger tint with the text struck
// through, context on the surface-2 well. Numbers are the new file's; a
// removed line has none. The code has the colours of the file's language when
// the app gives that one with CodeLanguages.

import 'dart:math' as math;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../../chat_model.dart';
import '../../code/code_language.dart';
import '../../code/code_rows.dart';
import '../../code/code_scope.dart';
import '../../code/code_text.dart';
import '../../code/code_tokens.dart';
import '../shared/row_parts.dart';
import '../theme/kit_tokens.dart';
import '../theme/theme.dart';

/// [diff] with each hunk cut to the changed lines and [context] unchanged
/// lines around them; the runs left out become the break between hunks. The
/// same object comes back when nothing is cut.
FileDiff trimDiffContext(FileDiff diff, int context) {
  var cut = false;
  final hunks = <DiffHunk>[];
  for (final hunk in diff.hunks) {
    final lines = hunk.lines;
    final keep = List<bool>.filled(lines.length, false);
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].op == DiffOp.ctx) continue;
      for (var k = i - context; k <= i + context; k++) {
        if (k >= 0 && k < lines.length) keep[k] = true;
      }
    }
    // A hunk with no change stays whole.
    if (!lines.any((l) => l.op != DiffOp.ctx)) {
      hunks.add(hunk);
      continue;
    }
    var oldNo = hunk.oldStart, newNo = hunk.newStart;
    final run = <DiffLine>[];
    var runOld = 0, runNew = 0;
    void flush() {
      if (run.isEmpty) return;
      hunks.add(DiffHunk(oldStart: runOld, newStart: runNew, lines: [...run]));
      run.clear();
    }

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (keep[i]) {
        if (run.isEmpty) {
          runOld = oldNo;
          runNew = newNo;
        }
        run.add(line);
      } else {
        cut = true;
        flush();
      }
      if (line.op != DiffOp.add) oldNo++;
      if (line.op != DiffOp.del) newNo++;
    }
    flush();
  }
  return cut
      ? FileDiff(path: diff.path, change: diff.change, hunks: hunks)
      : diff;
}

class DiffView extends StatefulWidget {
  const DiffView(this.diff, {super.key, this.lineNumbers = true});

  final FileDiff diff;

  /// Whether to draw the number gutter.
  final bool lineNumbers;

  @override
  State<DiffView> createState() => _DiffViewState();
}

class _DiffViewState extends State<DiffView> {
  FileDiff? _diff;
  CodeLanguage? _language;

  /// The runs of each hunk's lines; without a language there are none.
  List<List<List<CodeRun>>> _runs = const [];

  void _color(CodeLanguage? language) {
    if (identical(_diff, widget.diff) && identical(_language, language)) return;
    _diff = widget.diff;
    _language = language;
    _runs = [
      if (language != null)
        for (final hunk in widget.diff.hunks) _hunk(language, hunk.lines),
    ];
  }

  /// The removed lines are read with the old text around them, the others with
  /// the new one: a comment that is taken away colours nothing that stays.
  static List<List<CodeRun>> _hunk(CodeLanguage language, List<DiffLine> all) {
    CodeColoring read(DiffOp without) => language.color()
      ..setLines([
        for (final line in all)
          if (line.op != without) line.text,
      ]);
    final before = read(DiffOp.add), after = read(DiffOp.del);
    var old = 0, now = 0;
    return [
      for (final line in all)
        switch (line.op) {
          DiffOp.del => before.runs(old++),
          DiffOp.add => after.runs(now++),
          DiffOp.ctx => () {
            old++;
            return after.runs(now++);
          }(),
        },
    ];
  }

  @override
  Widget build(BuildContext context) {
    final diff = widget.diff, lineNumbers = widget.lineNumbers;
    _color(CodeLanguages.find(context, diff.path));
    final t = context.bb;
    final spec = t.typeScale.code;
    final rows = <Widget>[];
    for (var h = 0; h < diff.hunks.length; h++) {
      if (h > 0) rows.add(_Gap(lineNumbers: lineNumbers));
      rows.addAll(
        _hunkRows(diff.hunks[h], _runs.isEmpty ? null : _runs[h], spec),
      );
    }
    return Semantics(
      container: true,
      label: 'Diff of ${diff.path}, +${diff.added} −${diff.removed}',
      child: BlockClip(
        borderRadius: BorderRadius.circular(Radii.sm),
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: constraints.hasBoundedWidth
                    ? constraints.maxWidth
                    : 0,
              ),
              child: IntrinsicWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: rows,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _hunkRows(
    DiffHunk hunk,
    List<List<CodeRun>>? runs,
    TypeSpec spec,
  ) {
    var n = hunk.newStart;
    final rows = <Widget>[];
    for (final (i, line) in hunk.lines.indexed) {
      final number = switch (line.op) {
        DiffOp.del => null,
        _ => n,
      };
      if (line.op != DiffOp.del) n++;
      rows.add(
        _DiffRow(
          line: line,
          runs: runs?[i],
          number: number,
          spec: spec,
          lineNumbers: widget.lineNumbers,
        ),
      );
    }
    return rows;
  }
}

class _DiffRow extends StatelessWidget {
  const _DiffRow({
    required this.line,
    required this.runs,
    required this.number,
    required this.spec,
    required this.lineNumbers,
  });

  final DiffLine line;

  /// Null without colours.
  final List<CodeRun>? runs;
  final int? number;
  final TypeSpec spec;
  final bool lineNumbers;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    // The tint says what changed; the text stays in the ink that reads on it.
    final (bg, ink, sign) = switch (line.op) {
      DiffOp.add => (t.constructive, t.ink, '+'),
      DiffOp.del => (t.danger, t.ink, '−'),
      DiffOp.ctx => (t.surface2, t.muted, ''),
    };
    final text = line.text.isEmpty ? ' ' : line.text;
    final indent = text.length - text.trimLeft().length;
    final runs = this.runs;
    final code = CodeColors.of(t.colors, background: bg);
    final style = monoStyle(spec, runs == null ? ink : code[CodeToken.plain])
        .copyWith(
          decoration: line.op == DiffOp.del
              ? TextDecoration.lineThrough
              : TextDecoration.none,
          decorationThickness: Stroke.hair,
        );
    return ColoredBox(
      color: bg,
      child: Padding(
        padding: const EdgeInsets.only(right: Space.lg),
        child: Row(
          children: [
            if (lineNumbers)
              SizedBox(
                width: KitSizes.diffGutter,
                child: Padding(
                  padding: const EdgeInsets.only(right: Space.sm),
                  child: Text(
                    number == null ? '' : '$number',
                    textAlign: TextAlign.right,
                    style: monoStyle(spec, t.faint),
                  ),
                ),
              )
            else
              const Gap(Space.sm),
            SizedBox(
              width: KitSizes.diffSign,
              child: Text(
                sign,
                textAlign: TextAlign.center,
                style: monoStyle(spec, line.op == DiffOp.ctx ? t.faint : ink),
              ),
            ),
            Text.rich(
              TextSpan(
                children: [
                  // A line that strikes out starts with the text.
                  TextSpan(
                    text: CodeRows.spaced(text.substring(0, indent)),
                    style: const TextStyle(decoration: TextDecoration.none),
                  ),
                  ...codeSpans(text, [
                    if (runs == null || line.text.isEmpty)
                      (start: indent, end: text.length, token: CodeToken.plain)
                    else
                      for (final run in runs)
                        if (run.end > indent)
                          (
                            start: math.max(run.start, indent),
                            end: run.end,
                            token: run.token,
                          ),
                  ], code),
                ],
              ),
              softWrap: false,
              style: style,
            ),
          ],
        ),
      ),
    );
  }
}

/// The break between two hunks.
class _Gap extends StatelessWidget {
  const _Gap({required this.lineNumbers});

  final bool lineNumbers;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    return ColoredBox(
      color: t.surface2,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: t.typeScale.codeSmall.line),
        child: Padding(
          padding: EdgeInsets.only(left: lineNumbers ? Space.xxxl : Space.sm),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('…', style: monoStyle(t.typeScale.codeSmall, t.faint)),
          ),
        ),
      ),
    );
  }
}
