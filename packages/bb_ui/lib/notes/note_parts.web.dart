// A note's blocks on the web: `ul` and `ol`, `details`, `pre`, `table`, `img`,
// and columns that the browser stacks by itself.
import 'dart:math' as math;

import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../foundation/block.web.dart';
import '../foundation/pressable.web.dart';
import '../tokens.dart';
import 'note_data.dart';
import 'note_parts.dart';

const _gap = EdgeInsets.symmetric(vertical: Layout.blockRowGap / 2);

/// What fades a scroller out at an edge that cuts it off, on the side that has
/// more. The scroll position drives it without a script; a browser that cannot
/// do that shows everything.
const _fade = PageRules([
  '@property --bb-fade-left{syntax:"<length>";inherits:false;initial-value:0px}',
  '@property --bb-fade-right{syntax:"<length>";inherits:false;initial-value:0px}',
  // Where there is nothing to scroll the timeline is idle and nothing fades.
  // A state of the scroll position, not motion: kept where motion is reduced.
  '@layer r{@supports (animation-timeline:scroll()){[data-fade-x]{'
      '-webkit-mask-image:linear-gradient(to right,transparent,black var(--bb-fade-left),black calc(100% - var(--bb-fade-right)),transparent);'
      'mask-image:linear-gradient(to right,transparent,black var(--bb-fade-left),black calc(100% - var(--bb-fade-right)),transparent);'
      'animation:bbfade-left 1ms linear both,bbfade-right 1ms linear both!important;'
      'animation-timeline:scroll(self inline),scroll(self inline)!important;'
      'animation-range:0px ${NoteSizes.cutFade}px,calc(100% - ${NoteSizes.cutFade}px) 100%!important}'
      // The mask cuts what is outside the box, so the ring is drawn inside.
      '[data-fade-x]:focus-visible{outline-offset:-2px}}}',
  '@keyframes bbfade-left{to{--bb-fade-left:${NoteSizes.cutFade}px}}',
  '@keyframes bbfade-right{from{--bb-fade-right:${NoteSizes.cutFade}px}to{--bb-fade-right:0px}}',
]);

/// The keyboard scrolls what is wider than its room.
const _sideways = {'tabindex': '0', 'data-fade-x': ''};

Widget webNoteList(BuildContext context, NoteList list) => Dom(
  tag: list.ordered ? 'ol' : 'ul',
  attrs: {if (list.ordered && list.start != 1) 'start': '${list.start}'},
  fill: true,
  children: [
    for (final item in list.items)
      Dom(
        tag: 'li',
        children: [
          Padding(
            padding: _gap,
            child: NoteRow(
              fill: item.fill,
              child: Dom(
                css: {
                  'flex-direction': 'row',
                  'align-items': 'flex-start',
                  'column-gap': px(item.gap),
                },
                children: [
                  _marker(item),
                  Dom(css: const {'flex': '1 1 0'}, children: [item.body]),
                ],
              ),
            ),
          ),
          ?item.below,
        ],
      ),
  ],
);

/// A check box is drawn as the kit's and said as one that only shows: a button
/// that cannot be pressed would be read as a disabled control.
Widget _marker(NoteListItem item) {
  final check = item.check;
  return Dom(
    attrs: {
      if (check == null)
        'aria-hidden': 'true'
      else ...{
        'role': 'checkbox',
        'aria-checked': '${check.checked}',
        'aria-readonly': 'true',
        'aria-label': check.label,
      },
    },
    css: const {'flex': 'none'},
    children: [
      Dom(attrs: const {'inert': ''}, children: [item.marker]),
    ],
  );
}

// Whether it is open, and asking for the other, is the browser's.
// Not on the web, NoteToggle: open, onToggle
Widget webNoteToggle(BuildContext context, NoteToggle toggle) {
  // The room NoteRow gives, around the summary: what is pressed is the line.
  final pad = context.touch ? NoteSizes.touchPad : NoteSizes.pad;
  // A filled line's words stand inside its fill, as in any row.
  final inset = toggle.fill == null ? 0.0 : Space.md;
  return Dom(
    tag: 'details',
    attrs: const {'data-note-toggle': ''},
    css: const {'display': 'block'},
    children: [
      PageRules([
        '[data-note-toggle]>summary{list-style:none;cursor:pointer}',
        '[data-note-toggle]>summary::-webkit-details-marker{display:none}',
        '[data-note-toggle]>summary>[data-ring]{display:none}',
        '[data-note-toggle]>summary:focus-visible>[data-ring]{display:block}',
        '[data-note-toggle][open]>summary [data-turn]{transform:rotate(90deg)}',
        '@media (prefers-reduced-motion:no-preference){'
            '[data-note-toggle]>summary [data-turn]'
            '{transition:transform ${Motion.fast.inMilliseconds}ms ${Motion.ease.css}}}',
      ]),
      Dom(
        tag: 'summary',
        css: {
          'display': 'block',
          'position': 'relative',
          'z-index': '0',
          'margin':
              '${px(Layout.blockRowGap / 2 + pad)} '
              '${px(Layout.blockPaddingX + inset)}',
        },
        children: [
          if (toggle.fill case final fill?)
            Dom(
              css: {
                'position': 'absolute',
                'inset': '${px(-pad)} ${px(-inset)}',
                'z-index': '-1',
                'background-color': fill.css,
                'clip-path': polygon(cutCorners(context.shape.ctl)),
              },
            ),
          toggle.row(
            Dom(
              attrs: const {'data-turn': '', 'aria-hidden': 'true'},
              children: [toggle.mark(context)],
            ),
          ),
          focusRingLayer(context, Radii.uneven(Radii.sm)),
        ],
      ),
      ?toggle.below,
    ],
  );
}

Widget webNoteCode(BuildContext context, NoteCode code) => Dom(
  tag: 'pre',
  attrs: _sideways,
  css: const {'display': 'block', 'overflow-x': 'auto', 'font': 'inherit'},
  children: [
    _fade,
    Dom(
      tag: 'code',
      css: const {'display': 'block', 'width': 'max-content'},
      children: [code.drawn(context, code.text)],
    ),
  ],
);

Widget webNoteTableView(BuildContext context, NoteTableView view) {
  final colors = context.colors;
  final table = view.table;
  final columns = table.columns;
  if (columns == 0) return const SizedBox.shrink();
  final line = '${px(Stroke.hair)} solid ${colors.borderSubtle.css}';
  final (whole, room) = _wholeHeads(
    table,
    ts(context.type.body, colors.textPrimary).fontSize!,
  );
  final key = '${room.ceil()}';
  Widget row(List<NoteCell> cells, int at, {bool head = false}) => Dom(
    tag: 'tr',
    css: {if (head) 'background-color': colors.bgSecondary.css},
    children: [
      for (var i = 0; i < columns; i++)
        Dom(
          tag: head ? 'th' : 'td',
          attrs: {
            if (head) 'scope': 'col',
            if (head && whole.contains(i)) 'data-whole': '',
          },
          css: {
            'padding': '${px(Space.xs)} ${px(Space.md)}',
            'vertical-align': 'top',
            'text-align': 'start',
            'font-weight': 'inherit',
            if (i > 0) 'border-left': line,
            if (at > 0) 'border-top': line,
          },
          children: [
            // The browser sizes a column by its widest cell, which is no wider
            // than this, and lets the words fill the column it gave.
            Dom(
              css: {
                'max-width': px(NoteSizes.tableColumnMost - 2 * Space.md),
                'min-width': '100%',
              },
              children: [
                view.words(
                  context,
                  i < cells.length ? cells[i] : const [],
                  i,
                  head: head,
                ),
              ],
            ),
          ],
        ),
    ],
  );
  final first = table.head.isEmpty ? 0 : 1;
  return Dom(
    css: const {'overflow-x': 'auto', 'container-type': 'inline-size'},
    attrs: _sideways,
    children: [
      _fade,
      // A column keeps its longest word whole, and its head while all of them
      // fit.
      PageRules([
        '[data-note-table] *{overflow-wrap:break-word!important}',
        if (whole.isNotEmpty)
          '@container (min-width:${key}px){'
              '[data-note-table="$key"] [data-whole] *'
              '{white-space:pre!important}}',
      ]),
      Dom(
        css: const {'min-width': 'min-content'},
        children: [
          Container(
            decoration: BlockDecoration(
              borderRadius: Radii.uneven(Radii.sm),
              border: Border.all(color: colors.border, width: Stroke.hair),
            ),
            padding: const EdgeInsets.all(Stroke.hair),
            child: Dom(
              tag: 'table',
              attrs: {'data-note-table': key},
              css: const {
                'display': 'table',
                'width': '100%',
                'table-layout': 'auto',
                'border-collapse': 'collapse',
              },
              children: [
                if (table.head.isNotEmpty)
                  Dom(tag: 'thead', children: [row(table.head, 0, head: true)]),
                Dom(
                  tag: 'tbody',
                  children: [
                    for (final (i, cells) in table.rows.indexed)
                      row(cells, i + first),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ],
  );
}

/// The columns of [table] whose head fits one line of a column, and the room in
/// which all of those do, each other column keeping its longest word.
(Set<int>, double) _wholeHeads(NoteTable table, double size) {
  const most = NoteSizes.tableColumnMost - 2 * Space.md;
  final whole = <int>{};
  var room = 2 * Stroke.hair;
  for (var i = 0; i < table.columns; i++) {
    String text(List<NoteCell> cells) =>
        i < cells.length ? cells[i].map((span) => span.text).join() : '';
    var wide = 0.0;
    for (final cells in table.rows) {
      for (final word in text(cells).split(_spaces)) {
        wide = math.max(wide, _ems(word) * size);
      }
    }
    final head = _ems(text(table.head)) * size;
    if (head > 0 && head <= most) {
      whole.add(i);
      wide = math.max(wide, head);
    }
    room += math.min(wide, most) + 2 * Space.md;
  }
  return (whole, room);
}

final _spaces = RegExp(r'\s+');
final _narrow = RegExp(r"[ .,:;'!|()\[\]Iijlrtf]");
final _broad = RegExp('[mwMW@%]');
final _tall = RegExp('[A-Z0-9]');

/// How wide [words] are, in ems of the page's font, rather more than less.
double _ems(String words) {
  var ems = 0.0;
  for (final rune in words.runes) {
    final letter = String.fromCharCode(rune);
    ems += rune >= _square
        ? 1.2
        : _broad.hasMatch(letter)
        ? .95
        : _narrow.hasMatch(letter)
        ? .36
        : _tall.hasMatch(letter)
        ? .7
        : .59;
  }
  return ems;
}

/// From here on, letters are about as wide as high.
const _square = 0x2e80;

Widget webNoteColumns(BuildContext context, NoteColumns view) {
  // Each takes a share of the line while the line holds them all; else its
  // basis is far wider than the line, and it has one to itself.
  final basis = 'calc((${px(view.least)} - 100%) * 999)';
  return Dom(
    fill: true,
    css: {
      'flex-direction': 'row',
      'flex-wrap': 'wrap',
      'align-items': 'flex-start',
      'column-gap': px(NoteSizes.columnGap),
    },
    children: [
      for (final column in view.columns)
        Dom(css: {'flex': '1 1 $basis'}, children: [column]),
    ],
  );
}

Widget webNoteImage(BuildContext context, NoteImage picture) => Dom(
  css: {
    'align-self': 'center',
    'margin': '0 auto',
    'width': '${picture.width ?? 100}%',
    'min-width': 'min(100%,${px(NoteSizes.imageLeast)})',
  },
  children: [
    Dom(
      tag: 'img',
      attrs: {
        'src': picture.image?.url ?? picture.url,
        'alt': picture.label,
        'loading': 'lazy',
      },
      css: {
        // The words that stand where a picture did not come.
        ...ts(
          context.type.ui,
          context.colors.textTertiary,
          weight: Weight.regular,
        ).css,
        'display': 'block',
        'width': '100%',
        'height': 'auto',
        'clip-path': polygon(cutCorners(Radii.uneven(Radii.lg))),
      },
    ),
    ?picture.caption,
  ],
);

Widget webNoteTocLink(BuildContext context, NoteTocLink link) =>
    PartLink(part: link.id, child: link.child);
