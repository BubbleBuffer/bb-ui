// A long list with only the rows near the view mounted. The scrolling stays the
// browser's own. The rows are boxes in document order, and between them stand
// empty boxes as high as the rows that are not there: measured where a row was
// seen, estimated where not. Whatever changes the height above the reader is
// taken back in the same frame, by the empty box above or by moving the
// scroll position, so what is read stays where it is.
import 'framework.dart';
import 'node.dart';
import 'ui.dart';
import 'window_vm.dart' if (dart.library.js_interop) 'window_web.dart';

/// A row in view: its index, the y of its top edge in the view and its height.
typedef SeenRow = ({int index, double top, double height});

/// Moves a [Windowed] list and reads what it shows.
class WindowController {
  _WindowedState? _list;

  /// The rows in view, from the top.
  List<SeenRow> get seen => _list?._visible ?? const [];

  /// Puts row [index] at the top, or its top edge [alignment] of the view down
  /// and [offset] px above that. With neither, the row can stand at the top
  /// with nothing below the last one.
  void jumpTo(int index, {double? alignment, double? offset}) =>
      _list?._jump(index, alignment: alignment, offset: offset);

  void jumpToEnd() => _list?._jumpEnd();
}

/// Where the list is to be: row [row] with its top edge at [y], the end, or
/// the scroll offset [y].
class _Aim {
  const _Aim(this.row, this.y, {this.loose = false, this.global = false});
  const _Aim.end() : row = -1, y = 0, loose = false, global = false;
  const _Aim.offset(this.y) : row = -2, loose = false, global = false;
  final int row;
  final double y;

  /// Empty space is allowed below the last row, so that [row] gets to [y].
  final bool loose;

  /// [y] is a place in the window, not in the view.
  final bool global;
}

class Windowed extends StatefulWidget {
  const Windowed({
    super.key,
    required this.count,
    required this.item,
    required this.box,
    this.keyOf,
    this.indexOf,
    this.following = false,
    this.extent,
    this.offset = 0,
    this.start,
    this.startY = 0,
    this.startGlobalY,
    this.head = 0,
    this.controller,
    this.onSeen,
  });

  final int count;
  final Widget Function(BuildContext context, int index) item;

  /// The element that scrolls. It holds [rows] in an element marked
  /// `data-rows="[mark]"`, which may be itself, tells [onScroll] of its scroll
  /// events, and has `data-list` or `data-window` so that it gets one after
  /// each frame that changes it. [ends] grows with each jump to the end.
  final Widget Function(
    BuildContext context,
    String mark,
    Handler onScroll,
    List<Widget> rows,
    int ends,
  )
  box;

  /// A stable key per row, and the row of a key. Without both, a row is its
  /// index.
  final Object? Function(int index)? keyOf;
  final int? Function(Object key)? indexOf;

  /// Whether the end keeps its distance from the bottom edge, not the top row
  /// its place.
  final bool following;

  /// The height of every row, where they have one.
  final double? extent;

  /// The scroll offset to open at.
  final double offset;

  /// The row to open at, with its top edge at [startY] in the view, or at
  /// [startGlobalY] in the window.
  final int? start;
  final double startY;
  final double? startGlobalY;

  /// The space above the first row, which goes with it.
  final double head;
  final WindowController? controller;
  final void Function(List<SeenRow> rows)? onSeen;

  @override
  State<Windowed> createState() => _WindowedState();
}

/// What a row is taken to be high until it was seen, and how many rows are
/// built before any of them was measured: more than fills most windows. Both
/// only start the measuring off.
const _guess = 48.0;
const _first = 20;

class _WindowedState extends State<Windowed> {
  late final String _mark = nameIn(context, 'w');

  /// The rows from [_from] up to [_to] are there.
  int _from = 0, _to = 0;

  /// Rows outside that stay, as they hold the focus or a selection.
  var _kept = <Object, int>{};

  /// As last built: the rows, and what each empty box stands for.
  var _built = <(Object, int)>[];
  var _gaps = <(int, int)>[];

  /// The height each empty box was first given, which it keeps for the page:
  /// after that the height is set on the element alone.
  var _given = <Object, double>{};
  var _rows = <Object, Later>{};

  final _heights = <Object, double>{};
  var _sum = 0.0;

  /// The rows there were at the last look, from the top, and where each was.
  var _was = <Object, (int, double, double)>{};
  var _visible = <SeenRow>[];
  double _top = 0, _height = 0, _content = 0, _below = 0;
  int _belowTo = 0, _belowCount = 0;

  _Aim? _aim;

  /// The row that empty space below the end is kept for.
  int? _loose;

  /// A build is to come, and until then the elements are not what the state
  /// says.
  bool _pending = false;

  /// The rows changed, or the list jumped far: since the last look.
  bool _changed = false, _far = false, _looked = false;

  /// Whether anything has moved since the page's own rows were taken over.
  /// Until then none of them goes.
  bool _stirred = false;

  /// How many rows came before what is read.
  int _shifted = 0;
  int _ends = 0;

  Object? _scroller;
  final _sizes = SizeWatch();

  double get _estimate =>
      widget.extent ?? (_heights.isEmpty ? _guess : _sum / _heights.length);

  int get _screenful => switch (widget.extent) {
    null => _first,
    final extent => (_first * _guess / extent).ceil(),
  };

  Object _key(int index) => widget.keyOf?.call(index) ?? index;

  @override
  void initState() {
    super.initState();
    widget.controller?._list = this;
    final count = widget.count;
    final start = widget.start;
    if (start != null && start >= 0 && start < count) {
      _from = start;
      _to = _min(count, start + _screenful);
      _aim = _Aim(
        start,
        widget.startGlobalY ?? widget.startY,
        global: widget.startGlobalY != null,
      );
    } else if (widget.following) {
      _atEnd(count);
    } else {
      _to = _min(count, _screenful);
      if (widget.offset > 0) _aim = _Aim.offset(widget.offset);
    }
  }

  static int _min(int a, int b) => a < b ? a : b;
  static int _max(int a, int b) => a > b ? a : b;

  /// Before the list goes elsewhere: the rows that hold the focus or a
  /// selection stay.
  void _holdOn() {
    final scroller = _scroller;
    final parts = scroller == null ? null : partsOf(scroller, _mark);
    if (parts == null || parts.rows.length != _built.length) return;
    _kept = _keep(parts, 0, 0);
  }

  /// Whether the rows there are nowhere near the end.
  bool _farFromEnd(int count) => _to < count - _screenful ~/ 2;

  void _atEnd(int count) {
    // Near the end, what is there stays and the rest comes.
    if (_farFromEnd(count) || _from >= count) {
      _holdOn();
      _from = _max(0, count - _screenful);
    }
    _to = count;
    _aim = const _Aim.end();
  }

  @override
  void didUpdateWidget(Windowed old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller && old.controller?._list == this) {
      old.controller!._list = null;
    }
    widget.controller?._list = this;
    final count = widget.count;
    final was = old.count;
    if (was == 0 && count > 0) {
      widget.following ? _atEnd(count) : _to = _min(count, _screenful);
    }
    var delta = 0;
    final find = widget.indexOf;
    if (find != null && _was.isNotEmpty) {
      int? moved;
      for (final MapEntry(:key, value: (index, _, _)) in _was.entries) {
        final now = find(key);
        if (now != null && now >= 0 && now < count && _key(now) == key) {
          moved = now - index;
          break;
        }
      }
      if (moved == null) {
        // Everything that was there is gone: another list.
        if (widget.following) _atEnd(count);
      } else {
        delta = moved;
      }
    }
    if (delta != 0) {
      _from += delta;
      _to += delta;
      _shifted += delta;
      _was = {
        for (final MapEntry(:key, value: (index, top, height)) in _was.entries)
          key: (index + delta, top, height),
      };
    }
    if (_kept.isNotEmpty && find != null) {
      _kept = {for (final key in _kept.keys) key: ?find(key)};
    }
    // Rows added after the last one come in, while it was there.
    if (count > was && was > 0 && _to >= was + delta && count > _to) {
      if (count - _to <= _screenful) {
        _to = count;
      } else if (widget.following) {
        _atEnd(count);
      }
    }
    _to = _max(0, _min(_to, count));
    _from = _max(0, _min(_from, _to));
    if (_to - _from == 0 && count > 0) {
      _from = _max(0, count - _screenful);
      _to = count;
    }
    _changed = true;
  }

  double _tell(Object name, int from, int to) => _given[name] ??=
      name == 'lead' && !widget.following ? 0 : _estimate * (to - from);

  @override
  Widget build(BuildContext context) {
    _pending = false;
    final count = widget.count;
    _to = _max(0, _min(_to, count));
    _from = _max(0, _min(_from, _to));
    final mounted = [
      for (final index in _kept.values)
        if (index < _from) index,
      for (var i = _from; i < _to; i++) i,
      for (final index in _kept.values)
        if (index >= _to && index < count) index,
    ]..sort();
    final children = <Widget>[];
    final built = <(Object, int)>[];
    final gaps = <(int, int)>[];
    final given = <Object, double>{};
    final rows = <Object, Later>{};
    void gap(Object name, int from, int to) {
      gaps.add((from, to));
      final height = given[name] = _tell(name, from, to);
      children.add(
        Dom(
          key: ValueKey(('space', name)),
          attrs: {
            'data-space': '',
            'aria-hidden': 'true',
            'style': 'height:${px(height)}',
          },
        ),
      );
    }

    var next = 0;
    for (final i in mounted) {
      if (built.isEmpty) {
        gap('lead', 0, i);
      } else if (i > next) {
        gap(('after', built.last.$1), next, i);
      }
      final key = _key(i);
      final child = widget.item(context, i);
      // One that did not change is the same widget and is skipped.
      final was = _rows[key];
      final row = rows[key] = was != null && identical(was.child, child)
          ? was
          : Later(child: child);
      children.add(Dom(key: ValueKey(('row', key)), children: [row]));
      built.add((key, i));
      next = i + 1;
    }
    if (built.isEmpty) gap('lead', 0, 0);
    gap('end', next, count);
    _built = built;
    _gaps = gaps;
    _given = given;
    _rows = rows;
    return widget.box(context, _mark, _scrolled, children, _ends);
  }

  void _scrolled(Object? event) {
    _scroller = scrollerOf(event);
    // The page has just put the list at its end after a build: nothing bare
    // shows while the rest waits.
    final atEnd = _aim == null ? widget.following : _aim!.row < 0;
    if (atEnd && _changed && _looked && !_far) {
      final view = viewOf(_scroller!);
      if (view != null && view.content - view.height - view.top < 1) {
        return _later();
      }
    }
    _look();
  }

  /// Whether a look waits for the next paint.
  bool _waits = false;

  /// Looks once the next frame has been painted. A list at its end is kept
  /// there by the page, so what a press changed shows without waiting for the
  /// rows to be measured and those far off to go.
  void _later() {
    if (_waits) return;
    _waits = true;
    afterFrame(
      () => afterFrame(() {
        _waits = false;
        _look();
      }),
    );
  }

  void _resized() {
    if (!_waits) _look(resized: true);
  }

  void _want(void Function() change) {
    _pending = true;
    setState(change);
  }

  void _jump(int index, {double? alignment, double? offset}) {
    final count = widget.count;
    if (count == 0) return;
    final row = _max(0, _min(index, count - 1));
    final loose = alignment == null && offset == null;
    _want(() {
      _holdOn();
      _aim = _Aim(
        row,
        (alignment ?? 0) * _height - (offset ?? 0),
        loose: loose,
      );
      _loose = loose ? row : null;
      if (row < _from || row >= _to) {
        _from = _max(0, row - _screenful ~/ 4);
        _to = _min(count, row + _screenful);
        _far = true;
      }
    });
    _soon();
  }

  void _jumpEnd() {
    if (widget.count == 0) return;
    _want(() {
      _loose = null;
      _far = _farFromEnd(widget.count);
      _atEnd(widget.count);
      _ends++;
    });
    if (_scroller != null) _later();
  }

  /// A jump within what is there changes no element, so nothing else looks.
  void _soon() {
    if (_scroller != null) afterFrame(_look);
  }

  void _look({bool resized = false}) {
    final scroller = _scroller;
    if (!mounted || scroller == null || _pending) return;
    var view = viewOf(scroller);
    var parts = partsOf(scroller, _mark);
    // Hidden, or not yet what was built.
    if (view == null ||
        parts == null ||
        parts.rows.length != _built.length ||
        parts.gaps.length != _gaps.length) {
      _sizes.watch([scroller], _resized);
      return;
    }
    final count = widget.count;
    final start = view.top;
    // The end is to be as far as it was: a frame has already seen to that, a
    // row that grew by itself has not.
    final gap = resized && view.content != _content
        ? _content - _height - _top
        : view.content - view.height - start;
    _height = view.height;

    final before = <Object, double?>{};
    for (var i = 0; i < _built.length; i++) {
      final key = _built[i].$1;
      final height = parts.rows[i].height;
      final old = before[key] = _heights[key];
      _sum += height - (old ?? 0);
      _heights[key] = height;
    }

    // The empty boxes. The one just above the rows takes up what those above
    // it turn out to be, and the one at the end keeps count of those below.
    final estimate = _estimate;
    final above = _gaps.indexWhere((g) => g.$2 == _from);
    final end = _gaps.length - 1;
    var lead = above < 0 ? 0.0 : heightSet(parts.gaps[above]);
    if (_far) {
      lead = estimate * _from;
      _below = estimate * (count - _to);
    } else if (count != _belowCount || !_looked) {
      _below = estimate * (count - _to);
    } else if (_to != _belowTo) {
      for (var i = 0; i < _built.length; i++) {
        final (key, index) = _built[i];
        if (index >= _belowTo && index < _to) _below -= before[key] ?? estimate;
      }
      for (final MapEntry(key: key, value: (index, _, height))
          in _was.entries) {
        if (index >= _to && index < _belowTo && !_kept.containsKey(key))
          _below += height;
      }
    }
    _belowTo = _to;
    _belowCount = count;
    if (_to >= count) {
      _below = 0;
    } else if (_below <= 0) {
      _below = estimate * (count - _to);
    }
    // Rows that came above what is read make the box above higher.
    if (_shifted != 0 && !widget.following) {
      lead += estimate * _shifted;
      if (lead < 0) lead = 0;
    }
    _shifted = 0;
    for (var i = 0; i < end; i++) {
      if (i != above) {
        setHeight(parts.gaps[i], estimate * (_gaps[i].$2 - _gaps[i].$1));
      }
    }
    setHeight(parts.gaps[end], _below);
    if (above >= 0) setHeight(parts.gaps[above], lead);
    parts = partsOf(scroller, _mark)!;

    final aim = _aim;
    final holding = aim == null && !widget.following;
    var by = 0.0;
    if (holding) {
      // The topmost row of the last look that is still in view and still here.
      var highest = double.infinity;
      for (final MapEntry(:key, value: (_, top, height)) in _was.entries) {
        if (top + height <= start || top >= highest) continue;
        final at = _built.indexWhere((row) => row.$1 == key);
        if (at < 0) continue;
        highest = top;
        by = parts.rows[at].top - top;
      }
    }
    if (above >= 0) {
      var now = lead;
      if (by != 0 && !_changed && _from > 0 && lead - by >= 0) {
        now -= by;
        by = 0;
      }
      if (_from == 0) {
        if (holding) by -= now;
        now = 0;
      } else if (now < estimate) {
        // Out of room to scroll up into: the box is given it again.
        final more = estimate * _from - now;
        if (more > 0) {
          now += more;
          if (holding) by += more;
        }
      }
      if (now != lead) setHeight(parts.gaps[above], now);
    }

    var target = start + by;
    if (aim != null) {
      view = viewOf(scroller)!;
      parts = partsOf(scroller, _mark)!;
      final at = aim.row < 0
          ? -1
          : _built.indexWhere((row) => row.$2 == aim.row);
      if (aim.row == -2) {
        target = aim.y;
      } else if (aim.row < 0) {
        target = view.content - view.height;
      } else if (at >= 0) {
        final y = aim.global ? aim.y - view.screen : aim.y;
        target = parts.rows[at].top - y - (aim.row == 0 ? widget.head : 0);
      }
    }
    // Room below the end for a row that is to stand higher than it could.
    final loose = _loose == null
        ? -1
        : _built.indexWhere((row) => row.$2 == _loose);
    if (loose >= 0) {
      final top = partsOf(scroller, _mark)!.rows[loose].top;
      final content = viewOf(scroller)!.content;
      final extra =
          top + view.height - (content - heightSet(parts.gaps[end]) + _below);
      setHeight(parts.gaps[end], _below + (extra > 0 ? extra : 0));
    }
    if (widget.following && aim == null) {
      target = viewOf(scroller)!.content - view.height - gap;
    }
    if (aim != null || (target - start).abs() > .5 || by != 0) {
      setTop(scroller, target);
    } else if ((viewOf(scroller)!.top - start).abs() > .5) {
      // The browser cut it short while a box was smaller.
      setTop(scroller, start);
    }

    view = viewOf(scroller)!;
    parts = partsOf(scroller, _mark)!;
    _stirred |= _looked && (_changed || (view.top - _top).abs() > 1);
    final wanted = _range(parts, view, trim: _stirred);
    final kept = _keep(parts, wanted.$1, wanted.$2);

    final seen = <SeenRow>[];
    final inView = <Object, (int, double, double)>{};
    final outside = <Object, (int, double, double)>{};
    for (var i = 0; i < _built.length; i++) {
      final (key, index) = _built[i];
      final row = parts.rows[i];
      final y = row.top - view.top;
      // Half a pixel: the browser scrolls to whole device pixels.
      if (y + row.height > .5 && y < view.height - .5) {
        seen.add((index: index, top: y, height: row.height));
        inView[key] = (index, row.top, row.height);
      } else {
        outside[key] = (index, row.top, row.height);
      }
    }
    _was = {...inView, ...outside};
    _visible = seen;
    _top = view.top;
    _content = view.content;
    _changed = false;
    _far = false;
    _looked = true;
    _sizes.watch([scroller, ...parts.elements], _resized);

    if (wanted != (_from, _to) || !_same(kept)) {
      _want(() {
        // Nowhere near what was there: nothing to measure the boxes by.
        _far = wanted.$1 >= _to || wanted.$2 <= _from;
        _from = wanted.$1;
        _to = wanted.$2;
        _kept = kept;
      });
    } else {
      _aim = null;
    }
    widget.onSeen?.call(seen);
  }

  bool _same(Map<Object, int> kept) =>
      kept.length == _kept.length && kept.keys.every(_kept.containsKey);

  /// The rows that are to be there: those within a view's height of what is in
  /// view. Nothing changes until less than half of that is left, and with
  /// [trim] rows go once they are further than that and a quarter.
  (int, int) _range(Parts parts, View view, {required bool trim}) {
    final count = widget.count;
    final h = view.height, top = view.top, bottom = view.top + h;
    final rows = <(int, double, double)>[
      for (var i = 0; i < _built.length; i++)
        if (_built[i].$2 >= _from && _built[i].$2 < _to)
          (_built[i].$2, parts.rows[i].top, parts.rows[i].height),
    ];
    if (rows.isEmpty) return (_from, _to);
    final (firstAt, firstTop, _) = rows.first;
    final (lastAt, lastTop, lastHeight) = rows.last;
    final lastBottom = lastTop + lastHeight;
    final short =
        (_from > 0 && firstTop > top - h / 2) ||
        (_to < count && lastBottom < bottom + h / 2);
    final long =
        trim &&
        (rows.first.$2 + rows.first.$3 < top - h * 1.25 ||
            lastTop > bottom + h * 1.25);
    if (!short && !long) return (_from, _to);
    final estimate = _estimate;
    double high(int i) => _heights[_key(i)] ?? estimate;

    // The first row that ends within reach above, and the first that starts
    // beyond reach below.
    int from, to;
    final reachTop = top - h, reachBottom = bottom + h;
    if (firstTop > reachTop) {
      from = firstAt;
      for (var y = firstTop; from > 0 && y > reachTop;) {
        y -= high(--from);
      }
    } else {
      var i = 0;
      while (i < rows.length && rows[i].$2 + rows[i].$3 <= reachTop) {
        i++;
      }
      if (i < rows.length) {
        from = rows[i].$1;
      } else {
        from = lastAt + 1;
        for (
          var y = lastBottom;
          from < count - 1 && y + high(from) <= reachTop;
        )
          y += high(from++);
      }
    }
    if (lastBottom < reachBottom) {
      to = lastAt + 1;
      for (var y = lastBottom; to < count && y < reachBottom;) {
        y += high(to++);
      }
    } else {
      var i = rows.length - 1;
      while (i >= 0 && rows[i].$2 >= reachBottom) {
        i--;
      }
      if (i >= 0) {
        to = rows[i].$1 + 1;
      } else {
        to = firstAt;
        for (var y = firstTop; to > 1 && y - high(to - 1) >= reachBottom;)
          y -= high(--to);
      }
    }
    // A view wholly above what is there.
    if (from >= to) from = _max(0, to - _screenful);
    if (!trim && from < to) {
      // Only what is missing comes, unless it is nowhere near.
      if (from <= _to && to >= _from) {
        from = _min(from, _from);
        to = _max(to, _to);
      }
    }
    return (from, to);
  }

  /// The rows outside [from] to [to] that have to stay.
  Map<Object, int> _keep(Parts parts, int from, int to) => {
    for (var i = 0; i < _built.length; i++)
      if ((_built[i].$2 < from || _built[i].$2 >= to) && parts.held(i))
        _built[i].$1: _built[i].$2,
  };

  @override
  void dispose() {
    _sizes.stop();
    // Another list may have the controller by now.
    if (widget.controller?._list == this) widget.controller!._list = null;
    super.dispose();
  }
}
