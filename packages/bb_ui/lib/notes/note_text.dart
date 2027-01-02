// Words in their styles: a note's spans, with their links.

import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../icons/icons.dart';
import '../pages/page_frame.dart' show pageLinkTap;
import '../tokens.dart';
import 'note_data.dart';

/// How [span] stands in words styled [base]; without its colour's fill where
/// that is painted apart, as [fill] false says.
TextStyle noteSpanStyle(
  TextStyle base,
  NoteSpan span,
  AppColors colors, {
  bool fill = true,
}) {
  var style = span.bold ? base.withWeight(Weight.strong) : base;
  if (span.italic) style = style.copyWith(fontStyle: FontStyle.italic);
  if (span.code) {
    style = inlineCodeStyle(
      style,
      colors.inlineCodeText,
    ).copyWith(backgroundColor: colors.inlineCodeBg);
  }
  if (span.date) {
    style = dateStyle(
      style,
      colors.textSecondary,
    ).copyWith(backgroundColor: colors.bgSecondary);
  }
  if (span.color case final color?) {
    if (!color.fill) {
      style = style.copyWith(color: colors.contentText(color.color));
    } else if (fill) {
      style = style.copyWith(backgroundColor: colors.contentFill(color.color));
    }
  }
  // A mention of a note that leads nowhere is as quiet as a file that is not
  // there.
  if (span.page && span.url == null && span.color == null) {
    style = style.copyWith(color: colors.textTertiary);
  }
  // A mention of a note keeps the words' colour under a quiet line.
  final link = span.url != null && !span.page;
  final mention = span.url != null && span.page;
  if (link) style = style.copyWith(color: colors.accentInk);
  final lines = [
    if (base.decoration == TextDecoration.lineThrough || span.strike)
      TextDecoration.lineThrough,
    if (link || mention || span.underline) TextDecoration.underline,
  ];
  if (lines.isEmpty) return style;
  return style.copyWith(
    decoration: TextDecoration.combine(lines),
    decorationColor: link
        ? colors.accentInk
        : mention
        ? colors.textSecondary.withValues(alpha: Alpha.muted)
        : null,
    decorationThickness: Stroke.hair,
  );
}

/// Whether the fill of [span]'s colour, code or date meets another fill before
/// and after it, among [spans]: nothing but spaces stands between. It does not
/// reach past its words on such a side, so that the two stay apart.
(bool, bool) noteFillBorders(List<NoteSpan> spans, int span) {
  bool filled(NoteSpan s) => (s.color?.fill ?? false) || s.code || s.date;
  bool meets(int step) {
    for (var i = span + step; i >= 0 && i < spans.length; i += step) {
      if (filled(spans[i])) return true;
      if (spans[i].page || spans[i].text.trim().isNotEmpty) break;
    }
    return false;
  }

  return (meets(-1), meets(1));
}

/// The spans of one block as running text. A link with an address is sent to
/// [onLinkTap], or else as an [OpenLinkIntent] where an app answers one; on the
/// web it is a link to its address.
class NoteText extends StatefulWidget {
  const NoteText(
    this.spans, {
    super.key,
    required this.style,
    this.onLinkTap,
    this.align = TextAlign.start,
    this.paragraph = false,
  });

  final List<NoteSpan> spans;

  /// The style of words with none of their own.
  final TextStyle style;
  final ValueChanged<String>? onLinkTap;
  final TextAlign align;

  /// Whether these words are a paragraph of their own.
  final bool paragraph;

  @override
  State<NoteText> createState() => _NoteTextState();
}

class _NoteTextState extends State<NoteText> {
  final _taps = <TapGestureRecognizer>[];

  void _drop() {
    for (final tap in _taps) {
      tap.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _drop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _drop();
    final colors = context.colors;
    final open = widget.onLinkTap ?? pageLinkTap(context);
    TapGestureRecognizer? tap(String? url) {
      if (url == null || open == null) return null;
      final made = TapGestureRecognizer()..onTap = () => open(url);
      _taps.add(made);
      return made;
    }

    // A filled word's fill reaches past it, which a text style cannot say: it
    // is painted under the words, moving nothing.
    final washes = <_Wash>[];
    var at = 0;
    for (final (i, span) in widget.spans.indexed) {
      // An icon before a mention takes one place, a symbol its own letters.
      if (span.page) at += span.icon == null ? 1 : '${span.icon} '.length;
      if (span.color case final color? when color.fill) {
        final (before, after) = noteFillBorders(widget.spans, i);
        var wash = (
          start: at,
          end: at + span.text.length,
          color: colors.contentFill(color.color),
          before: before,
          after: after,
        );
        // One colour cut in two, as by a bold word in it, is one fill.
        if (washes.lastOrNull case final last?
            when last.end == at && last.color == wash.color) {
          washes.removeLast();
          wash = (
            start: last.start,
            end: wash.end,
            color: wash.color,
            before: last.before,
            after: after,
          );
        }
        washes.add(wash);
      }
      at += span.text.length;
    }

    final words = Text.rich(
      TextSpan(
        children: [
          for (final span in widget.spans) ...[
            if (span.page && span.icon != null)
              TextSpan(text: '${span.icon} ')
            else if (span.page)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(right: Space.hair),
                  child: Icon20(
                    Ico.page,
                    size: IconSize.xs,
                    color: colors.iconSecondary,
                  ),
                ),
              ),
            TextSpan(
              text: span.text,
              style: noteSpanStyle(widget.style, span, colors, fill: false),
              recognizer: tap(span.url),
            ),
          ],
        ],
      ),
      style: widget.style,
      textAlign: widget.align,
    );
    return washes.isEmpty ? words : _Washes(washes, child: words);
  }
}

/// From one place in the words to another, the colour behind them, and whether
/// another fill stands before and after.
typedef _Wash = ({int start, int end, Color color, bool before, bool after});

/// Paints [washes] under the paragraph below it, each a little wider than its
/// words on every line they take, and a little lower than the line, so that
/// fills stay apart.
class _Washes extends SingleChildRenderObjectWidget {
  const _Washes(this.washes, {required super.child});
  final List<_Wash> washes;

  @override
  _RenderWashes createRenderObject(BuildContext context) =>
      _RenderWashes(washes);

  @override
  void updateRenderObject(BuildContext context, _RenderWashes renderObject) {
    renderObject.washes = washes;
  }
}

class _RenderWashes extends RenderProxyBox {
  _RenderWashes(this._washes);

  List<_Wash> _washes;
  set washes(List<_Wash> value) {
    _washes = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    var words = child;
    while (words is RenderProxyBox) {
      words = words.child;
    }
    if (words is RenderParagraph) {
      for (final wash in _washes) {
        // One rect a line: words of two weights come as two boxes.
        final lines = <Rect>[];
        for (final box in words.getBoxesForSelection(
          TextSelection(baseOffset: wash.start, extentOffset: wash.end),
          boxHeightStyle: BoxHeightStyle.max,
        )) {
          final rect = box.toRect();
          if (lines.lastOrNull?.top == rect.top) {
            lines.add(lines.removeLast().expandToInclude(rect));
          } else {
            lines.add(rect);
          }
        }
        for (final (i, rect) in lines.indexed) {
          final open = i == 0 && wash.before;
          final close = i == lines.length - 1 && wash.after;
          context.canvas.drawRect(
            Rect.fromLTRB(
              rect.left - (open ? 0 : NoteSizes.washOut),
              rect.top + NoteSizes.washGap / 2,
              rect.right + (close ? 0 : NoteSizes.washOut),
              rect.bottom - NoteSizes.washGap / 2,
            ).shift(offset),
            Paint()..color = wash.color,
          );
        }
      }
    }
    super.paint(context, offset);
  }
}
