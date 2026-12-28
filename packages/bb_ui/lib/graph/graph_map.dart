// The map: boxes and arrows on a canvas, moved and connected by hand.

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../canvas.dart';
import '../canvas/zoom_control.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'graph_arrange.dart';
import 'graph_look.dart';
import 'graph_model.dart';
import 'graph_session.dart';

/// Boxes land on this grid.
const _grid = 8.0;
const _bigStep = 4;

/// How far a press may move and still be a tap, on screen.
const _slop = 4.0, _touchSlop = 12.0;

/// How near a press has to come to a line, on screen.
const _reach = 8.0, _touchReach = 16.0;
const _doubleTap = Duration(milliseconds: 320);

const _minZoom = .25, _maxZoom = 2.0;

/// The smallest the map gets by itself, so its words can be read.
const _readable = .62;
const _handle = 22.0, _touchHandle = 32.0;
const _arrow = 9.0, _arrowSpread = .46;
const _travel = Duration(milliseconds: 520);
const _dot = 6.0;
const _maxLabel = Widths.popover - Space.xxxl - Space.xl;
const _acrossTall = 2, _acrossWide = 4;
const _maxTextScale = 1.6;
const _pictureInset = Space.xs;

/// The lines that have nothing to do with the selection step back this far.
const _faint = .28;

class GraphMap extends StatefulWidget {
  const GraphMap({
    super.key,
    required this.session,
    required this.viewport,
    required this.focusNode,
  });

  final GraphSession session;
  final BbViewport viewport;
  final FocusNode focusNode;

  @override
  State<GraphMap> createState() => GraphMapState();
}

sealed class _Hit {
  const _Hit();
}

class _OnNode extends _Hit {
  const _OnNode(this.id);
  final String id;
}

class _OnLink extends _Hit {
  const _OnLink(this.id);
  final String id;
}

class _OnHandle extends _Hit {
  const _OnHandle(this.id);
  final String id;
}

class GraphMapState extends State<GraphMap>
    with SingleTickerProviderStateMixin {
  late final _tool = _MapTool(this);
  late final _move = AnimationController(vsync: this, value: 1);
  int _beat = 0;

  Map<String, Rect> _boxes = const {};
  Map<String, Size> _sizes = const {};
  Map<String, GraphLabel> _allLabels = const {}, _labels = const {};
  List<GraphRoute> _routes = const [];
  bool _fitted = false, _stale = true;
  Graph? _routed;
  String? _shown;

  /// The box under the mouse, and the end of an arrow being drawn.
  String? _hovered;
  Offset? _pulling;
  String? _pullFrom, _pullTo;

  GraphSession get _session => widget.session;
  BbViewport get _viewport => widget.viewport;
  Graph get _graph => _session.graph;

  double get _scale =>
      math.min(MediaQuery.textScalerOf(context).scale(1), _maxTextScale);
  Size get _nodeSize => _session.look.nodeSize * _scale;

  @override
  void initState() {
    super.initState();
    _session.addListener(_changed);
    _viewport
      ..minZoom = _minZoom
      ..maxZoom = _maxZoom
      ..bounds = BbViewportBounds.reachable;
    widget.focusNode.addListener(_focusChanged);
    FocusManager.instance.addHighlightModeListener(_highlightChanged);
  }

  @override
  void didUpdateWidget(GraphMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_changed);
      _session.addListener(_changed);
    }
    _stale = true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stale = true;
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_highlightChanged);
    widget.focusNode.removeListener(_focusChanged);
    _session.removeListener(_changed);
    _move.dispose();
    super.dispose();
  }

  void _focusChanged() => setState(() {});
  void _highlightChanged(FocusHighlightMode _) {
    if (mounted) setState(() {});
  }

  void _changed() {
    if (_session.beat != _beat) {
      _beat = _session.beat;
      _move.duration =
          _session.lit == null || MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : _travel;
      _move.forward(from: 0);
    }
    setState(() {});
    // A box chosen somewhere else comes into view.
    final wanted = _session.at ?? _graphSelection;
    if (wanted != _shown) {
      _shown = wanted;
      if (wanted != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => reveal(wanted));
      }
    }
  }

  String? get _graphSelection =>
      _session.controller.selectedNode ??
      _graph.link(_session.controller.selectedLink)?.to;

  // Layout -----------------------------------------------------------------

  void _layOut() {
    if (!_stale && identical(_routed, _graph)) {
      _chooseLabels();
      return;
    }
    _place();
    _stale = false;
    _routed = _graph;
    final size = _nodeSize;
    _boxes = {
      for (final n in _graph.nodes)
        if (n.position case final at?)
          n.id: Rect.fromCenter(
            center: at,
            width: size.width,
            height: size.height,
          ),
    };
    _sizes = {for (final l in _graph.links) l.id: _measure(l)};
    _routes = routeGraph(_graph, _boxes, (link) => _sizes[link.id]!);
    _allLabels = _placed((_) => true);
    _counted = null;
    _chooseLabels();
    final all = [
      ..._boxes.values,
      for (final label in _allLabels.values) label.rect,
    ];
    if (all.isEmpty) return;
    final bounds = all.reduce((a, b) => a.expandToInclude(b));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _viewport.contentBounds = bounds;
    });
  }

  Set<String>? _counted;

  /// The words to show now. With something selected the others go, and what
  /// was only an icon gets its words when there is room.
  void _chooseLabels() {
    final counted = {
      for (final link in _graph.links)
        if (_counts(link)) link.id,
    };
    if (setEquals(counted, _counted)) return;
    _counted = counted;
    _labels = counted.length == _graph.links.length
        ? _allLabels
        : _placed(counted.contains, before: _allLabels);
  }

  Map<String, GraphLabel> _placed(
    bool Function(String link) shown, {
    Map<String, GraphLabel> before = const {},
  }) => placeLabels(
    _routes,
    _boxes.values,
    _sizes,
    Size.square(ControlSize.xs.height * _scale),
    shown: shown,
    before: before,
  );

  /// Gives boxes nobody has placed a place, and shows a newly opened graph.
  void _place() {
    final loose = [
      for (final n in _graph.nodes)
        if (n.position == null) n.id,
    ];
    if (loose.isEmpty) return;
    final places = arrange();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _session.controller.place({for (final id in loose) id: places[id]!});
      _fitted = false;
    });
  }

  Map<String, Offset> arrange() {
    final view = _viewport.viewSize;
    final tall = view.height > view.width;
    return arrangeGraph(
      _graph,
      nodeSize: _nodeSize,
      axis: tall ? Axis.vertical : Axis.horizontal,
      across: tall ? _acrossTall : _acrossWide,
    );
  }

  EdgeInsets get _margin => const EdgeInsets.fromLTRB(
    Space.xl,
    Space.xxl,
    Space.xl,
    Space.xxxl + Space.lg,
  );

  /// Shows everything, or the start and what is near it when that would be
  /// too small to read.
  void fit({bool whole = false}) {
    final zoom = _viewport.fitZoom(padding: _margin);
    if (zoom == null) return;
    if (whole || zoom >= _readable) {
      _viewport.fit(padding: _margin, maxZoom: 1);
      return;
    }
    _viewport.fit(padding: _margin, maxZoom: 1);
    _viewport.zoomAtCenter(_readable);
    if (_graph.start case final start?) reveal(start);
  }

  void reveal(String id) {
    if (!mounted) return;
    final box = _boxes[id];
    if (box != null) _viewport.reveal(box, margin: _margin);
  }

  Offset _snap(Offset at) => Offset(
    (at.dx / _grid).roundToDouble() * _grid,
    (at.dy / _grid).roundToDouble() * _grid,
  );

  /// A free place near [at], for a new box.
  Offset freePlace([Offset? near]) {
    final size = _nodeSize;
    final from = _session.connecting ?? _session.controller.selectedNode;
    final beside = _boxes[from];
    final tall = _viewport.viewSize.height > _viewport.viewSize.width;
    final at =
        near ??
        (beside == null
            ? _viewport.visibleContent.center
            : beside.center +
                  (tall
                      ? Offset(0, size.height * 2 + Space.xxl)
                      : Offset(size.width * 2, 0)));
    final step = tall
        ? Offset(size.width + Space.xl, 0)
        : Offset(0, size.height + Space.xxl);
    for (var i = 0; i <= _boxes.length; i++) {
      // To one side and the other in turn, further each time.
      final off = step * ((i + 1) ~/ 2 * (i.isOdd ? 1 : -1)).toDouble();
      final box = Rect.fromCenter(
        center: at + off,
        width: size.width,
        height: size.height,
      ).inflate(Space.md);
      if (!_boxes.values.any(box.overlaps)) return _snap(at + off);
    }
    return _snap(at);
  }

  // Words on arrows --------------------------------------------------------

  /// In a narrow view a mark is its icon; the panel says the rest.
  bool get _brief => context.sizeClass.isCompact;

  /// Whether [link] is one to look at now: all of them, until something is
  /// selected or tried out.
  bool _counts(GraphLink link) {
    final session = _session;
    if (session.at case final at?) {
      return link.from == at || link.id == session.lit;
    }
    final node = session.connecting ?? session.controller.selectedNode;
    if (node != null) return link.from == node || link.to == node;
    final chosen = session.controller.selectedLink;
    return chosen == null || link.id == chosen;
  }

  TextStyle _linkStyle(BuildContext context) => ts(
    context.type.caption,
    context.colors.textPrimary,
    weight: Weight.strong,
  );
  TextStyle _markStyle(BuildContext context) =>
      ts(context.type.caption, context.colors.textSecondary);

  double _width(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.linear(_scale),
      maxLines: 1,
    )..layout();
    final width = painter.width.ceilToDouble() + Stroke.hair;
    painter.dispose();
    return math.min(width, _maxLabel * _scale);
  }

  Size _measure(GraphLink link) {
    final look = _session.look;
    var width =
        Space.sm * 2 +
        Stroke.hair * 2 +
        _width(look.linkLabel(_graph, link), _linkStyle(context));
    if (look.linkIcon?.call(_graph, link) != null) {
      width += IconSize.xs.px + Space.xxs;
    }
    for (final mark in look.linkMarks?.call(_graph, link) ?? <GraphMark>[]) {
      width += Space.sm + IconSize.xs.px;
      if (!_brief) width += Space.hair + _width(mark.text, _markStyle(context));
    }
    return Size(width, ControlSize.xs.height * _scale);
  }

  // Hits -------------------------------------------------------------------

  /// The knob an arrow is pulled out of.
  Rect? _handleOf(String? id) {
    final box = _boxes[id];
    if (box == null) return null;
    return Rect.fromCircle(
      center: box.centerRight,
      radius: (context.touch ? _touchHandle : _handle) / 2,
    );
  }

  bool _showsHandle(String id) =>
      !_session.trying &&
      _session.connecting == null &&
      _session.canAddLink &&
      (_session.controller.selectedNode == id || _hovered == id);

  _Hit? _hit(BbCanvasPointer p) {
    final near = (p.isTouch ? _touchReach : _reach) * p.contentPerPixel;
    for (final id in [_hovered, _session.controller.selectedNode].nonNulls) {
      if (!_showsHandle(id)) continue;
      if (_handleOf(id)?.inflate(near / 2).contains(p.position) ?? false) {
        return _OnHandle(id);
      }
    }
    for (final node in _stack.reversed) {
      if (_boxes[node.id]?.contains(p.position) ?? false) {
        return _OnNode(node.id);
      }
    }
    (double, String)? best;
    void offer(double distance, String id) {
      if (distance <= near && distance < (best?.$1 ?? double.infinity)) {
        best = (distance, id);
      }
    }

    for (final MapEntry(key: id, value: label) in _labels.entries) {
      offer(_distance(label.rect, p.position), id);
    }
    for (final route in _routes) {
      final metric = route.metric;
      for (var d = 0.0; d <= metric.length; d += _grid) {
        final at = metric.getTangentForOffset(d)?.position;
        // The line stands for the first of its arrows.
        if (at != null) {
          offer((at - p.position).distance + 1, route.links.first);
        }
      }
    }
    return best == null ? null : _OnLink(best!.$2);
  }

  double _distance(Rect rect, Offset at) => Offset(
    math.max(0, math.max(rect.left - at.dx, at.dx - rect.right)),
    math.max(0, math.max(rect.top - at.dy, at.dy - rect.bottom)),
  ).distance;

  void _tap(_Hit? hit, Offset at) {
    final session = _session;
    if (session.trying) return;
    if (session.connecting != null) {
      if (hit is _OnNode) session.connectTo(hit.id);
      return;
    }
    switch (hit) {
      case _OnNode(:final id):
        session.controller.select(node: id);
      case _OnLink(:final id):
        session.controller.select(link: id);
      case _OnHandle(:final id):
        session.connectFrom(id);
      case null:
        session.showWhole(shown: false);
    }
  }

  void _twice(_Hit? hit, Offset at) {
    final session = _session;
    if (session.trying || session.connecting != null) return;
    switch (hit) {
      case _OnNode(:final id):
        session.editName(id);
      case null:
        session.addNode(freePlace(at));
      case _OnLink() || _OnHandle():
        break;
    }
  }

  // Keys -------------------------------------------------------------------

  static final _ways = {
    LogicalKeyboardKey.arrowLeft: const Offset(-1, 0),
    LogicalKeyboardKey.arrowRight: const Offset(1, 0),
    LogicalKeyboardKey.arrowUp: const Offset(0, -1),
    LogicalKeyboardKey.arrowDown: const Offset(0, 1),
  };

  /// The nearest box from [id] that way.
  String? _neighbour(String id, Offset way) {
    final from = _boxes[id]!.center;
    String? best;
    var least = double.infinity;
    for (final MapEntry(:key, :value) in _boxes.entries) {
      final off = value.center - from;
      final ahead = off.dx * way.dx + off.dy * way.dy;
      if (key == id || ahead <= 0) continue;
      final aside = (off.dx * way.dy - off.dy * way.dx).abs();
      // A box straight ahead wins over a nearer one far off to the side.
      final cost = ahead + aside * 2;
      if (cost < least) {
        least = cost;
        best = key;
      }
    }
    return best;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !node.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    final session = _session;
    final controller = session.controller;
    final keys = HardwareKeyboard.instance;
    final command = keys.isControlPressed || keys.isMetaPressed;
    final key = event.logicalKey;
    final selected = controller.selectedNode;
    if (session.trying || _boxes.isEmpty) return KeyEventResult.ignored;

    if (_ways[key] case final way?) {
      if (command) {
        if (selected == null) return KeyEventResult.ignored;
        final step = keys.isShiftPressed ? _grid * _bigStep : _grid;
        controller.updateNode(
          selected,
          (n) => n.copyWith(position: n.position! + way * step),
          gesture: 'nudge $selected',
        );
        return KeyEventResult.handled;
      }
      final from = session.connecting;
      final now = from == null
          ? selected ?? _graph.link(controller.selectedLink)?.from
          : session.target ?? from;
      final next = now == null
          ? _graph.start ?? _graph.nodes.first.id
          : _neighbour(now, way);
      if (next == null) return KeyEventResult.handled;
      from == null ? controller.select(node: next) : session.aim(next);
      reveal(next);
      return KeyEventResult.handled;
    }
    if (command) return KeyEventResult.ignored;
    switch (key) {
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
        if (session.connecting != null) {
          session.connectTo(session.target ?? session.connecting!);
        } else if (selected != null) {
          session.editName(selected);
        } else {
          return KeyEventResult.ignored;
        }
      case LogicalKeyboardKey.delete || LogicalKeyboardKey.backspace:
        if (selected != null) {
          controller.removeNode(selected);
        } else if (controller.selectedLink case final link?) {
          controller.removeLink(link);
        } else {
          return KeyEventResult.ignored;
        }
      case LogicalKeyboardKey.keyC when selected != null:
        session.connectFrom(selected);
      case LogicalKeyboardKey.keyN:
        session.addNode(freePlace());
      case LogicalKeyboardKey.escape:
        if (session.connecting != null) {
          session.stopConnecting();
        } else if (selected != null || controller.selectedLink != null) {
          controller.select();
        } else {
          return KeyEventResult.ignored;
        }
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // Build ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final before = _viewport.viewSize;
      if (_viewport.resize(box.biggest, notify: false)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _viewport.notifyChanged();
          // The panel opened or closed: what was chosen stays in view.
          if (!before.isEmpty && _shown != null) reveal(_shown!);
        });
      }
      _layOut();
      if (!_fitted && _boxes.isNotEmpty) {
        _fitted = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) fit();
        });
      }
      final words = _session.look.words;
      return BbViewportActions(
        viewport: _viewport,
        fitPadding: _margin,
        fitMaxZoom: 1,
        child: Focus(
          focusNode: widget.focusNode,
          onKeyEvent: _onKey,
          child: BbCanvas(
            viewport: _viewport,
            tool: _tool,
            semanticLabel: words.nodes,
            overlay: _overlay(context),
            builder: (context, viewport) => BbViewportTransform(
              viewport: viewport,
              child: SizedBox.square(
                dimension: Stroke.hair,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [_lines(context), ..._words(context), ..._nodes()],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _overlay(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Space.md),
    child: Stack(
      children: [
        if (_session.connecting case final from?)
          Align(
            alignment: Alignment.topCenter,
            child: BlockCard(
              color: context.colors.attnBg,
              borderRadius: context.shape.ctl,
              depth: Blocks.depth,
              padding: const EdgeInsets.symmetric(horizontal: Space.md),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: Space.sm,
                children: [
                  Flexible(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        '${_graph.node(from)?.name} to …',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ts(
                          context.type.ui,
                          context.colors.textPrimary,
                          weight: Weight.strong,
                        ),
                      ),
                    ),
                  ),
                  Button.quiet(
                    key: const ValueKey('graph-connect-cancel'),
                    label: 'Cancel',
                    intent: Run(_session.stopConnecting),
                  ),
                ],
              ),
            ),
          ),
        Align(
          alignment: Alignment.bottomLeft,
          child: ListenableBuilder(
            listenable: _viewport,
            // By touch two fingers zoom.
            builder: (context, _) => context.touch
                ? BlockCard(
                    depth: Blocks.depth,
                    borderRadius: context.shape.ctl,
                    child: const Button.icon(
                      Ico.maximize,
                      key: ValueKey('graph-fit'),
                      intent: ZoomFitIntent(),
                      semanticLabel: 'Show all',
                    ),
                  )
                : ZoomControl(
                    key: const ValueKey('graph-zoom'),
                    zoom: _viewport.zoom,
                    min: _minZoom,
                    max: _maxZoom,
                    fit: const ZoomFitIntent(),
                    fitLabel: 'Show all',
                  ),
          ),
        ),
      ],
    ),
  );

  Widget _lines(BuildContext context) {
    final c = context.colors;
    final controller = _session.controller;
    final pullFrom = _boxes[_pullFrom];
    final target = _boxes[_pullTo];
    return Positioned.fill(
      child: CustomPaint(
        painter: _LinePainter(
          routes: _routes,
          counts: {
            for (final link in _graph.links)
              if (_counts(link)) link.id,
          },
          selected: controller.selectedLink,
          near: _session.trying ? _session.at : controller.selectedNode,
          lit: _session.lit,
          held: _session.held,
          move: _move,
          pull: pullFrom == null || _pulling == null
              ? null
              : (
                  pullFrom.centerRight,
                  target == null
                      ? _pulling!
                      : Offset(
                          _pulling!.dx.clamp(target.left, target.right),
                          _pulling!.dy.clamp(target.top, target.bottom),
                        ),
                ),
          line: c.iconTertiary,
          strong: c.textPrimary,
          mark: c.accentInk,
          ground: c.bgPrimary,
        ),
      ),
    );
  }

  List<Widget> _words(BuildContext context) {
    final look = _session.look;
    return [
      for (final MapEntry(key: id, value: label) in _labels.entries)
        if (_graph.link(id) case final link?)
          Positioned.fromRect(
            rect: label.rect,
            child: _LinkWords(
              key: ValueKey('graph-link-$id'),
              brief: _brief,
              iconOnly: label.brief,
              id: id,
              label: look.linkLabel(_graph, link),
              icon: look.linkIcon?.call(_graph, link),
              marks: look.linkMarks?.call(_graph, link) ?? const [],
              spoken:
                  '${_graph.node(link.from)?.name} to '
                  '${_graph.node(link.to)?.name}',
              style: _linkStyle(context),
              markStyle: _markStyle(context),
              scale: _scale,
              selected: _session.controller.selectedLink == id,
              lit: _session.lit == id,
              held: _session.held.contains(id),
              problem: look.linkProblem?.call(_graph, link),
              onTap: _session.trying
                  ? null
                  : () => _session.controller.select(link: id),
            ),
          ),
    ];
  }

  /// The boxes from back to front: the one to look at now lies on top.
  List<GraphNode> get _stack {
    final front = _session.at ?? _session.controller.selectedNode;
    final nodes = _graph.nodes;
    return [
      for (final node in nodes)
        if (node.id != front) node,
      for (final node in nodes)
        if (node.id == front) node,
    ];
  }

  List<Widget> _nodes() {
    final controller = _session.controller;
    final focused =
        widget.focusNode.hasPrimaryFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return [
      for (final node in _stack)
        if (_boxes[node.id] case final box?) ...[
          Positioned.fromRect(
            rect: box,
            child: _NodeBox(
              key: ValueKey('graph-node-${node.id}'),
              session: _session,
              node: node,
              scale: _scale,
              selected: controller.selectedNode == node.id,
              focused:
                  focused &&
                  node.id ==
                      (_session.connecting == null
                          ? controller.selectedNode
                          : _session.target),
              aimed: _pullTo == node.id || _session.target == node.id,
              onTap: () => _tap(_OnNode(node.id), box.center),
            ),
          ),
          if (_showsHandle(node.id) || _pullFrom == node.id)
            Positioned.fromRect(
              rect: _handleOf(node.id)!,
              // Its own part: on the web a box that reads as a button would
              // take the taps on the half of the knob that lies on it.
              child: Semantics(
                container: true,
                button: true,
                identifier: 'graph-knob-${node.id}',
                label:
                    'Add ${_session.look.words.link.toLowerCase()} '
                    'from ${node.name}',
                onTap: () => _tap(_OnHandle(node.id), box.centerRight),
                excludeSemantics: true,
                child: Builder(
                  builder: (context) => DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: context.colors.accent,
                      border: Border.all(
                        color: context.colors.edge,
                        width: Stroke.regular,
                      ),
                    ),
                    child: Center(
                      child: Icon20(
                        Ico.arrowRight,
                        size: IconSize.xs,
                        color: context.colors.onAccent,
                        mono: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
    ];
  }

  void _refresh() => setState(() {});
}

enum _Doing { nothing, pressing, panning, moving, pulling }

class _MapTool extends BbCanvasTool {
  _MapTool(this.map);
  final GraphMapState map;

  _Doing _doing = _Doing.nothing;
  _Hit? _hit;
  Offset _from = Offset.zero, _grab = Offset.zero;
  static const _gesture = 'move';
  _Hit? _lastHit;
  Duration _lastTap = -_doubleTap;
  Offset _lastAt = Offset.zero;

  @override
  MouseCursor? cursor(BbCanvasPointer pointer) => switch (map._hit(pointer)) {
    _OnHandle() => SystemMouseCursors.precise,
    _OnNode() when map._session.connecting != null => SystemMouseCursors.click,
    _OnNode() when !map._session.trying => SystemMouseCursors.move,
    _OnLink() when !map._session.trying => SystemMouseCursors.click,
    _ => null,
  };

  @override
  void hover(BbCanvasPointer pointer) {
    final hit = map._hit(pointer);
    final id = switch (hit) {
      _OnNode(:final id) || _OnHandle(:final id) => id,
      _ => null,
    };
    if (id != map._hovered) {
      map
        .._hovered = id
        .._refresh();
    }
  }

  @override
  bool down(BbCanvasPointer pointer) {
    if (!pointer.isPrimary) return false;
    map.widget.focusNode.requestFocus();
    _hit = map._hit(pointer);
    _from = pointer.screenPosition;
    _doing = _Doing.pressing;
    if (_hit case _OnNode(:final id)) {
      _grab = map._boxes[id]!.center - pointer.position;
    }
    return true;
  }

  // By touch a box moves once it is selected, so a finger that wants to move
  // the map cannot drag a box along by accident.
  _Doing _begin(BbCanvasPointer p) {
    final session = map._session;
    if (session.trying || session.connecting != null) return _Doing.panning;
    switch (_hit) {
      case _OnHandle(:final id):
        map._pullFrom = id;
        return _Doing.pulling;
      case _OnNode(:final id):
        if (p.isTouch && session.controller.selectedNode != id) {
          return _Doing.panning;
        }
        session.controller.endGesture();
        session.controller.select(node: id);
        return _Doing.moving;
      case _OnLink() || null:
        return _Doing.panning;
    }
  }

  @override
  void move(BbCanvasPointer pointer) {
    if (_doing == _Doing.pressing) {
      final slop = pointer.isTouch ? _touchSlop : _slop;
      if ((pointer.screenPosition - _from).distance <= slop) return;
      _doing = _begin(pointer);
      if (_doing == _Doing.panning) {
        map._viewport.panBy(pointer.screenPosition - _from);
        return;
      }
    }
    switch (_doing) {
      case _Doing.panning:
        map._viewport.panBy(pointer.delta / pointer.contentPerPixel);
      case _Doing.moving:
        final id = (_hit! as _OnNode).id;
        final to = map._snap(pointer.position + _grab);
        if (map._graph.node(id)?.position == to) return;
        map._session.controller.updateNode(
          id,
          (n) => n.copyWith(position: to),
          gesture: _gesture,
        );
      case _Doing.pulling:
        map
          .._pulling = pointer.position
          .._pullTo = _over(pointer.position)
          .._refresh();
      case _Doing.nothing || _Doing.pressing:
        break;
    }
  }

  String? _over(Offset at) {
    for (final node in map._stack.reversed) {
      if (map._boxes[node.id]?.contains(at) ?? false) return node.id;
    }
    return null;
  }

  @override
  void up(BbCanvasPointer pointer) {
    final did = _doing;
    _doing = _Doing.nothing;
    switch (did) {
      case _Doing.pressing:
        _tapped(pointer);
      case _Doing.moving:
        map._session.controller.endGesture();
      case _Doing.pulling:
        final from = map._pullFrom!;
        final to = _over(pointer.position);
        _drop();
        map._session.connectFrom(from);
        // Let go over empty space, the arrow gets a new box to lead to.
        to == null
            ? map._session.addNode(map.freePlace(pointer.position))
            : map._session.connectTo(to);
      case _Doing.nothing || _Doing.panning:
        break;
    }
  }

  void _tapped(BbCanvasPointer pointer) {
    final again =
        pointer.timeStamp - _lastTap < _doubleTap &&
        (pointer.screenPosition - _lastAt).distance < _touchSlop &&
        _same(_hit, _lastHit);
    _lastTap = again ? -_doubleTap : pointer.timeStamp;
    _lastAt = pointer.screenPosition;
    _lastHit = _hit;
    again
        ? map._twice(_hit, pointer.position)
        : map._tap(_hit, pointer.position);
  }

  bool _same(_Hit? a, _Hit? b) => switch ((a, b)) {
    (null, null) => true,
    (_OnNode(id: final a), _OnNode(id: final b)) => a == b,
    _ => false,
  };

  void _drop() => map
    .._pullFrom = null
    .._pullTo = null
    .._pulling = null
    .._refresh();

  @override
  void cancel() {
    if (_doing == _Doing.moving) {
      map._session.controller.cancelGesture(_gesture);
    }
    if (_doing == _Doing.pulling && map.mounted) _drop();
    _doing = _Doing.nothing;
  }
}

class _NodeBox extends StatelessWidget {
  const _NodeBox({
    super.key,
    required this.session,
    required this.node,
    required this.scale,
    required this.selected,
    required this.focused,
    required this.aimed,
    required this.onTap,
  });

  final GraphSession session;
  final GraphNode node;
  final double scale;
  final bool selected, focused, aimed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final look = session.look;
    final graph = session.graph;
    final start = graph.start == node.id;
    final here = session.at == node.id;
    final picture = look.nodePicture?.call(context, graph, node);
    final detail = look.nodeDetail?.call(graph, node);
    final strong = selected || here || aimed;
    return Semantics(
      container: true,
      button: !session.trying,
      selected: selected || here,
      identifier: 'graph-node-${node.id}',
      label: [
        node.name,
        if (start) look.words.start,
        ?detail,
        '${look.words.leaves} ${graph.from(node.id).length}',
      ].join(', '),
      onTap: session.trying ? null : onTap,
      excludeSemantics: true,
      child: MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            if (focused || here)
              Positioned.fill(
                left: -Space.xxs,
                top: -Space.xxs,
                right: -Space.xxs,
                bottom: -Space.xxs - Blocks.depth,
                child: DecoratedBox(
                  decoration: BlockDecoration(
                    borderRadius: context.shape.panel,
                    border: Border.all(
                      color: here ? c.accentInk : c.focus,
                      width: Stroke.seam,
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              bottom: -Blocks.depth,
              child: DecoratedBox(
                decoration: BlockDecoration(
                  color: here
                      ? c.accent
                      : selected || aimed
                      ? c.bgSelectedBlock
                      : c.bgElevated,
                  borderRadius: context.shape.field,
                  border: Border.all(
                    color: c.edge,
                    width: strong || start ? Stroke.bold : Stroke.hair,
                  ),
                  depth: Blocks.depth,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    _pictureInset,
                    _pictureInset,
                    Space.sm,
                    _pictureInset,
                  ),
                  child: Row(
                    children: [
                      if (picture != null) ...[
                        AspectRatio(aspectRatio: 1, child: picture),
                        const Gap(Space.sm),
                      ] else
                        const Gap(Space.xs),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              node.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ts(
                                context.type.uiSmall,
                                here ? c.onAccent : c.textPrimary,
                                weight: Weight.strong,
                              ),
                            ),
                            if (detail != null)
                              Text(
                                detail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ts(
                                  context.type.caption,
                                  here ? c.onAccent : c.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (start)
              Positioned(
                left: Space.sm,
                top: -Space.md,
                child: DecoratedBox(
                  decoration: BlockDecoration(
                    color: c.okBg,
                    borderRadius: context.shape.ctl,
                    border: Border.all(color: c.edge, width: Stroke.regular),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.xs,
                      vertical: Space.hair,
                    ),
                    child: Row(
                      spacing: Space.hair,
                      children: [
                        Icon20(
                          Ico.play,
                          size: IconSize.xs,
                          color: c.textPrimary,
                          mono: true,
                        ),
                        Text(
                          look.words.start,
                          style: ts(
                            context.type.micro,
                            c.textPrimary,
                            weight: Weight.strong,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LinkWords extends StatelessWidget {
  const _LinkWords({
    super.key,
    required this.id,
    required this.label,
    required this.icon,
    required this.marks,
    required this.spoken,
    required this.style,
    required this.markStyle,
    required this.scale,
    required this.selected,
    required this.lit,
    required this.held,
    required this.problem,
    required this.brief,
    required this.iconOnly,
    required this.onTap,
  });

  final bool brief, iconOnly;
  final String id, label, spoken;
  final Ico? icon;
  final List<GraphMark> marks;
  final TextStyle style, markStyle;
  final double scale;
  final bool selected, lit, held;
  final String? problem;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      button: onTap != null,
      selected: selected || lit,
      identifier: 'graph-link-$id',
      label: [
        label,
        for (final mark in marks) mark.label ?? mark.text,
        spoken,
        ?problem,
      ].join(', '),
      onTap: onTap,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BlockDecoration(
          color: lit
              ? c.accent
              : selected
              ? c.bgSelectedBlock
              : problem != null
              ? c.dangerBg
              : held
              ? c.attnBg
              : c.pawBg,
          borderRadius: context.shape.ctl,
          border: Border.all(
            color: selected || lit || held ? c.edge : c.borderTranslucent,
            width: selected || lit || held ? Stroke.regular : Stroke.hair,
          ),
        ),
        child: iconOnly
            ? Center(
                child: Icon20(
                  icon ?? Ico.arrowRight,
                  size: IconSize.xs,
                  color: lit ? c.onAccent : c.textPrimary,
                  mono: true,
                ),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.sm),
                child: MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (icon != null) ...[
                        Icon20(
                          icon!,
                          size: IconSize.xs,
                          color: lit ? c.onAccent : c.textPrimary,
                          mono: true,
                        ),
                        const Gap(Space.xxs),
                      ],
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: _maxLabel * scale,
                        ),
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: lit
                              ? style.copyWith(color: c.onAccent)
                              : style,
                        ),
                      ),
                      for (final mark in marks) ...[
                        const Gap(Space.sm),
                        Icon20(
                          mark.icon,
                          size: IconSize.xs,
                          color: lit ? c.onAccent : c.textSecondary,
                          mono: true,
                        ),
                        if (!brief) ...[
                          const Gap(Space.hair),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: _maxLabel * scale,
                            ),
                            child: Text(
                              mark.text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: lit
                                  ? markStyle.copyWith(color: c.onAccent)
                                  : markStyle,
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

/// Which lines lie over which.
const _rankLit = 2, _rankNear = 1, _rankPlain = 0, _rankFaint = -1;

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.routes,
    required this.counts,
    required this.selected,
    required this.near,
    required this.lit,
    required this.held,
    required this.move,
    required this.pull,
    required this.line,
    required this.strong,
    required this.mark,
    required this.ground,
  }) : super(repaint: move);

  final List<GraphRoute> routes;
  final Set<String> counts;
  final String? selected, near, lit;
  final List<String> held;
  final Animation<double> move;
  final (Offset, Offset)? pull;
  final Color line, strong, mark, ground;

  void _head(Canvas canvas, Offset tip, double direction, Color color) {
    Offset back(double turn) =>
        tip -
        Offset(math.cos(direction + turn), math.sin(direction + turn)) * _arrow;
    canvas.drawPath(
      Path()..addPolygon([tip, back(_arrowSpread), back(-_arrowSpread)], true),
      Paint()..color = color,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width;

    // The strong ones last, over the others.
    int rank(GraphRoute r) => r.links.contains(lit)
        ? _rankLit
        : r.links.contains(selected) || r.from == near
        ? _rankNear
        : r.links.any(counts.contains)
        ? _rankPlain
        : _rankFaint;
    for (final route in [...routes]..sort((a, b) => rank(a) - rank(b))) {
      final taken = route.links.contains(lit);
      final (color, width) = switch (rank(route)) {
        _rankLit => (mark, Stroke.seam),
        _rankNear => (strong, Stroke.bold),
        _rankPlain => (line, Stroke.regular),
        _ => (Color.lerp(ground, line, _faint)!, Stroke.regular),
      };
      final metric = route.metric;
      final end = math.max(0.0, metric.length - _arrow / 2);
      if (!taken) {
        canvas.drawPath(metric.extractPath(0, end), stroke(color, width));
        _head(canvas, route.tip, route.direction, color);
        continue;
      }
      final done = end * move.value;
      canvas
        ..drawPath(metric.extractPath(done, end), stroke(line, Stroke.regular))
        ..drawPath(metric.extractPath(0, done), stroke(color, width));
      _head(canvas, route.tip, route.direction, move.value < 1 ? line : color);
      final at = metric.getTangentForOffset(done)?.position;
      if (at != null && move.value < 1) {
        canvas
          ..drawCircle(at, _dot + Stroke.bold, Paint()..color = ground)
          ..drawCircle(at, _dot, Paint()..color = color);
      }
    }
    if (pull case (final from, final to)?) {
      canvas.drawLine(from, to, stroke(strong, Stroke.bold));
      _head(canvas, to, (to - from).direction, strong);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.routes != routes ||
      !setEquals(old.counts, counts) ||
      old.selected != selected ||
      old.near != near ||
      old.lit != lit ||
      old.held != held ||
      old.pull != pull ||
      old.line != line ||
      old.strong != strong ||
      old.mark != mark ||
      old.ground != ground;
}
