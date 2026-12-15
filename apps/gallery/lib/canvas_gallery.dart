// A specimen of the canvas: a board that pans and zooms with the wheel, a
// trackpad, two fingers, the middle button or Space, a tool that draws
// rectangles in content coordinates, and a zoom cluster that drives the
// viewport through the zoom Intents.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import 'gallery_tokens.dart';

const _board = Rect.fromLTWH(0, 0, 1200, 800);
const _gridStep = 100.0;
const _minZoom = 0.25;
const _maxZoom = 8.0;
const _minSide = 4.0;

/// Draws a rectangle by dragging; the app owns what a drawing is.
class _RectTool extends BbCanvasTool {
  _RectTool(this.onChanged);
  final void Function({Rect? draft, Rect? committed}) onChanged;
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
  void move(BbCanvasPointer pointer) =>
      onChanged(draft: Rect.fromPoints(_start!, pointer.position));

  @override
  void up(BbCanvasPointer pointer) {
    final r = Rect.fromPoints(_start!, pointer.position);
    onChanged(committed: r.shortestSide >= _minSide ? r : null);
  }

  @override
  void cancel() => onChanged();
}

class CanvasGallery extends StatefulWidget {
  const CanvasGallery({super.key});

  @override
  State<CanvasGallery> createState() => _CanvasGalleryState();
}

class _CanvasGalleryState extends State<CanvasGallery> {
  final _viewport = BbViewport(
    minZoom: _minZoom,
    maxZoom: _maxZoom,
    bounds: BbViewportBounds.reachable,
    contentBounds: _board,
  );
  final _rects = <Rect>[
    const Rect.fromLTWH(200, 150, 300, 200),
    const Rect.fromLTWH(600, 400, 250, 250),
  ];
  Rect? _draft;
  late final _tool = _RectTool(({draft, committed}) {
    setState(() {
      if (committed != null) _rects.add(committed);
      _draft = draft;
    });
  });

  @override
  void dispose() {
    _viewport.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      color: c.desk,
      padding: const EdgeInsets.all(Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.md,
        children: [
          Text('Canvas', style: ts(context.type.title, c.textPrimary)),
          Text(
            'Drag to draw. Wheel, pinch or two fingers zoom and pan; the '
            'middle button or Space with a drag pans.',
            style: ts(context.type.caption, c.textSecondary),
          ),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.bgElevated,
                borderRadius: context.shape.ctl,
                border: Border.all(color: c.border),
              ),
              child: BbViewportActions(
                viewport: _viewport,
                fitPadding: const EdgeInsets.all(Space.xl),
                child: BbCanvas(
                  viewport: _viewport,
                  tool: _tool,
                  semanticLabel: 'Drawing board',
                  parts: [
                    for (var i = 0; i < _rects.length; i++)
                      BbPart(
                        identifier: 'rect-$i',
                        label: 'Rectangle ${i + 1}',
                        rect: _rects[i],
                      ),
                  ],
                  builder: (context, viewport) => CustomPaint(
                    painter: _BoardPainter(
                      viewport,
                      _rects,
                      _draft,
                      grid: c.border,
                      edge: c.borderStrong,
                      fill: c.accent.withValues(alpha: Alpha.tint),
                      ink: c.accent,
                    ),
                  ),
                  overlay: Align(
                    alignment: Alignment.bottomRight,
                    child: Padding(
                      padding: const EdgeInsets.all(Space.md),
                      child: ListenableBuilder(
                        listenable: _viewport,
                        builder: (context, _) => ZoomControl(
                          key: const ValueKey('canvas-zoom'),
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
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(
    this.viewport,
    this.rects,
    this.draft, {
    required this.grid,
    required this.edge,
    required this.fill,
    required this.ink,
  }) : super(repaint: viewport);

  final BbViewport viewport;
  final List<Rect> rects;
  final Rect? draft;
  final Color grid, edge, fill, ink;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = Stroke.hair;
    final visible = viewport.visibleContent.intersect(_board);
    if (!visible.isEmpty) {
      final x0 = (visible.left / _gridStep).floor();
      final x1 = (visible.right / _gridStep).ceil();
      final y0 = (visible.top / _gridStep).floor();
      final y1 = (visible.bottom / _gridStep).ceil();
      for (var x = x0; x <= x1; x++) {
        final px = x * _gridStep;
        canvas.drawLine(
          viewport.toScreen(Offset(px, _board.top)),
          viewport.toScreen(Offset(px, _board.bottom)),
          gridPaint,
        );
      }
      for (var y = y0; y <= y1; y++) {
        final py = y * _gridStep;
        canvas.drawLine(
          viewport.toScreen(Offset(_board.left, py)),
          viewport.toScreen(Offset(_board.right, py)),
          gridPaint,
        );
      }
    }
    canvas.drawRect(
      viewport.rectToScreen(_board),
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = Stroke.regular,
    );
    final fillPaint = Paint()..color = fill;
    final inkPaint = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = Stroke.regular;
    for (final r in [...rects, ?draft]) {
      final s = viewport.rectToScreen(r);
      canvas.drawRect(s, fillPaint);
      canvas.drawRect(s, inkPaint);
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
