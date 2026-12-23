// A handle between two panes: drag it, double-click to even the panes out,
// or nudge it with the arrow keys.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// The thin line between two panes that the user moves to resize them.
///
/// [axis] is the way the handle moves: [Axis.horizontal] for a vertical line
/// between panes side by side, [Axis.vertical] for a horizontal line between
/// panes above each other. The handle reports distances along that axis and
/// leaves the layout to its parent: [onDragUpdate] gets the distance from where
/// the drag began, [onNudge] a step from an arrow key (Shift: a larger one),
/// [onEven] a double-click or Enter. The line shows on hover, focus and while
/// dragging.
class ResizeHandle extends StatefulWidget {
  const ResizeHandle({
    super.key,
    required this.axis,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    this.onNudge,
    this.onEven,
    this.dragging = false,
    this.semanticLabel = 'Resize panes',
  });

  final Axis axis;
  final VoidCallback? onDragStart;

  /// The distance moved along [axis] since the drag began.
  final ValueChanged<double>? onDragUpdate;

  /// The drag ended; false when it was cancelled.
  final ValueChanged<bool>? onDragEnd;

  /// An arrow key moved the handle by this distance along [axis].
  final ValueChanged<double>? onNudge;

  /// The panes should be made equal.
  final VoidCallback? onEven;

  /// The parent is moving the panes with this handle: keeps the line lit.
  final bool dragging;
  final String semanticLabel;

  /// The distance of an arrow key, and of one with Shift held.
  static const double step = 16, bigStep = 64;

  @override
  State<ResizeHandle> createState() => _ResizeHandleState();
}

class _ResizeHandleState extends State<ResizeHandle> {
  final _node = FocusNode(debugLabel: 'ResizeHandle');
  bool _hover = false, _focus = false, _drag = false;
  int? _pointer;
  Offset _from = Offset.zero;

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  double _along(Offset o) => widget.axis == Axis.horizontal ? o.dx : o.dy;

  KeyEventResult _onKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final horizontal = widget.axis == Axis.horizontal;
    final key = event.logicalKey;
    final step = HardwareKeyboard.instance.isShiftPressed
        ? ResizeHandle.bigStep
        : ResizeHandle.step;
    if (key ==
        (horizontal
            ? LogicalKeyboardKey.arrowLeft
            : LogicalKeyboardKey.arrowUp)) {
      widget.onNudge?.call(-step);
      return KeyEventResult.handled;
    }
    if (key ==
        (horizontal
            ? LogicalKeyboardKey.arrowRight
            : LogicalKeyboardKey.arrowDown)) {
      widget.onNudge?.call(step);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter) {
      widget.onEven?.call();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final horizontal = widget.axis == Axis.horizontal;
    final lit = _hover || _focus || _drag || widget.dragging;
    final line = DecoratedBox(
      decoration: BlockDecoration(
        color: lit ? c.threadStrong : kTransparent,
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: SizedBox(
        width: horizontal ? Stroke.bold : null,
        height: horizontal ? null : Stroke.bold,
      ),
    );
    return Semantics(
      label: widget.semanticLabel,
      child: Focus(
        focusNode: _node,
        onFocusChange: (v) => setState(
          () => _focus =
              v &&
              FocusManager.instance.highlightMode ==
                  FocusHighlightMode.traditional,
        ),
        onKeyEvent: (node, event) => _onKey(event),
        child: MouseRegion(
          cursor: horizontal
              ? SystemMouseCursors.resizeColumn
              : SystemMouseCursors.resizeRow,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTap: widget.onEven,
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) {
                if (_pointer != null) return;
                _pointer = e.pointer;
                _from = e.position;
                _node.requestFocus();
                setState(() => _drag = true);
                widget.onDragStart?.call();
              },
              onPointerMove: (e) {
                if (e.pointer == _pointer) {
                  widget.onDragUpdate?.call(_along(e.position - _from));
                }
              },
              onPointerUp: (e) {
                if (e.pointer != _pointer) return;
                _pointer = null;
                setState(() => _drag = false);
                widget.onDragEnd?.call(true);
              },
              onPointerCancel: (e) {
                if (e.pointer != _pointer) return;
                _pointer = null;
                setState(() => _drag = false);
                widget.onDragEnd?.call(false);
              },
              child: CustomPaint(
                foregroundPainter: _focus ? _Ring(c.focus) : null,
                child: Padding(
                  padding: horizontal
                      ? const EdgeInsets.symmetric(
                          horizontal: Space.xxs,
                          vertical: Space.md,
                        )
                      : const EdgeInsets.symmetric(
                          horizontal: Space.md,
                          vertical: Space.xxs,
                        ),
                  child: line,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The focus ring: the kit's ring colour around the handle's hit area.
class _Ring extends CustomPainter {
  const _Ring(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawBlock(
      BorderRadius.circular(Radii.md)
          .toRRect(Offset.zero & size)
          .inflate(Sizes.focusGap),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = Stroke.bold,
    );
  }

  @override
  bool shouldRepaint(_Ring old) => old.color != color;
}
