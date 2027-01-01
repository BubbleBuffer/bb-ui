// AnchoredList on the web: a scrolling column of the rows near the view. The
// browser scrolls it; the runtime's windowed list keeps the reader's place and,
// with `following`, the end, as rows come, go and grow.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import 'anchored_list.dart';

/// What the list of a controller is asked through.
final _lists =
    Expando<({WindowController window, List<String? Function(int)?> keyOf})>();

({WindowController window, List<String? Function(int)?> keyOf}) _of(
  AnchoredListController controller,
) => _lists[controller] ??= (window: WindowController(), keyOf: [null]);

void web$AnchoredListController$jumpToIndex(
  AnchoredListController controller,
  int index,
  double? alignment,
  double? offset,
) => _of(controller).window.jumpTo(index, alignment: alignment, offset: offset);

void web$AnchoredListController$jumpToEnd(AnchoredListController controller) =>
    _of(controller).window.jumpToEnd();

List<AnchoredRow> web$AnchoredListController$visible(
  AnchoredListController controller,
) => [
  for (final row in _of(controller).window.seen)
    (
      index: row.index,
      key: _of(controller).keyOf.first?.call(row.index),
      top: row.top,
      height: row.height,
    ),
];

Widget webAnchoredList(BuildContext context, AnchoredList list) =>
    _WebAnchoredList(list);

class _WebAnchoredList extends StatefulWidget {
  const _WebAnchoredList(this.list);
  final AnchoredList list;
  @override
  State<_WebAnchoredList> createState() => _WebAnchoredListState();
}

class _WebAnchoredListState extends State<_WebAnchoredList> {
  int? _first, _last;

  void _seen(List<SeenRow> rows) {
    if (rows.isEmpty) return;
    final first = rows.first.index, last = rows.last.index;
    if (first == _first && last == _last) return;
    if (first != _first) widget.list.onTopIndexChanged?.call(first);
    _first = first;
    _last = last;
    widget.list.onVisibleRangeChanged?.call(first, last);
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.list;
    final pad = list.padding;
    final of = _of(list.controller);
    final keyOf = list.keyOf, indexOf = list.indexOf;
    final scroll = list.controller.scroll;
    of.keyOf.first = keyOf;
    return Windowed(
      controller: of.window,
      count: list.itemCount,
      item: list.itemBuilder,
      keyOf: keyOf == null ? null : (i) => keyOf(i) ?? i,
      indexOf: keyOf == null || indexOf == null
          ? null
          : (key) => key is String ? indexOf(key) : null,
      following: list.following,
      start: list.initialIndex,
      startY: list.initialY,
      startGlobalY: list.initialGlobalY,
      head: pad.top,
      onSeen: _seen,
      box: (context, mark, onScroll, rows, ends) => ScrollHost(
        controller: scroll,
        builder: (context, told) => Dom(
          fill: true,
          attrs: {
            'data-list': '',
            'data-rows': mark,
            'data-count': '${list.itemCount}',
            'data-jump': '$ends',
            if (list.following) 'data-follow': '',
          },
          on: {
            'scroll': (event) {
              told?.call(event);
              onScroll(event);
            },
          },
          css: {
            'position': 'relative',
            'overflow-y': 'auto',
            'overflow-anchor': 'none',
            'flex': '1 1 0',
            'padding':
                '${px(pad.top)} ${px(pad.right)} ${px(pad.bottom)} ${px(pad.left)}',
          },
          children: rows,
        ),
      ),
    );
  }
}
