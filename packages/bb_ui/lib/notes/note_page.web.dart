// A note's sheet on the web: the browser fits it to the window.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'note_page.dart';

Widget webNoteSheet(BuildContext context, NoteSheet sheet) {
  String sides(EdgeInsets e) =>
      '${px(e.top)} ${px(e.right)} ${px(e.bottom)} ${px(e.left)}';
  final above = sheet.above;
  return Dom(
    css: const {'align-items': 'stretch'},
    children: [
      PageRules([
        // The kit's box paints its shape behind its padded content.
        '@media (max-width:${cssNum(NoteSizes.fills)}px){'
            '[data-note-sheet]{margin-top:0!important}'
            '[data-note-above]{padding:0 ${px(NoteSizes.narrowSheetPadding.right)} '
            '0 ${px(NoteSizes.narrowSheetPadding.left)}!important}'
            '[data-note-sheet]>*>[aria-hidden]>*{clip-path:none!important}'
            '[data-note-sheet]>*>:not([aria-hidden])'
            '{padding:${sides(NoteSizes.narrowSheetPadding)}!important}}',
      ]),
      if (above != null)
        ColoredBox(
          color: context.colors.bgTertiary,
          child: Dom(
            attrs: const {'data-note-above': ''},
            css: {
              'margin': '0 auto',
              'width': '100%',
              'max-width': px(NoteSizes.sheet),
              'box-sizing': 'border-box',
            },
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.md),
                child: Align(alignment: Alignment.centerLeft, child: above),
              ),
            ],
          ),
        ),
      Dom(
        attrs: const {'data-note-sheet': ''},
        css: {
          'align-self': 'center',
          'width': '100%',
          'max-width': px(NoteSizes.sheet),
          'margin-top': px(above == null ? Space.xxl : 0),
        },
        children: [
          Container(
            decoration: BlockDecoration(
              color: context.colors.bgPrimary,
              borderRadius: Radii.uneven(Radii.sheet),
            ),
            padding: NoteSizes.sheetPadding,
            child: sheet.child,
          ),
        ],
      ),
    ],
  );
}

Widget webNoteDesk(BuildContext context, NoteDesk desk) {
  final colors = context.colors;
  // What holds the sheet grows to the window's height, which puts the line
  // under it at the foot.
  const page = '[data-note-desk]>[data-room]>[data-scroll]';
  return Dom(
    attrs: const {'data-note-desk': ''},
    css: {'background-color': colors.bgTertiary.css},
    fill: true,
    children: [
      PageRules([
        // The scrolled page is the window's height, however short its note.
        '[data-note-desk]>[data-room]{flex:1 1 auto!important}',
        '@media (max-width:${cssNum(NoteSizes.fills)}px){'
            '[data-note-desk]{background-color:${colors.bgPrimary.css}!important}'
            '$page>*,$page :has([data-note-sheet]){flex:1 0 auto!important}}',
      ]),
      SingleChildScrollView(controller: desk.controller, child: desk.child),
    ],
  );
}
