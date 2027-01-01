// The wiki's list and columns on the web. The browser does all of it: the
// page scrolls as one, its side columns staying in view, the columns give way
// by the room they have, the list of a narrow page is a modal <dialog>, which
// Escape and a press beside it close, and a folder is a <details>. No script
// of the page's takes part.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../chat/transcript/markdown.web.dart';
import '../foundation/block.web.dart';
import '../foundation/pressable.web.dart';
import '../icons/icons.dart';
import '../lists/tree_row.dart';
import '../tokens.dart';
import 'page_data.dart';
import 'page_theme.dart';
import 'wiki_parts.dart';

const _panel = 'wiki-pages';
const _maxDepth = 2;

/// Arrow keys open and close the folder that has the focus. On a phone the
/// sheet follows a finger on its handle or head down, and closes where it is
/// let go far or fast enough, as SheetSurface does. The list is a dialog only
/// while it is open as one: a column that stands beside the page is a group.
/// A browser that does not yet read a button's `command` has it done here.
const _keys = '''
addEventListener('keydown',e=>{const s=e.target.closest&&e.target.closest('summary[data-folder]');
if(s&&(e.key==='ArrowRight'||e.key==='ArrowLeft')){s.parentElement.open=e.key==='ArrowRight';e.preventDefault()}});
addEventListener('click',e=>{const b=e.target.closest&&e.target.closest('button[command=show-modal]'),p=b&&document.getElementById(b.getAttribute('commandfor'));
if(p)p.removeAttribute('role')},true);
addEventListener('close',e=>{if(e.target.id==='wiki-pages')e.target.setAttribute('role','group')},true);
{let d;
addEventListener('pointerdown',e=>{const h=e.target.closest&&e.target.closest('[data-wk=grab],[data-wk=head]');
if(!h||e.button||e.target.closest('button')||!matchMedia('(max-width:599.98px)').matches)return;
d={p:h.closest('[data-wk=panel]'),id:e.pointerId,from:e.clientY,y:e.clientY,t:e.timeStamp,v:0};
h.setPointerCapture(e.pointerId);d.p.style.transition='none'});
addEventListener('pointermove',e=>{if(!d||e.pointerId!==d.id)return;
if(e.timeStamp>d.t)d.v=(e.clientY-d.y)/(e.timeStamp-d.t)*1000;d.y=e.clientY;d.t=e.timeStamp;
d.p.style.translate='0 '+Math.max(0,e.clientY-d.from)+'px'});
const up=e=>{if(!d||e.pointerId!==d.id)return;const{p,from,v,t}=d;d=null;p.style.transition=p.style.translate='';
if(e.type==='pointerup'&&(e.clientY-from>120||v>700&&e.timeStamp-t<100))p.closest('dialog').close()};
addEventListener('pointerup',up);addEventListener('pointercancel',up)}
if(!('commandForElement' in HTMLButtonElement.prototype))addEventListener('click',e=>{
const b=e.target.closest&&e.target.closest('button[commandfor]'),p=b&&document.getElementById(b.getAttribute('commandfor'));
if(p)b.getAttribute('command')==='close'?p.close():p.open||p.showModal()})''';

// The browser follows a link of the list and opens a folder by itself, so
// nothing is there to tell the host.
// Not on the web, WikiPageList: onSelect, onToggle
Widget webWikiPageList(BuildContext context, WikiPageList list) {
  final c = context.colors;
  final m = context.metrics;
  final style = ts(context.type.uiSmall, c.textPrimary, weight: Weight.regular);
  final chevron = ControlSize.xs.height;
  final corners = context.shape.ctl;
  final cut = [
    corners.topLeft,
    corners.topRight,
    corners.bottomRight,
    corners.bottomLeft,
  ].map((r) => r.x).join(',');

  Widget link(WikiEntry entry, int depth, String key) => TreeRow(
    key: ValueKey(key),
    label: entry.menu ?? entry.title,
    maxLines: entry.menu == null ? 2 : 1,
    depth: depth,
    selected: list.selected(entry),
    linkUrl: entry.url,
  );

  Widget rows(List<WikiEntry> entries, String prefix, int depth) => Dom(
    tag: 'ul',
    children: [
      for (final (i, entry) in entries.indexed)
        Dom(
          tag: 'li',
          children: [
            if (entry.children.isEmpty)
              link(
                entry,
                depth > _maxDepth ? _maxDepth : depth,
                'wiki-row-$prefix-$i',
              )
            else
              () {
                final key = prefix.isEmpty ? '$i' : '$prefix.$i';
                final indent =
                    Space.xs +
                    (depth > _maxDepth ? _maxDepth : depth) * Space.lg;
                return Dom(
                  tag: 'details',
                  attrs: {if (list.open.contains(key)) 'open': ''},
                  children: [
                    Dom(
                      tag: 'summary',
                      attrs: {
                        'data-folder': '',
                        if (entry.url == null) 'data-id': 'wiki-row-$prefix-$i',
                      },
                      css: {
                        'display': 'flex',
                        'flex-direction': 'row',
                        'align-items': 'center',
                        'min-height': px(m.row.height),
                        'padding': '0 ${px(Space.xs)} 0 ${px(indent)}',
                        'cursor': 'pointer',
                        'list-style': 'none',
                        'position': 'relative',
                        'isolation': 'isolate',
                      },
                      children: [
                        // The fill is cut and the ring stands outside it.
                        Dom(
                          attrs: {
                            'data-face': '',
                            'data-cut': cut,
                            'aria-hidden': 'true',
                          },
                          css: {
                            'position': 'absolute',
                            'inset': '0',
                            'z-index': '-1',
                            'clip-path': polygon(cutCorners(corners)),
                          },
                        ),
                        focusRingLayer(context, corners),
                        Dom(
                          attrs: const {
                            'data-chevron': '',
                            'aria-hidden': 'true',
                          },
                          css: {
                            'display': 'flex',
                            'flex': 'none',
                            'align-items': 'center',
                            'justify-content': 'center',
                            'width': px(chevron),
                            'margin-right': px(Space.xs),
                          },
                          // The browser opens the folder, so both arrows are
                          // here and one shows.
                          children: [
                            Dom(
                              attrs: const {'data-shut': ''},
                              children: [
                                Icon20(
                                  Ico.chevronRight,
                                  size: IconSize.xs,
                                  color: c.iconSecondary,
                                ),
                              ],
                            ),
                            Dom(
                              attrs: const {'data-open': ''},
                              children: [
                                Icon20(
                                  Ico.chevronDown,
                                  size: IconSize.xs,
                                  color: c.iconSecondary,
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (entry.url == null)
                          Text(
                            entry.menu ?? entry.title,
                            maxLines: entry.menu == null ? 2 : 1,
                            overflow: TextOverflow.ellipsis,
                            style: style,
                          )
                        else
                          link(entry, 0, 'wiki-row-$prefix-$i'),
                      ],
                    ),
                    rows(entry.children, key, depth + 1),
                  ],
                );
              }(),
          ],
        ),
    ],
  );

  return Dom(
    tag: 'nav',
    attrs: {'aria-label': list.name},
    script: _keys,
    children: [
      Dom(
        tag: 'style',
        text:
            'details[open]>summary [data-shut],details:not([open])>summary [data-open]{display:none}'
            'summary[data-folder]:hover>[data-face]{background:${c.bgHover.css}}'
            'summary[data-folder]:active>[data-face]{background:${c.bgPressed.css}}'
            'summary[data-folder]>[data-ring]{display:none}summary[data-folder]:focus-visible>[data-ring]{display:block}',
      ),
      rows(list.entries, '', 0),
    ],
  );
}

// The browser opens and closes the list's panel, and no script tells the host.
// Not on the web, WikiColumns: onPanel
Widget webWikiColumns(BuildContext context, WikiColumns columns) {
  if (columns.controller != null) {
    throw UnsupportedError(
      'WikiColumns.controller: the page scrolls as one on the web, so a controller drives nothing',
    );
  }
  final c = context.colors;
  // Flutter's sheet is a route above the page's theme, and its title looks so.
  final app =
      context.findAncestorStateOfType<State<PageTheme>>()?.context ?? context;
  final compact = columns.compact;
  final two = PageSizes.facts + Space.xxl + Layout.textWidth;
  final three = PageSizes.facts * 2 + Space.xxl * 2 + Layout.textWidth;
  final bottom = compact ? Space.xxxl : Space.xxxl + Space.xl;
  final slide = '${Motion.sheet.inMilliseconds}ms ${Motion.easing.css}';
  final narrow = '@container wiki (max-width:${two - .02}px)';
  final phone = '@media (max-width:599.98px)';
  // As wide as the reader's words need: their part of the font size.
  final sideWidth = '${cssNum(PageSizes.facts / 16)}rem';
  const list = '[data-wk=list]';
  const open = '[data-wk=list][open]';
  const top = Space.lg;

  // Where a side column stays as the page scrolls under it, and scrolls by
  // itself where it is taller than the window.
  final stays =
      'position:sticky;top:${px(top)};align-self:flex-start;max-height:calc(100dvh - ${px(top)});overflow:auto';

  // The list's column, which is its panel where the column has no room: a
  // sheet from below on a phone, else at the end of the window. The page is
  // as tall as what it holds, so all above the page's text gives up sharing
  // out the window's height.
  final sheet =
      '''
#app :has([data-wk=middle]){flex-basis:auto;flex-shrink:0;min-height:auto}
$list{position:static;inset:auto;width:auto;height:auto;max-width:none;max-height:none;margin:0;padding:0;border:0;background:none;color:inherit}
$list:not([open]){display:contents}
[data-wk=panel]{$stays;flex:none;width:$sideWidth;margin:0 ${px(Space.xxl)} 0 0}
[data-wk=head],[data-wk=card],[data-wk=grab]{display:none}
[data-wk=open]{display:none}
[data-wk=right]{display:none;$stays}
@container wiki (min-width:${three}px){[data-wk=right]{display:block}}
[data-wk=scrim]{display:none}
$open{display:block;position:fixed;inset:0;width:auto;max-width:none;height:auto;max-height:none;margin:0;padding:0;border:0;background:${c.overlay.css};overflow:hidden}
$open::backdrop{background:transparent}
html:has($list:modal){overflow:hidden;scrollbar-gutter:stable}
$open [data-wk=scrim]{display:block;position:absolute;inset:0}
$open [data-wk=panel]{position:absolute;z-index:1;margin:0;top:${px(Space.lg)};right:${px(Space.lg)};bottom:${px(Space.lg)};width:${px(Widths.notice)};max-width:calc(100vw - ${px(Space.lg * 2)});max-height:none;display:flex;flex-direction:column;padding:${px(Space.md)} 0 0;overflow:hidden;isolation:isolate}
$open [data-wk=head]{display:flex}
$open [data-wk=name]{display:none}
$open [data-wk=card]{display:block}
$open [data-wk=scroll]{flex:1 1 0;min-height:0;overflow:auto;overscroll-behavior:contain;padding:0 ${px(Layout.gutter)} ${px(Space.lg)}}
$phone{$open [data-wk=panel]{top:auto;right:0;bottom:0;left:0;width:auto;max-width:none;max-height:${cssNum(Layout.sheetHeight * 100)}dvh;padding:${px(Stroke.bold)} ${px(Stroke.bold)} ${px(Space.sm + Stroke.bold)}}
$open [data-wk=grab]{display:flex}
$open [data-wk=grab],$open [data-wk=head]{touch-action:none;user-select:none}
$open [data-wk=scroll]{flex:0 1 auto;padding-bottom:0}
$open [data-wk=card] [data-wk=wide]{display:none}}
@media (min-width:600px){$open [data-wk=card] [data-wk=sheet]{display:none}}
$narrow{$list:not([open]){display:none}[data-wk=open]{display:block}
$list{transition:display $slide allow-discrete,overlay $slide allow-discrete,background-color $slide}
[data-wk=panel]{translate:100% 0;transition:translate $slide}
$open [data-wk=panel]{translate:0 0}
@starting-style{$open{background-color:transparent}$open [data-wk=panel]{translate:100% 0}}}
@media (max-width:599.98px){$narrow{[data-wk=panel]{translate:0 100%}$open [data-wk=panel]{translate:0 0}@starting-style{$open [data-wk=panel]{translate:0 100%}}}}
@media (prefers-reduced-motion:reduce){$list,[data-wk=panel]{transition:none!important}}''';

  Dom column(
    String name,
    List<Widget> children, {
    Css css = const {},
    Map<String, String> attrs = const {},
  }) => Dom(attrs: {'data-wk': name, ...attrs}, css: css, children: children);

  final head = Dom(
    attrs: const {'data-wk': 'head'},
    css: {
      'flex-direction': 'row',
      'align-items': 'center',
      'padding': '0 ${px(Space.sm)} ${px(Space.sm)} ${px(Layout.gutter)}',
      'column-gap': px(Space.sm),
    },
    children: [
      Dom(
        css: const {'flex': '1 1 0'},
        children: [
          Text(
            columns.name,
            style: tsDisplay(
              app.type.h3,
              app.colors.textPrimary,
              weight: Weight.displayStrong,
            ),
          ),
        ],
      ),
      PopoverInvoker(
        id: _panel,
        action: 'close',
        modal: true,
        alone: true,
        child: Button.icon(
          Ico.close,
          semanticLabel: 'Close',
          intent: Run(() {}, id: 'wiki-close'),
        ),
      ),
    ],
  );

  Widget card(String name, BlockDecoration decoration) => Dom(
    attrs: {'data-wk': name},
    css: const {'position': 'absolute', 'inset': '0', 'display': 'grid'},
    children: [Container(decoration: decoration)],
  );

  return Dom(
    css: const {
      'container': 'wiki/inline-size',
      'display': 'flex',
      'flex-direction': 'column',
      'flex': '1 1 0',
      'min-height': '0',
      'width': '100%',
    },
    children: [
      Dom(tag: 'style', text: sheet),
      Dom(
        css: const {
          'flex-direction': 'row',
          'flex': '1 1 0',
          'min-height': '0',
        },
        children: [
          Dom(
            tag: 'dialog',
            attrs: {
              'data-wk': 'list',
              'id': _panel,
              'role': 'group',
              'aria-label': columns.name,
            },
            children: [
              column('panel', [
                Dom(
                  attrs: const {'data-wk': 'card', 'aria-hidden': 'true'},
                  css: const {
                    'position': 'absolute',
                    'inset': '0',
                    'z-index': '-1',
                  },
                  children: [
                    card(
                      'wide',
                      BlockDecoration(
                        color: c.bgElevated,
                        borderRadius: context.shape.panel,
                        depth: Blocks.cardDepth,
                      ),
                    ),
                    card(
                      'sheet',
                      BlockDecoration(
                        color: c.bgElevated,
                        borderRadius: context.shape.panel,
                        border: Border.all(color: c.edge, width: Stroke.bold),
                      ),
                    ),
                  ],
                ),
                column(
                  'grab',
                  css: {
                    'padding': '${px(Space.sm)} 0 ${px(Space.md)}',
                    'align-items': 'center',
                  },
                  [
                    Container(
                      width: Sizes.grabWidth,
                      height: Sizes.grabHeight,
                      decoration: BlockDecoration(
                        color: c.borderStrong,
                        borderRadius: Radii.pill,
                      ),
                    ),
                  ],
                ),
                head,
                column(
                  'scroll',
                  css: {'display': 'block', 'padding': '0 0 ${px(bottom)}'},
                  [
                    column(
                      'name',
                      css: {
                        'padding': '0 0 ${px(compact ? Space.sm : Space.md)}',
                      },
                      [
                        Text(
                          columns.name,
                          style: PageType.name.style(
                            c.textPrimary,
                            compact: compact,
                          ),
                        ),
                      ],
                    ),
                    Builder(builder: columns.pages),
                  ],
                ),
              ]),
              // A press beside the panel lands here.
              const Dom(
                tag: 'button',
                attrs: {
                  'data-wk': 'scrim',
                  'type': 'button',
                  'commandfor': _panel,
                  'command': 'close',
                  'tabindex': '-1',
                  'aria-hidden': 'true',
                },
              ),
            ],
          ),
          Dom(
            attrs: const {'data-wk': 'middle'},
            css: {
              'display': 'block',
              'flex': '1 1 0',
              'min-width': '0',
              'padding': '0 0 ${px(bottom)}',
            },
            children: [
              LinkTargets(
                of: columns.resolve,
                child: Builder(
                  builder: (context) => columns.page(
                    context,
                    column('open', [
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: compact ? Space.lg : Space.xl,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: PopoverInvoker(
                            id: _panel,
                            modal: true,
                            alone: true,
                            child: Button.secondary(
                              label: 'Pages',
                              intent: Run(() {}, id: 'wiki-pages'),
                            ),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ],
          ),
          column(
            'right',
            css: {
              'flex': 'none',
              'width': sideWidth,
              'margin': '0 0 0 ${px(Space.xxl)}',
              'padding': '0 0 ${px(bottom)}',
            },
            [?columns.contents],
          ),
        ],
      ),
    ],
  );
}
