// AnchoredList on the web: a scrolling column. The browser keeps the reader's
// place as rows come and go above; with `following`, the runtime keeps the end
// where it was. A long list is taken over from the written page row by row.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import 'anchored_list.dart';

final _lists = Expando<_WebAnchoredListState>();

void web$AnchoredListController$jumpToEnd(AnchoredListController controller) =>
    _lists[controller]?.jumpToEnd();

// The browser holds the reader's place by the element; initialY and
// initialGlobalY belong to initialIndex, which is an error here.
// Not on the web, AnchoredList: indexOf, initialY, initialGlobalY
Widget webAnchoredList(BuildContext context, AnchoredList list) {
  if (list.onTopIndexChanged != null || list.initialIndex != null) {
    throw UnsupportedError('AnchoredList.onTopIndexChanged or initialIndex');
  }
  return _WebAnchoredList(list);
}

class _WebAnchoredList extends StatefulWidget {
  const _WebAnchoredList(this.list);
  final AnchoredList list;
  @override
  State<_WebAnchoredList> createState() => _WebAnchoredListState();
}

class _WebAnchoredListState extends State<_WebAnchoredList> {
  int _jumps = 0;
  (int, int)? _range;

  /// Each row as last given, so one that did not change is the same widget
  /// and is skipped.
  var _rows = <Key, Later>{};

  Later _row(Key key, Widget child, Map<Key, Later> next) {
    final was = _rows[key];
    return next[key] = was != null && identical(was.child, child)
        ? was
        : Later(key: key, child: child);
  }

  @override
  void initState() {
    super.initState();
    _lists[widget.list.controller] = this;
  }

  @override
  void didUpdateWidget(_WebAnchoredList old) {
    super.didUpdateWidget(old);
    _lists[widget.list.controller] = this;
  }

  void jumpToEnd() => setState(() => _jumps++);

  void _scrolled(Object? event) {
    final range = inView(event);
    if (range == null || range == _range) return;
    _range = range;
    widget.list.onVisibleRangeChanged?.call(range.$1, range.$2);
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.list;
    final pad = list.padding;
    final rows = <Key, Later>{};
    final children = [
      for (var i = 0; i < list.itemCount; i++)
        _row(
          ValueKey(list.keyOf?.call(i) ?? i),
          list.itemBuilder(context, i),
          rows,
        ),
    ];
    _rows = rows;
    return Dom(
      fill: true,
      attrs: {
        'data-list': '',
        'data-jump': '$_jumps',
        if (list.following) 'data-follow': '',
      },
      on: {'scroll': _scrolled},
      css: {
        'position': 'relative',
        'overflow-y': 'auto',
        'flex': '1 1 0',
        'padding':
            '${px(pad.top)} ${px(pad.right)} ${px(pad.bottom)} ${px(pad.left)}',
      },
      children: children,
    );
  }
}
