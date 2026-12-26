import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';
import '../catalog_tokens.dart';

const _board = Rect.fromLTWH(0, 0, 600, 400);
const _gridStep = 100.0;
const _shapes = [
  Rect.fromLTWH(80, 60, 160, 100),
  Rect.fromLTWH(320, 200, 180, 120),
];
const _minSide = 4.0;

/// Draws a rectangle by dragging, in content coordinates.
class _RectTool extends BbCanvasTool {
  _RectTool(this.onDone);
  final void Function(Rect rect) onDone;
  Offset? _start;

  @override
  MouseCursor? cursor(BbCanvasPointer pointer) => SystemMouseCursors.precise;

  @override
  bool down(BbCanvasPointer pointer) {
    if (!pointer.isPrimary) return false;
    _start = pointer.position;
    return true;
  }

  @override
  void up(BbCanvasPointer pointer) {
    final rect = Rect.fromPoints(_start!, pointer.position);
    if (rect.shortestSide >= _minSide) onDone(rect);
  }
}

class _Board extends CustomPainter {
  _Board(this.viewport, this.rects, this.colors) : super(repaint: viewport);

  final BbViewport viewport;
  final List<Rect> rects;
  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = colors.border
      ..strokeWidth = Stroke.hair;
    for (var x = _board.left; x <= _board.right; x += _gridStep) {
      canvas.drawLine(
        viewport.toScreen(Offset(x, _board.top)),
        viewport.toScreen(Offset(x, _board.bottom)),
        grid,
      );
    }
    for (var y = _board.top; y <= _board.bottom; y += _gridStep) {
      canvas.drawLine(
        viewport.toScreen(Offset(_board.left, y)),
        viewport.toScreen(Offset(_board.right, y)),
        grid,
      );
    }
    final fill = Paint()..color = colors.accent.withValues(alpha: Alpha.tint);
    final edge = Paint()
      ..color = colors.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = Stroke.regular;
    for (final rect in rects) {
      final screen = viewport.rectToScreen(rect);
      canvas
        ..drawRect(screen, fill)
        ..drawRect(screen, edge);
    }
  }

  @override
  bool shouldRepaint(_Board old) => old.rects != rects || old.colors != colors;
}

class _BoardDemo extends StatefulWidget {
  const _BoardDemo();

  @override
  State<_BoardDemo> createState() => _BoardDemoState();
}

class _BoardDemoState extends State<_BoardDemo> {
  final _viewport = BbViewport(
    minZoom: Sample.zoomMin,
    maxZoom: Sample.zoomMax,
    bounds: BbViewportBounds.reachable,
    contentBounds: _board,
  );
  final _rects = <Rect>[..._shapes];
  late final _tool = _RectTool((rect) => setState(() => _rects.add(rect)));

  @override
  void dispose() {
    _viewport.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stage(
    width: Widths.palette,
    height: Sample.canvasFrame,
    child: BbViewportActions(
      viewport: _viewport,
      fitPadding: const EdgeInsets.all(Space.lg),
      child: BbCanvas(
        viewport: _viewport,
        tool: _tool,
        semanticLabel: 'Drawing board',
        builder: (context, viewport) => CustomPaint(
          painter: _Board(viewport, List.of(_rects), context.colors),
        ),
        overlay: Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.all(Space.sm),
            child: ListenableBuilder(
              listenable: _viewport,
              builder: (context, _) => ZoomControl(
                zoom: _viewport.zoom,
                min: _viewport.lowestZoom,
                max: _viewport.highestZoom,
                fit: const ZoomFitIntent(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _TransformDemo extends StatefulWidget {
  const _TransformDemo();

  @override
  State<_TransformDemo> createState() => _TransformDemoState();
}

class _TransformDemoState extends State<_TransformDemo> {
  final _viewport = BbViewport(
    minZoom: Sample.zoomMin,
    maxZoom: Sample.zoomMax,
    contentBounds: Rect.fromLTWH(
      0,
      0,
      Sample.contentWidth,
      Sample.contentHeight,
    ),
  );

  @override
  void dispose() {
    _viewport.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stage(
    width: Widths.palette,
    height: Sample.contentHeight,
    child: BbViewportActions(
      viewport: _viewport,
      child: BbCanvas(
        viewport: _viewport,
        semanticLabel: 'Page',
        builder: (context, viewport) => BbViewportTransform(
          viewport: viewport,
          child: SizedBox(
            width: Sample.contentWidth,
            height: Sample.contentHeight,
            child: Center(
              child: SizedBox(
                width: Sample.card,
                child: DecoratedBox(
                  decoration: BlockDecoration(
                    color: context.colors.bgElevated,
                    border: Border.all(color: context.colors.border),
                    borderRadius: context.shape.panel,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(Space.xl),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Space.md,
                      children: [
                        Text(
                          'Release checklist',
                          style: ts(
                            context.type.h3,
                            context.colors.textPrimary,
                          ),
                        ),
                        for (final (done, label) in const [
                          (true, 'Write the notes'),
                          (true, 'Tag the build'),
                          (false, 'Publish'),
                        ])
                          Row(
                            spacing: Space.sm,
                            children: [
                              Icon20(
                                done ? Ico.circleCheck : Ico.circle,
                                color: done
                                    ? context.colors.accent
                                    : context.colors.iconTertiary,
                              ),
                              Text(
                                label,
                                style: ts(
                                  context.type.ui,
                                  context.colors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        Button.primary(label: 'Publish', intent: pressed),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        overlay: Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.all(Space.sm),
            child: ListenableBuilder(
              listenable: _viewport,
              builder: (context, _) => ZoomControl(
                zoom: _viewport.zoom,
                min: _viewport.lowestZoom,
                max: _viewport.highestZoom,
                fit: const ZoomFitIntent(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

final canvasSection = CatalogSection('canvas', 'Canvas and viewport', [
  CatalogEntry(
    'BbCanvas',
    (context, _) => const Examples([Example('Grid with shapes', _BoardDemo())]),
    also: const ['BbViewportActions'],
    summary:
        'A movable, zoomable surface that draws content and sends pointer '
        'input to a tool.',
  ),
  CatalogEntry(
    'BbViewportTransform',
    (context, _) => const Examples([Example('Widget tree', _TransformDemo())]),
    summary:
        'Lets a widget tree pan and zoom with the canvas, like a picture '
        'or video.',
  ),
  CatalogEntry(
    'ZoomControl',
    (context, _) => Examples([
      Example('With fit', _ZoomDemo(fit: true)),
      Example('Without fit', _ZoomDemo()),
    ]),
    also: const ['ZoomActions'],
    summary:
        'A compact strip of zoom out, percentage, zoom in and optional '
        'fit buttons.',
  ),
]);

/// A zoom control answered by [ZoomActions] over a plain number.
class _ZoomDemo extends StatefulWidget {
  const _ZoomDemo({this.fit = false});

  final bool fit;

  @override
  State<_ZoomDemo> createState() => _ZoomDemoState();
}

class _ZoomDemoState extends State<_ZoomDemo> {
  final _zoom = ValueNotifier<double>(Sample.zoomStart);

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ZoomActions(
    zoom: _zoom,
    min: Sample.zoomMin,
    max: Sample.zoomMax,
    fit: widget.fit ? () => Sample.zoomFit : null,
    child: ValueListenableBuilder<double>(
      valueListenable: _zoom,
      builder: (context, zoom, _) => ZoomControl(
        zoom: zoom,
        min: Sample.zoomMin,
        max: Sample.zoomMax,
        fit: widget.fit ? const ZoomFitIntent() : null,
      ),
    ),
  );
}
