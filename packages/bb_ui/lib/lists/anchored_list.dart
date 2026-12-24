import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A row on screen: its index and key, the y of its top edge in the viewport
/// and its height.
typedef AnchoredRow = ({int index, String? key, double top, double height});

/// Reads an [AnchoredList] and jumps in it, without laying out the rows in
/// between.
class AnchoredListController {
  /// Creates a controller. A host that has a [scroll] controller of its own
  /// passes it and disposes it itself.
  AnchoredListController({ScrollController? scroll})
    : _ownsScroll = scroll == null,
      scroll = scroll ?? ScrollController(keepScrollOffset: false);

  /// The scroll position. Its pixels count from a row the list picks, so only
  /// distances and the extents before and after mean something.
  final ScrollController scroll;
  final bool _ownsScroll;
  _AnchoredListState? _list;

  /// The rows on screen, from the top.
  List<AnchoredRow> get visible => _list?._place.seen ?? const [];

  /// Puts row [index] at the top. With [alignment] its top edge sits that
  /// share of the viewport down instead, and with [offset] that many px of it
  /// are above the edge; both leave no empty space at the ends of the list.
  void jumpToIndex(int index, {double? alignment, double? offset}) =>
      _list?._jump(index, alignment: alignment, offset: offset);

  /// Shows the end of the list.
  void jumpToEnd() => _list?._jumpEnd();

  void dispose() {
    if (_ownsScroll) scroll.dispose();
  }
}

/// A lazy list of rows with any heights. It opens at, and jumps to, any row
/// exactly. What the reader looks at stays in place when rows are added,
/// removed or change height above it, or the list changes size, also in the
/// middle of a drag; with [following] it is the end that stays. For rows that
/// keep their order: a row that moves takes the reader along.
class AnchoredList extends StatefulWidget {
  const AnchoredList({
    super.key,
    required this.controller,
    required this.itemCount,
    required this.itemBuilder,
    this.onTopIndexChanged,
    this.onVisibleRangeChanged,
    this.keyOf,
    this.indexOf,
    this.padding = EdgeInsets.zero,
    this.following = false,
    this.initialIndex,
    this.initialY = 0,
    this.initialGlobalY,
  });

  final AnchoredListController controller;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ValueChanged<int>? onTopIndexChanged;

  /// The first and last visible row indexes, reported when either changes.
  final void Function(int first, int last)? onVisibleRangeChanged;

  /// A stable key per row, and the row of a key. Without both, rows keep their
  /// index. A row without a key, such as a header, never holds the reader's
  /// place when rows are added.
  final String? Function(int index)? keyOf;
  final int? Function(String key)? indexOf;
  final EdgeInsets padding;

  /// Whether the end of the list keeps its distance from the bottom edge as
  /// rows come and grow, instead of the top visible row its place. A list that
  /// is first built following opens at its end.
  final bool following;

  /// The row to start on, with its top edge at [initialY] in the viewport. It
  /// is read once, when the list is first built.
  final int? initialIndex;
  final double initialY;

  /// An optional screen position for the starting row, measured after the new
  /// viewport lays out. Useful when navigation also changes the header height.
  final double? initialGlobalY;

  @override
  State<AnchoredList> createState() => _AnchoredListState();
}

/// What the viewport keeps in place, and what it showed at its last layout.
/// The list writes it before a layout, the viewport after one.
class _Place {
  /// The rows to hold, the first that is still there wins.
  List<AnchoredRow> seen = const [];

  /// The row the list was sent to and where it was to go. Until the reader
  /// scrolls it is held there before any of [seen], so rows that load late do
  /// not push it away.
  AnchoredRow? target;

  /// How far the end of the list was above the bottom edge.
  double? gap;

  /// The scroll offset [seen] and [gap] belong to; null when they are a wish.
  double? pixels;

  /// Hold the end instead of [seen]: always, or in the next layout.
  bool following = false, toEnd = false;

  /// Allow empty space under the last row, so any row can be at the top.
  bool loose = false;

  /// Counts the changes that need a layout.
  int revision = 0;

  void hold(List<AnchoredRow> rows) {
    seen = rows;
    target = rows.firstOrNull;
    gap = null;
    pixels = null;
    toEnd = false;
    revision++;
  }

  void holdEnd() {
    hold(const []);
    gap = 0;
    toEnd = true;
  }
}

class _AnchoredListState extends State<AnchoredList> {
  final _forward = GlobalKey();
  final _viewport = GlobalKey();
  final _place = _Place();

  /// The first row of the forward half; the rows before it grow upwards.
  int _origin = 0;

  /// The key of the origin row, or of the row before it when the origin is
  /// the end of the list.
  String? _originKey;
  bool _originAfter = false;

  int? _top, _visibleFirst, _visibleLast;
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    _attach();
    _place.following = widget.following;
    final start = widget.initialIndex;
    if (start != null && start >= 0 && start < widget.itemCount) {
      _goTo(start, widget.initialY);
      final globalY = widget.initialGlobalY;
      if (globalY != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final box = _box;
          if (!mounted || box == null) return;
          setState(
            () => _goTo(start, globalY - box.localToGlobal(Offset.zero).dy),
          );
        });
      }
    } else if (widget.following) {
      _goToEnd();
    } else {
      _setOrigin(0);
    }
    _scheduleMeasure();
  }

  void _attach() {
    widget.controller._list = this;
    widget.controller.scroll.addListener(_scheduleMeasure);
  }

  void _detach(AnchoredListController controller) {
    // A list that replaced this one may already hold the controller.
    if (identical(controller._list, this)) controller._list = null;
    controller.scroll.removeListener(_scheduleMeasure);
  }

  RenderBox? get _box {
    final box = _viewport.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box : null;
  }

  void _setOrigin(int index) {
    _origin = index.clamp(0, widget.itemCount);
    _originAfter = _origin == widget.itemCount;
    final row = _originAfter ? _origin - 1 : _origin;
    _originKey = row < 0 ? null : widget.keyOf?.call(row);
  }

  void _setPixels(double pixels) {
    final scroll = widget.controller.scroll;
    if (scroll.hasClients) scroll.position.correctPixels(pixels);
  }

  /// Makes row [index] the origin, with its top edge at [y].
  void _goTo(int index, double y) {
    _setOrigin(index);
    _setPixels(-y);
    _hold(index, y);
  }

  void _hold(int index, double y) => _place.hold([
    (index: index, key: widget.keyOf?.call(index), top: y, height: 0),
  ]);

  void _goToEnd() {
    _setOrigin(widget.itemCount);
    _setPixels(0);
    _place
      ..loose = false
      ..holdEnd();
  }

  @override
  void didUpdateWidget(AnchoredList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _detach(oldWidget.controller);
      _attach();
    }
    _place.following = widget.following;
    _follow(oldWidget.itemCount);
    _scheduleMeasure();
  }

  /// Keeps the place after the rows changed. The origin follows its row, so
  /// the rows around it stay where they are and keep their state.
  void _follow(int oldCount) {
    final count = widget.itemCount;
    if (oldCount == 0 && widget.following) return _goToEnd();
    final find = widget.indexOf;
    if (find == null || widget.keyOf == null) {
      if (_origin > count) _setOrigin(count);
      return;
    }
    final oldOrigin = _origin;
    final key = _originKey;
    final row = key == null ? null : find(key);
    if (row != null) {
      _origin = row + (_originAfter ? 1 : 0);
      if (widget.keyOf!(row) != key) _setOrigin(_origin);
    } else {
      _setOrigin(oldOrigin);
    }
    final target = _place.target;
    if (target?.key case final key?) {
      final to = find(key);
      _place.target = to == null
          ? null
          : (index: to, key: key, top: target!.top, height: 0);
    }
    final kept = <AnchoredRow>[];
    int? moved;
    var same = true;
    for (final r in _place.seen) {
      final to = r.key == null ? null : find(r.key!);
      if (to != r.index) same = false;
      if (to == null) continue;
      moved ??= (to - _origin) - (r.index - oldOrigin);
      kept.add((index: to, key: r.key, top: r.top, height: r.height));
    }
    if (same) return;
    if (kept.isEmpty) {
      // Everything on screen is gone: another list.
      if (widget.following && row == null) _goToEnd();
      if (_place.seen.any((r) => r.key != null)) _place.seen = const [];
      _place.revision++;
      return;
    }
    // Rows came or went between the origin and the reader. A few rows leave
    // the ones on screen laid out; after more, start from the reader's row.
    if (!widget.following && moved!.abs() >= _place.seen.length) {
      final position = widget.controller.scroll;
      final since = position.hasClients && _place.pixels != null
          ? position.position.pixels - _place.pixels!
          : 0.0;
      _goTo(kept.first.index, kept.first.top - since);
    } else {
      _place
        ..seen = kept
        ..revision += 1;
    }
  }

  void _jump(int index, {double? alignment, double? offset}) {
    if (widget.itemCount == 0) return;
    final row = index.clamp(0, widget.itemCount - 1);
    final loose = alignment == null && offset == null;
    final y = (alignment ?? 0) * (_box?.size.height ?? 0) - (offset ?? 0);
    _stop();
    setState(() {
      final shown = _place.seen.any((r) => r.index == row);
      if (shown && !loose) {
        _hold(row, y);
      } else {
        _goTo(row, y);
      }
      _place.loose = loose;
    });
    _scheduleMeasure();
  }

  void _jumpEnd() {
    if (widget.itemCount == 0) return;
    _stop();
    setState(_goToEnd);
    _scheduleMeasure();
  }

  /// Ends a fling or an animation, which would go on to the old offset.
  void _stop() {
    final scroll = widget.controller.scroll;
    if (scroll.hasClients) scroll.jumpTo(scroll.position.pixels);
  }

  void _scheduleMeasure() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) _report();
    });
  }

  void _report() {
    if (_place.pixels == null || _place.seen.isEmpty) return;
    final first = _place.seen.first.index, last = _place.seen.last.index;
    if (first != _top) {
      _top = first;
      widget.onTopIndexChanged?.call(first);
    }
    if (first != _visibleFirst || last != _visibleLast) {
      _visibleFirst = first;
      _visibleLast = last;
      widget.onVisibleRangeChanged?.call(first, last);
    }
  }

  Widget _row(BuildContext context, int index) => Padding(
    key: ValueKey(widget.keyOf?.call(index) ?? index),
    padding: EdgeInsets.only(
      left: widget.padding.left,
      right: widget.padding.right,
      top: index == 0 ? widget.padding.top : 0,
      bottom: index == widget.itemCount - 1 ? widget.padding.bottom : 0,
    ),
    child: widget.itemBuilder(context, index),
  );

  /// Reconciles lazy children after insertion/removal. A navigation fallback
  /// (for example a removed item mapping to its group header) is not identity.
  int? _childIndex(Key key, {required bool backwards}) {
    final lookup = widget.indexOf, keyOf = widget.keyOf;
    if (key is! ValueKey<String> || lookup == null || keyOf == null) {
      return null;
    }
    final row = lookup(key.value);
    if (row == null ||
        row < 0 ||
        row >= widget.itemCount ||
        keyOf(row) != key.value) {
      return null;
    }
    final index = backwards ? _origin - row - 1 : row - _origin;
    if (index < 0 ||
        (backwards ? index >= _origin : index >= widget.itemCount - _origin)) {
      return null;
    }
    return index;
  }

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    key: _viewport,
    child: NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _scheduleMeasure();
        return false;
      },
      child: _AnchoredScrollView(
        controller: widget.controller.scroll,
        center: _forward,
        semanticChildCount: widget.itemCount,
        place: _place,
        origin: _origin,
        keyOf: widget.keyOf,
        slivers: [
          _UpwardList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => _row(context, _origin - index - 1),
              childCount: _origin,
              findChildIndexCallback: (key) =>
                  _childIndex(key, backwards: true),
              semanticIndexCallback: (_, index) => _origin - index - 1,
            ),
          ),
          SliverList(
            key: _forward,
            delegate: SliverChildBuilderDelegate(
              (context, index) => _row(context, _origin + index),
              childCount: widget.itemCount - _origin,
              findChildIndexCallback: (key) =>
                  _childIndex(key, backwards: false),
              semanticIndexOffset: _origin,
            ),
          ),
        ],
      ),
    ),
  );

  @override
  void dispose() {
    _detach(widget.controller);
    super.dispose();
  }
}

/// The half that grows upwards. Its first child is the lowest row, but whoever
/// walks the widget tree meets the rows from the top, as on screen.
class _UpwardList extends SliverList {
  const _UpwardList({required super.delegate});

  @override
  SliverMultiBoxAdaptorElement createElement() => _UpwardElement(this);
}

class _UpwardElement extends SliverMultiBoxAdaptorElement {
  _UpwardElement(super.widget) : super(replaceMovedChildren: true);

  @override
  void visitChildren(ElementVisitor visitor) {
    final children = <Element>[];
    super.visitChildren(children.add);
    children.reversed.forEach(visitor);
  }

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    final children = <Element>[];
    super.debugVisitOnstageChildren(children.add);
    children.reversed.forEach(visitor);
  }
}

class _AnchoredScrollView extends CustomScrollView {
  const _AnchoredScrollView({
    super.controller,
    super.center,
    super.semanticChildCount,
    super.slivers,
    required this.place,
    required this.origin,
    required this.keyOf,
  });

  final _Place place;
  final int origin;
  final String? Function(int index)? keyOf;

  @override
  Widget buildViewport(
    BuildContext context,
    ViewportOffset offset,
    AxisDirection axisDirection,
    List<Widget> slivers,
  ) => _AnchoredViewport(
    axisDirection: axisDirection,
    offset: offset,
    center: center,
    slivers: slivers,
    place: place,
    revision: place.revision,
    origin: origin,
    keyOf: keyOf,
  );
}

class _AnchoredViewport extends Viewport {
  _AnchoredViewport({
    super.axisDirection,
    required super.offset,
    super.center,
    super.slivers,
    required this.place,
    required this.revision,
    required this.origin,
    required this.keyOf,
  });

  final _Place place;
  final int revision;
  final int origin;
  final String? Function(int index)? keyOf;

  @override
  RenderViewport createRenderObject(BuildContext context) =>
      _RenderAnchoredViewport(
        crossAxisDirection: Viewport.getDefaultCrossAxisDirection(
          context,
          axisDirection,
        ),
        offset: offset,
        place: place,
      ).._configure(this);

  @override
  void updateRenderObject(BuildContext context, RenderViewport renderObject) {
    super.updateRenderObject(context, renderObject);
    (renderObject as _RenderAnchoredViewport)._configure(this);
  }
}

/// A viewport that holds a row, or the end of its content, in place. After a
/// layout it compares where that is with where it should be, corrects the
/// scroll offset and lays out again, so no wrong frame is ever painted.
class _RenderAnchoredViewport extends RenderViewport {
  _RenderAnchoredViewport({
    required super.crossAxisDirection,
    required super.offset,
    required this.place,
  });

  /// Heights of rows not laid out are estimates, so one correction may not be
  /// enough.
  static const _maxPasses = 10;
  static const _epsilon = .01;

  final _Place place;
  int _origin = 0, _revision = 0;
  String? Function(int index)? _keyOf;

  void _configure(_AnchoredViewport widget) {
    _origin = widget.origin;
    _keyOf = widget.keyOf;
    if (_revision == widget.revision) return;
    _revision = widget.revision;
    markNeedsLayout();
  }

  /// Where the origin rests at scroll offset 0, as a share of the height. It
  /// keeps the scroll range free of empty space when one half is short.
  double _rest = 0;

  @override
  double get anchor => _rest;

  /// The framework leaves [anchor] out of this, which would scroll a focused
  /// field to the wrong place.
  @override
  RevealedOffset getOffsetToReveal(
    RenderObject target,
    double alignment, {
    Rect? rect,
    Axis? axis,
  }) {
    final to = super.getOffsetToReveal(
      target,
      alignment,
      rect: rect,
      axis: axis,
    );
    final by = _rest * size.height;
    return RevealedOffset(
      offset: to.offset + by,
      rect: to.rect.translate(0, -by),
    );
  }

  Iterable<RenderSliverMultiBoxAdaptor> _slivers(bool forward) sync* {
    for (var s = firstChild; s != null; s = childAfter(s)) {
      final isForward =
          s.constraints.growthDirection == GrowthDirection.forward;
      if (s is RenderSliverMultiBoxAdaptor && isForward == forward) yield s;
    }
  }

  double _extent(bool forward) =>
      _slivers(forward)
          .fold(0, (sum, s) => sum + (s.geometry?.scrollExtent ?? 0));

  /// The rows laid out now, in no order. A viewport may read the sizes of its
  /// slivers' children during its layout only from within a layout callback.
  List<AnchoredRow> _rows() {
    var rows = const <AnchoredRow>[];
    invokeLayoutCallback<BoxConstraints>((_) => rows = _readRows().toList());
    return rows;
  }

  Iterable<AnchoredRow> _readRows() sync* {
    final start = size.height * _rest - offset.pixels;
    for (final forward in [false, true]) {
      for (final sliver in _slivers(forward)) {
        var child = sliver.firstChild;
        for (; child != null; child = sliver.childAfter(child)) {
          final data = child.parentData! as SliverMultiBoxAdaptorParentData;
          final at = data.layoutOffset;
          if (at == null) continue;
          final height = child.size.height;
          yield (
            index: forward ? _origin + data.index! : _origin - data.index! - 1,
            key: null,
            top: forward ? start + at : start - at - height,
            height: height,
          );
        }
      }
    }
  }

  /// How far the content must move up to be where it should; null when
  /// nothing to hold is laid out.
  double? _off(double scrolled, double gap) {
    if (place.toEnd || (place.following && place.gap != null)) {
      return (place.gap ?? 0) + scrolled - gap;
    }
    if (place.seen.isEmpty) return null;
    final tops = {for (final r in _rows()) r.index: r.top};
    final target = place.target;
    if (target != null && tops[target.index] != null) {
      return tops[target.index]! - target.top;
    }
    for (final r in place.seen) {
      final top = tops[r.index];
      if (top != null) return top - (r.top - scrolled);
    }
    return null;
  }

  @override
  void performLayout() {
    final scrolled = place.pixels == null ? 0.0 : offset.pixels - place.pixels!;
    if (scrolled != 0) place.target = null;
    final atEnd = place.toEnd || (place.following && place.gap != null);
    final held = atEnd || scrolled != 0 ? null : place.seen.firstOrNull;
    final h = size.height;
    for (var pass = 0; ; pass++) {
      super.performLayout();
      final before = _extent(false), after = _extent(true);
      double gap() => (1 - _rest) * h + offset.pixels - after;
      if (pass == _maxPasses || h == 0) {
        place.gap = gap();
        break;
      }
      final rest = place.loose ? 0.0 : math.min(1.0, before / h);
      final off = _off(scrolled, gap());
      final by = (rest - _rest) * h + (off ?? 0);
      final low = math.min(0.0, rest * h - before);
      final high = math.max(0.0, after - (1 - rest) * h);
      final pixels = offset.pixels;
      // An overscroll that nothing has to correct is left to its physics.
      final to = by.abs() < _epsilon ? pixels : (pixels + by).clamp(low, high);
      if (rest == _rest && (to - pixels).abs() < _epsilon) {
        place.gap = gap();
        break;
      }
      _rest = rest;
      offset.correctBy(to - pixels);
    }
    final rows = _rows();
    // A row that opens may first get too short to reach the screen and then
    // grow. It stays the one that is held until the reader scrolls.
    if (held != null &&
        rows.any((r) => r.index == held.index && r.top + r.height <= 0)) {
      place.target ??= held;
    }
    place
      ..pixels = offset.pixels
      ..toEnd = false
      ..seen = ([
        for (final r in rows)
          if (r.top + r.height > 0 && r.top < h)
            (
              index: r.index,
              key: _keyOf?.call(r.index),
              top: r.top,
              height: r.height,
            ),
      ]..sort((a, b) => a.index.compareTo(b.index)));
  }
}
