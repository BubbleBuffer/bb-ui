// The pages' shared parts on the web.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../chat/transcript/markdown.dart';
import '../foundation/pressable.web.dart';
import '../tokens.dart';
import 'page_parts.dart';
import 'page_text.dart';

/// The browser picks the dark picture, so a page needs no script to show it,
/// and knows the picture's measures before it is there.
Widget webPageShot(BuildContext context, PageShot shot) {
  final picture = shot.picture;
  String url(ImageProvider image) => (image as AssetImage).url;
  return Dom(
    tag: 'picture',
    css: const {'display': 'block', 'width': '100%', 'height': '100%'},
    children: [
      if (picture.dark case final dark?)
        Dom(
          tag: 'source',
          attrs: {'media': '(prefers-color-scheme:dark)', 'srcset': url(dark)},
        ),
      Dom(
        tag: 'img',
        attrs: {
          'src': url(picture.image),
          'alt': shot.alt,
          'width': cssNum(picture.size.width),
          'height': cssNum(picture.size.height),
        },
        css: {
          'display': 'block',
          'width': '100%',
          'height': '100%',
          'object-fit': 'cover',
          if (shot.alignment == Alignment.topCenter) 'object-position': 'top',
        },
      ),
    ],
  );
}

/// The contents list: links to the headings. A few lines of plain script mark
/// the one being read, so the page needs no other script for it.
Widget webScrollSpy(BuildContext context, ScrollSpy spy) => Dom(
  tag: 'ul',
  attrs: {'data-spy': cssNum(spy.line)},
  script: _reading,
  children: [
    for (final (index, part) in spy.parts.indexed)
      Dom(
        tag: 'li',
        css: const {'align-items': 'flex-start'},
        children: [
          () {
            Widget link(bool current) => PartLink(
              part: part.id,
              current: index == 0,
              child: spy.builder(part, current, () {}),
            );
            return States(
              rest: () => link(false),
              states: {'[aria-current=true]': () => link(true)},
            );
          }(),
        ],
      ),
  ],
);

/// The part being read is the last whose top has passed the line below the top
/// of what scrolls it, the page or a column of it, and the last one at its end.
const _reading = '''
for(const list of document.querySelectorAll('[data-spy]')){
const links=[...list.querySelectorAll('a')],line=+list.dataset.spy;let waiting=false;
const find=a=>document.getElementById(decodeURIComponent(a.hash.slice(1)));
const look=()=>{waiting=false;let on=0;
const root=document.documentElement;let box=links[0]&&find(links[0]);
while(box&&box!==root&&!(box.scrollHeight>box.clientHeight&&/auto|scroll/.test(getComputedStyle(box).overflowY)))box=box.parentElement;
box=box||root;const top=box===root?0:box.getBoundingClientRect().top+(parseFloat(getComputedStyle(box).scrollPaddingTop)||0);
links.forEach((a,i)=>{const part=find(a);if(part&&part.getBoundingClientRect().top-top<=line)on=i});
if(box.scrollTop>=box.scrollHeight-box.clientHeight-1)on=links.length-1;
links.forEach((a,i)=>i===on?a.setAttribute('aria-current','true'):a.removeAttribute('aria-current'))};
const soon=()=>{if(!waiting){waiting=true;requestAnimationFrame(look)}};
addEventListener('scroll',soon,{capture:true,passive:true});addEventListener('resize',soon,{passive:true});soon()}''';

/// A real table; it scrolls sideways where its columns do not fit.
Widget webPageTableBlock(BuildContext context, PageTableBlock block) {
  final c = context.colors;
  final ink = c.textPrimary;
  final table = block.table;
  // A row's line takes no room in Flutter's table, so the cells give it up:
  // the browser draws it at whole pixels.
  Widget cell(
    String tag,
    int column,
    String words,
    double line, [
    Weight? weight,
  ]) => Dom(
    tag: tag,
    css: {
      // Each cell is read as tall as its row, which percentage heights only
      // find in a cell that is given one.
      'height': '1px',
      'padding':
          '${px(Space.sm)} ${px(Space.sm)} ${px(Space.sm - line.floorToDouble())}',
      'vertical-align': 'top',
      'text-align': switch (column < table.align.length
          ? table.align[column]
          : PageColumnAlign.start) {
        PageColumnAlign.center => 'center',
        PageColumnAlign.end => 'end',
        PageColumnAlign.start => 'start',
      },
    },
    children: [
      Dom(
        css: const {'height': '100%'},
        children: [
          MarkdownText(
            words,
            style: PageType.body.style(
              ink,
              compact: block.compact,
              weight: weight,
            ),
            onLinkTap: block.onLinkTap,
          ),
        ],
      ),
    ],
  );
  return Dom(
    css: const {'overflow-x': 'auto'},
    children: [
      Dom(
        tag: 'table',
        css: const {
          'width': '100%',
          'table-layout': 'fixed',
          'border-collapse': 'collapse',
        },
        children: [
          Dom(
            tag: 'thead',
            children: [
              Dom(
                tag: 'tr',
                css: {
                  'border-bottom':
                      '${px(Stroke.regular)} solid ${c.border.css}',
                },
                children: [
                  for (var i = 0; i < table.header.length; i++)
                    cell(
                      'th',
                      i,
                      table.header[i],
                      Stroke.regular,
                      Weight.strong,
                    ),
                ],
              ),
            ],
          ),
          Dom(
            tag: 'tbody',
            children: [
              for (final (r, row) in table.rows.indexed)
                Dom(
                  tag: 'tr',
                  css: r == table.rows.length - 1
                      ? const {}
                      : {
                          'border-bottom':
                              '${px(Stroke.hair)} solid ${c.borderSubtle.css}',
                        },
                  children: [
                    for (var i = 0; i < table.header.length; i++)
                      cell(
                        'td',
                        i,
                        i < row.length ? row[i] : '',
                        r == table.rows.length - 1 ? 0 : Stroke.hair,
                      ),
                  ],
                ),
            ],
          ),
        ],
      ),
    ],
  );
}
