// Shared interactive surface: consistent lift, press, focus and reduced motion.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// The corners of a surface that takes a [radius] or whole [corners]: its
/// fill, its focus ring and the outline of a failure all use these. A plain
/// size becomes [Radii.uneven]; the default one follows the theme.
BorderRadius pressCorners(
  BuildContext context,
  double radius,
  BorderRadius? corners,
) => corners ?? (radius == Radii.md ? context.shape.ctl : Radii.uneven(radius));

class Hover extends StatefulWidget {
  const Hover({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onSecondaryTap,
    this.radius = Radii.md,
    this.borderRadius,
    this.selected = false,
    this.selectedColor,
    this.padding = EdgeInsets.zero,
    this.cursor = SystemMouseCursors.click,
    this.hoverColor,
    this.onHoverChanged,
    this.onFocusHighlightChanged,
    this.onFocusChanged,
    this.lift = 1,
    this.shadow,
    this.hoverShadow,
    this.background,
    this.hoverBackground,
    this.pressedBackground,
    this.border,
    this.depth = 0,
    this.held = false,
    this.keepFocus = false,
    this.patch,
    this.focusNode,
  });
  final Widget child;
  final VoidCallback? onTap, onLongPress, onSecondaryTap;
  final ValueChanged<bool>? onFocusHighlightChanged;

  /// Told when the surface gains or loses focus, also where no ring shows.
  final ValueChanged<bool>? onFocusChanged;
  final double radius, lift;
  final BorderRadius? borderRadius;
  final bool selected;
  final Color? selectedColor,
      hoverColor,
      background,
      hoverBackground,
      pressedBackground;
  final EdgeInsetsGeometry padding;
  final MouseCursor cursor;
  final ValueChanged<bool>? onHoverChanged;
  final List<BoxShadow>? shadow, hoverShadow;
  final BoxBorder? border;

  /// How thick the surface is. Above 0 it is a block: a press pushes its face
  /// in and a release springs it back, instead of the lift.
  final double depth;

  /// Keeps a block's face pushed in: busy, or nothing to press.
  final bool held;

  /// Keeps the keyboard focus while there is nothing to press for a moment.
  final bool keepFocus;

  /// The calico patch in the corner while [selected].
  final Color? patch;

  /// The node the surface takes focus with, for a parent that moves focus.
  final FocusNode? focusNode;
  @override
  State<Hover> createState() => _HoverState();
}

class _HoverState extends State<Hover> with SingleTickerProviderStateMixin {
  bool _hover = false, _down = false, _focus = false;
  late final BlockPress _press = BlockPress(this);

  @override
  void initState() {
    super.initState();
    if (widget.depth > 0 && widget.held) _press.down(reduced: true);
  }

  @override
  void didUpdateWidget(Hover old) {
    super.didUpdateWidget(old);
    // A press can switch the control off before the pointer lets go.
    if (widget.onTap == null) _down = false;
    _settle();
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  void _settle() {
    if (widget.depth <= 0) return;
    final reduced = Motion.of(context).reduced;
    if (_down || widget.held) {
      _press.down(reduced: reduced);
    } else {
      _press.up(reduced: reduced);
    }
  }

  void _setDown(bool value) {
    setState(() => _down = value);
    _settle();
  }

  void _setHover(bool v) {
    setState(() => _hover = v);
    widget.onHoverChanged?.call(v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final motion = Motion.of(context);
    final interactive =
        widget.onTap != null ||
        widget.onLongPress != null ||
        widget.onSecondaryTap != null;
    final radius = pressCorners(context, widget.radius, widget.borderRadius);
    // On a raised face the usual tint lies on its own colour, so the side
    // does not show through. A colour that was asked for is used as it is.
    Color over(Color tint) => widget.depth > 0 && widget.background != null
        ? Color.alphaBlend(tint, widget.background!)
        : tint;
    final bg = _down
        ? (widget.pressedBackground ?? over(c.bgPressed))
        : widget.selected
        ? (widget.selectedColor ?? c.bgHover)
        : _hover && interactive
        ? (widget.hoverBackground ?? widget.hoverColor ?? over(c.bgHover))
        : widget.background;
    return FocusableActionDetector(
      enabled: widget.onTap != null || widget.keepFocus,
      focusNode: widget.focusNode,
      onFocusChange: widget.onFocusChanged,
      onShowFocusHighlight: (value) {
        if (value == _focus) return;
        setState(() => _focus = value);
        widget.onFocusHighlightChanged?.call(value);
      },
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            // A key has no release to wait for: the face goes in and out.
            if (widget.onTap != null) {
              _setDown(true);
              _setDown(false);
            }
            widget.onTap?.call();
            return null;
          },
        ),
      },
      child: MouseRegion(
        cursor: interactive ? widget.cursor : MouseCursor.defer,
        onEnter: (_) => _setHover(true),
        onExit: (_) => _setHover(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onSecondaryTap: widget.onSecondaryTap,
          onTapDown: widget.onTap == null ? null : (_) => _setDown(true),
          onTapUp: widget.onTap == null ? null : (_) => _setDown(false),
          onTapCancel: widget.onTap == null ? null : () => _setDown(false),
          child: AnimatedContainer(
            duration: motion.fast,
            curve: Motion.ease,
            transform: Matrix4.translationValues(
              0,
              motion.reduced || widget.depth > 0
                  ? 0
                  : _down
                  ? 1
                  : _hover && interactive
                  ? -widget.lift
                  : 0,
              0,
            ),
            decoration: BlockDecoration(
              color: bg,
              borderRadius: radius,
              border: widget.border,
              depth: widget.depth,
              press: widget.depth > 0 ? _press.value : null,
              patch: widget.selected ? widget.patch : null,
              boxShadow: _hover && interactive
                  ? (widget.hoverShadow ?? widget.shadow)
                  : widget.shadow,
            ),
            child: CustomPaint(
              foregroundPainter: _focus
                  ? _FocusRing(
                      c.focus,
                      radius,
                      (widget.border?.dimensions ?? EdgeInsets.zero)
                          .add(EdgeInsets.only(bottom: widget.depth))
                          .resolve(Directionality.of(context)),
                    )
                  : null,
              child: widget.depth > 0
                  ? AnimatedBuilder(
                      animation: _press.value,
                      builder: (context, child) => Transform.translate(
                        offset: Offset(0, widget.depth * _press.value.value),
                        child: child,
                      ),
                      child: Padding(
                        padding: widget.padding,
                        child: widget.child,
                      ),
                    )
                  : Padding(padding: widget.padding, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

class _FocusRing extends CustomPainter {
  const _FocusRing(this.color, this.radius, this.frame);
  final Color color;
  final BorderRadius radius;

  /// The outline and side around the painted child.
  final EdgeInsets frame;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawBlock(
      radius.toRRect(
        frame.inflateRect(Offset.zero & size).inflate(Sizes.focusGap),
      ),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = Stroke.bold,
    );
  }

  @override
  bool shouldRepaint(_FocusRing old) =>
      old.color != color || old.radius != radius || old.frame != frame;
}
