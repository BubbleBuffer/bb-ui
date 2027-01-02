// A note's words on the web: `strong`, `em`, `del`, `code` and real links.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../icons/icons.dart';
import '../pages/page_frame.dart' show pageLinkTap;
import '../tokens.dart';
import 'note_data.dart';
import 'note_text.dart';

const _inline = {'display': 'inline'};

/// A part in another font does not make its line higher: the paragraph says how
/// high a line is.
const _otherFont = {'display': 'inline', 'line-height': '0'};

Widget webNoteText(BuildContext context, NoteText words) {
  final colors = context.colors;
  final style = words.style;
  final open = words.onLinkTap ?? pageLinkTap(context);
  Widget run(int i, NoteSpan span) {
    final (before, after) = noteFillBorders(words.spans, i);
    final left = before ? 0.0 : NoteSizes.washOut;
    final right = after ? 0.0 : NoteSizes.washOut;
    final own = noteSpanStyle(style, span, colors);
    // `code` brings a font of the browser's with it.
    final apart =
        span.code ||
        own.fontFamily != style.fontFamily ||
        own.fontSize != style.fontSize;
    final inline = apart ? _otherFont : _inline;
    final fill = (span.color?.fill ?? false) ? own.backgroundColor?.css : null;
    Widget made = Dom(
      tag: 'span',
      text: span.text,
      css: {
        ...own.css,
        ...inline,
        // Wider than its word, on each line it takes, and moves nothing.
        if (fill != null) ...{
          // As high as the line less the room between two, whatever the font:
          // the browser's own background is as high as the letters, which on a
          // heading's short line runs into the line below.
          'background-color': 'transparent',
          'background-image': 'linear-gradient($fill,$fill)',
          'background-size':
              '100% ${px(style.fontSize! * style.height! - NoteSizes.washGap)}',
          'background-position': 'center',
          'background-repeat': 'no-repeat',
          'padding': '0 ${px(right)} 0 ${px(left)}',
          'margin': '0 ${px(-right)} 0 ${px(-left)}',
          '-webkit-box-decoration-break': 'clone',
          'box-decoration-break': 'clone',
        },
      },
    );
    for (final tag in [
      if (span.code) 'code',
      if (span.bold) 'strong',
      if (span.italic) 'em',
      if (span.strike) 'del',
    ]) {
      made = Dom(
        tag: tag,
        // The words draw their own line; `del`'s would lie on top of it.
        css: {...inline, if (tag == 'del') 'text-decoration': 'none'},
        children: [made],
      );
    }
    final url = span.url;
    if (url == null) return made;
    return Dom(
      tag: 'a',
      attrs: {'href': url},
      css: inline,
      on: open == null
          ? null
          : {
              'click': (event) {
                keepFocus(event);
                open(url);
              },
            },
      children: [made],
    );
  }

  return Dom(
    tag: words.paragraph ? 'p' : 'span',
    css: {
      ...style.css,
      // Each part draws its line; one more from around them would double it.
      'text-decoration-line': 'none',
      'display': 'block',
      'white-space': 'pre-wrap',
      'overflow-wrap': 'anywhere',
      // An empty line keeps its height.
      'min-height': px(style.fontSize! * style.height!),
      if (words.align != TextAlign.start) 'text-align': words.align.name,
    },
    children: [
      for (final (i, span) in words.spans.indexed) ...[
        if (span.page && span.icon != null)
          Dom(
            tag: 'span',
            text: '${span.icon} ',
            css: {...style.css, 'display': 'inline'},
          )
        else if (span.page)
          Dom(
            tag: 'span',
            css: {
              'display': 'inline-block',
              'vertical-align': 'middle',
              'margin-right': px(Space.hair),
            },
            children: [
              Icon20(Ico.page, size: IconSize.xs, color: colors.iconSecondary),
            ],
          ),
        run(i, span),
      ],
    ],
  );
}
