// A paragraph of inline markdown on the web: spans in one block.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../../foundation/block.web.dart';
import '../../tokens.dart';
import '../shared/row_parts.dart';
import '../theme/kit_tokens.dart';
import '../theme/theme.dart';
import 'markdown.dart';

/// Where the links of the Markdown below lead, for a page that knows: each is
/// then a link to there, which the browser follows by itself, or plain words
/// for one [of] has nothing for.
class LinkTargets extends InheritedWidget {
  const LinkTargets({super.key, required this.of, required super.child});
  final Uri? Function(String link) of;

  @override
  bool updateShouldNotify(LinkTargets old) => old.of != of;
}

Widget webMarkdownText(BuildContext context, MarkdownText paragraph) {
  final t = context.bb;
  final base = paragraph.style;
  final targets = context.dependOnInheritedWidgetOfExactType<LinkTargets>();
  final onPathTap =
      paragraph.onPathTap ?? PathTapScope.maybeOf(context)?.onPathTap;
  Widget run(MdSpan m) {
    // A link that leads nowhere is no link and does not look like one.
    final href = m.link == null || targets == null
        ? m.link
        : targets.of(m.link!)?.toString();
    final link = href == null ? null : m.link;
    if (m.code && link == null) {
      final path = onPathTap == null ? null : parseFilePath(m.text);
      final cut = Radii.uneven(Radii.sm);
      return Dom(
        // A path someone answers is a button of the same look.
        tag: path == null ? 'code' : 'button',
        text: m.text,
        attrs: {
          if (path != null) 'type': 'button',
          // The corners as the decoration names them, for the parity check.
          'data-cut':
              '${cut.topLeft.x},${cut.topRight.x},${cut.bottomRight.x},${cut.bottomLeft.x}',
        },
        on: path == null
            ? null
            : {
                'click': (event) {
                  keepFocus(event);
                  onPathTap!(path.$1, path.$2);
                },
              },
        css: {
          // One box in its line, as in Flutter: it goes to the next line whole, and
          // its cut corners are not cut from the half that stays behind.
          'display': 'inline-block',
          'overflow-wrap': 'anywhere',
          ...monoStyle(t.typeScale.code, t.codeInk).css,
          // Not the paragraph's weight: Flutter's widget takes none of its style.
          'font-variation-settings': 'normal',
          'background-color': t.codeBackground.css,
          'padding': '${px(Space.hair)} ${px(Space.xxs)}',
          'clip-path': polygon(cutCorners(cut)),
          if (path != null) ...{
            'border': '0',
            'cursor': 'pointer',
            ':hover|text-decoration': 'underline',
            ':focus-visible|text-decoration': 'underline',
          },
        },
      );
    }
    // A linked piece of code is the code's look in the link's colour.
    var style = m.code
        ? monoStyle(
            t.typeScale.code,
            t.codeInk,
          ).copyWith(backgroundColor: t.codeBackground)
        : (m.bold ? base.withWeight(Weight.strong) : base).copyWith(
            fontStyle: m.italic ? FontStyle.italic : null,
          );
    if (link != null) {
      style = style.copyWith(
        color: t.accentInk,
        decoration: TextDecoration.underline,
        decorationColor: t.accentInk,
      );
    }
    final tap = targets == null ? paragraph.onLinkTap : null;
    return Dom(
      tag: href == null ? 'span' : 'a',
      text: m.text,
      // A link stands in its line.
      css: {...style.css, if (link != null) 'display': 'inline'},
      // Where it leads, for tools, as Flutter marks its span.
      attrs: {'href': ?href, 'data-id': ?m.link},
      on: link == null || tap == null
          ? null
          : {
              'click': (event) {
                keepFocus(event);
                tap(link);
              },
            },
    );
  }

  return Dom(
    tag: paragraph.paragraph ? 'p' : 'div',
    css: {
      ...base.css,
      'display': 'block',
      'white-space': 'pre-wrap',
      if (paragraph.textAlign != null) 'text-align': paragraph.textAlign!.name,
    },
    children: [for (final m in parseMarkdownInline(paragraph.text)) run(m)],
  );
}

/// A real list: `ul`, or `ol` that starts at the list's own number. The markers
/// are the kit's, as words beside their items. A nested item is indented and
/// stays in the one list, as in Flutter.
Widget webMarkdownList(BuildContext context, MarkdownList widget) {
  final t = context.bb;
  final list = widget.list;
  final style = widget.body;
  final counters = <int, int>{};
  // The last number of each level, which is its widest: the marks of a level
  // are as wide as that one, as Flutter measures them.
  final seen = <int, int>{}, widest = <int, int>{};
  for (final item in list.items) {
    seen.removeWhere((level, _) => level > item.level);
    final number =
        list.start + (seen[item.level] = (seen[item.level] ?? 0) + 1) - 1;
    if (number > (widest[item.level] ?? 0)) widest[item.level] = number;
  }
  return Dom(
    tag: list.ordered ? 'ol' : 'ul',
    attrs: {if (list.ordered && list.start != 1) 'start': '${list.start}'},
    fill: true,
    children: [
      for (final (index, item) in list.items.indexed)
        () {
          counters.removeWhere((level, _) => level > item.level);
          final count = counters[item.level] = (counters[item.level] ?? 0) + 1;
          return Dom(
            tag: 'li',
            css: {
              'flex-direction': 'row',
              'align-items': 'flex-start',
              'padding':
                  '${px(index == 0 ? 0 : Space.xxs)} 0 0 ${px(Space.xs + item.level * Space.lg)}',
              if (list.ordered) 'column-gap': px(Space.xxs),
            },
            children: [
              Dom(
                tag: 'span',
                text: list.ordered ? '${list.start + count - 1}.' : '•',
                attrs: const {'aria-hidden': 'true'},
                css: {
                  ...style.copyWith(color: t.faint).css,
                  'display': 'block',
                  'flex': 'none',
                  'text-align': list.ordered ? 'right' : 'center',
                  if (!list.ordered) 'width': px(KitSizes.listMarker),
                  // Unseen under the mark, to hold the room of the widest.
                  if (list.ordered) ...{
                    '::after|content': '"${widest[item.level]}."',
                    '::after|display': 'block',
                    '::after|height': '0',
                    '::after|visibility': 'hidden',
                  },
                },
              ),
              Dom(
                css: const {'flex': '1 1 0'},
                children: [
                  MarkdownText(
                    item.text,
                    style: style,
                    onLinkTap: widget.onLinkTap,
                  ),
                ],
              ),
            ],
          );
        }(),
    ],
  );
}
