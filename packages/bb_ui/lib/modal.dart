// Modal frames: a centred panel over the dimmed page (desktop dialogs such
// as page history and import), a small confirm dialog, a full-screen
// scaffold with a back button (mobile screens such as trash and history),
// and a spinner for work in progress.

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'actions.dart';
import 'buttons.dart';
import 'hover.dart';
import 'fields.dart';
import 'icons.dart';
import 'menu.dart';
import 'routes.dart';
import 'src/local_intent.dart';
import 'tokens.dart';
import 'layout.dart';

/// Shows [builder] in a centred panel, [width] x [height] at most (and a
/// margin smaller than the window). A [shrink] panel is as tall as its content.
/// Escape and a tap on the barrier close it.
Future<T?> showModalPanel<T>(
  BuildContext context,
  WidgetBuilder builder, {
  double width = Widths.content,
  double height = Heights.dialog,
  bool shrink = false,
}) => Navigator.of(context).push(
  ModalPanelRoute<T>(
    builder: builder,
    width: width,
    height: height,
    shrink: shrink,
    barrier: context.colors.overlay,
    duration: Motion.of(context).fast,
    opener: context,
  ),
);

class ModalPanelRoute<T> extends PopupRoute<T> {
  ModalPanelRoute({
    required this.builder,
    required this.width,
    required this.height,
    required this.shrink,
    required this.barrier,
    this.duration = Motion.fast,
    this.opener,
  });
  final WidgetBuilder builder;
  final double width, height;
  final bool shrink;
  final Color barrier;
  final Duration duration;

  /// The context that opened the panel: controls inside find the Actions
  /// visible there (see [RouteOpener]).
  final BuildContext? opener;

  @override
  Color? get barrierColor => barrier;
  @override
  bool get barrierDismissible => true;
  @override
  String? get barrierLabel => 'Close';
  @override
  Duration get transitionDuration => duration;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    // A dialog route sizes against the screen it covers, less the keyboard.
    // ignore: bb_lints/no_window_size
    final size = MediaQuery.sizeOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final w = (size.width - 2 * Space.xxxl).clamp(Widths.panel, width);
    final room = math.max(0.0, size.height - keyboard - 2 * Space.xxxl);
    final h = room.clamp(math.min(Heights.dialogMin, room), height).toDouble();
    // A panel that is as tall as its content scrolls while a keyboard leaves
    // it less room; a fixed panel holds a body that scrolls itself.
    final content = shrink && keyboard > 0
        ? SingleChildScrollView(child: builder(context))
        : builder(context);
    final panel = Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Center(
        child: Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
          },
          child: RouteDismissActions(
            child: Focus(
              autofocus: true,
              child: ConstrainedBox(
                constraints: shrink
                    ? BoxConstraints(maxWidth: w, minWidth: w, maxHeight: h)
                    : BoxConstraints.tight(Size(w, h)),
                child: MenuSurface(child: content),
              ),
            ),
          ),
        ),
      ),
    );
    final from = opener;
    return from == null ? panel : RouteOpener(opener: from, child: panel);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => MediaQuery.disableAnimationsOf(context)
      ? child
      : FadeTransition(opacity: animation, child: child);
}

/// Asks to confirm an action. Completes with true when confirmed.
///
/// [danger] colours the confirm button as a destructive step. With
/// [sideBySide] the two buttons share one row (cancel, then confirm) when the
/// dialog is wide enough for both, and stack otherwise.
Future<bool> showConfirm(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool danger = false,
  bool sideBySide = false,
}) async {
  final r = await showModalPanel<bool>(
    context,
    (ctx) => ConfirmBox(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      danger: danger,
      sideBySide: sideBySide,
      onDone: (v) => Navigator.of(ctx).pop(v),
    ),
    width: Widths.dialog,
    shrink: true,
  );
  return r ?? false;
}

class ConfirmBox extends StatelessWidget {
  const ConfirmBox({
    super.key,
    required this.title,
    this.message,
    required this.confirmLabel,
    required this.onDone,
    this.cancelLabel = 'Cancel',
    this.danger = false,
    this.sideBySide = false,
  });
  final String title, confirmLabel, cancelLabel;
  final String? message;
  final bool danger;

  /// Put the buttons in one row when the box is wide enough for both.
  final bool sideBySide;
  final ValueChanged<bool> onDone;

  /// The narrowest a button gets before the pair stacks instead.
  static const _minButtonWidth = 120.0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final ok = DialogButton(
      key: const ValueKey('confirm-ok'),
      label: confirmLabel,
      color: danger ? c.inlineCodeText : null,
      filled: true,
      intent: LocalIntent(() => onDone(true)),
    );
    final cancel = DialogButton(
      key: const ValueKey('confirm-cancel'),
      label: cancelLabel,
      intent: LocalIntent(() => onDone(false)),
    );
    return LocalActions(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Space.xl,
          Space.xl,
          Space.xl,
          Space.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: tsDisplay(
                context.type.h3,
                c.textPrimary,
                weight: Weight.display,
              ),
            ),
            if (message != null) ...[
              const Gap(Space.xs),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: ts(ty.uiSmall, c.textSecondary, weight: Weight.regular),
              ),
            ],
            const Gap(Space.lg),
            if (sideBySide)
              LayoutBuilder(
                builder: (context, box) {
                  if (box.maxWidth < 2 * _minButtonWidth + Space.sm) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [ok, const Gap(Space.sm), cancel],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: cancel),
                      const Gap(Space.sm),
                      Expanded(child: ok),
                    ],
                  );
                },
              )
            else ...[
              ok,
              const Gap(Space.sm),
              cancel,
            ],
          ],
        ),
      ),
    );
  }
}

/// A full-width dialog button forwarding to [Button]: [filled] without a
/// [color] is [Button.primary], [filled] with a [color] is
/// [Button.destructive] and an outlined button is [Button.secondary].
class DialogButton extends StatelessWidget {
  const DialogButton({
    super.key,
    required this.label,
    required this.intent,
    this.color,
    this.filled = false,
    this.height,
  });
  final String label;
  final Intent intent;

  /// Any colour now means the destructive look; the value itself is no longer
  /// used.
  final Color? color;
  final bool filled;

  /// The minimum height; null uses the theme's control size. A value is mapped
  /// to the nearest `ControlSize` (a tie takes the smaller).
  final double? height;

  static ControlSize _nearestControlSize(double height) {
    var nearest = ControlSize.values.first;
    var distance = (nearest.height - height).abs();
    for (final candidate in ControlSize.values.skip(1)) {
      final next = (candidate.height - height).abs();
      if (next < distance) {
        nearest = candidate;
        distance = next;
      }
    }
    return nearest;
  }

  @override
  Widget build(BuildContext context) {
    final requested = height;
    final controlSize = requested == null
        ? context.metrics.control
        : _nearestControlSize(requested);
    if (!filled) {
      return Button.secondary(
        label: label,
        intent: intent,
        size: controlSize,
        expand: true,
        touchTarget: false,
        markAs: DialogButton,
        controlKey: key,
      );
    }
    if (color == null) {
      return Button.primary(
        label: label,
        intent: intent,
        size: controlSize,
        expand: true,
        touchTarget: false,
        markAs: DialogButton,
        controlKey: key,
      );
    }
    return Button.destructive(
      label: label,
      intent: intent,
      size: controlSize,
      expand: true,
      touchTarget: false,
      markAs: DialogButton,
      controlKey: key,
    );
  }
}

/// Pushes a full-screen page (mobile) with interactive swipe-back.
Future<T?> pushScreen<T>(
  BuildContext context,
  WidgetBuilder builder, {
  String? name,
  bool fromLeft = false,
  bool bidirectional = false,
  bool swipeBack = true,
}) => Navigator.of(context).push<T>(
  pageRoute<T>(
    builder,
    motion: Motion.of(context),
    slide: true,
    settings: RouteSettings(name: name),
    fromLeft: fromLeft,
    bidirectional: bidirectional,
    swipeBack: swipeBack,
  ),
);

/// A full-screen page: a 44 px bar with back, [title] and [actions], then
/// [body].
class ScreenScaffold extends StatelessWidget {
  const ScreenScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
  });
  final String title;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mq = MediaQuery.of(context);
    return ColoredBox(
      color: c.bgPrimary,
      child: Padding(
        // The keyboard covers the gesture bar, so the larger of the two.
        padding: EdgeInsets.only(
          top: mq.padding.top,
          bottom: math.max(mq.padding.bottom, mq.viewInsets.bottom),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Layout.topbarHeight),
              child: Row(
                children: [
                  const Gap(Space.xxs),
                  RouteDismissActions(
                    child: IconBtn(
                      Ico.chevronLeft,
                      key: const ValueKey('screen-back'),
                      intent: const DismissIntent(),
                      size: ControlSize.xl,
                      glyph: IconSize.xl,
                      color: c.iconPrimary,
                      semanticLabel: 'Back',
                    ),
                  ),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(
                        context.type.ui,
                        c.textPrimary,
                        weight: Weight.strong,
                      ),
                    ),
                  ),
                  ...actions,
                  const Gap(Space.sm),
                ],
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

/// A small rotating arc (work in progress).
class Spinner extends StatefulWidget {
  const Spinner({super.key, this.size = IconSize.sm, this.color});
  final IconSize size;
  final Color? color;

  @override
  State<Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<Spinner> with SingleTickerProviderStateMixin {
  late final _ctl = AnimationController(vsync: this, duration: Motion.spin)
    ..repeat();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.size.px,
    height: widget.size.px,
    child: AnimatedBuilder(
      animation: _ctl,
      builder: (context, _) => CustomPaint(
        painter: _ArcPainter(
          _ctl.value,
          widget.color ?? context.colors.iconSecondary,
        ),
      ),
    ),
  );
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.t, this.color);
  final double t;
  final Color color;

  /// The arc's sweep in half turns.
  static const _sweep = 1.4;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = Stroke.bold
      ..strokeCap = StrokeCap.round;
    final r = (Offset.zero & size).deflate(Stroke.bold);
    canvas.drawArc(r, t * 2 * math.pi, math.pi * _sweep, false, p);
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.t != t || old.color != color;
}

/// A bordered single-line input box (path fields in dialogs).
class InputBox extends StatelessWidget {
  const InputBox({super.key, required this.child, this.height});
  final Widget child;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return FieldFrame(
      height: height ?? context.metrics.field.height,
      child: child,
    );
  }
}

/// A tappable surface row used by lists in panels (kept for symmetry with
/// MenuItem, but without fixed height).
class PanelRow extends StatelessWidget {
  const PanelRow({
    super.key,
    required this.child,
    this.intent,
    this.selected = false,
    this.padding,
  });
  final Widget child;

  /// What a tap does; null draws a plain, non-tappable row in its normal look.
  /// With no enabled Action for it the row is inert and drawn disabled (half
  /// strength).
  final Intent? intent;
  final bool selected;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final onTap = intentHandler(context, intent);
    return ControlMark(
      intent: intent,
      control: runtimeType,
      controlKey: key,
      enabled: onTap != null,
      child: Opacity(
        opacity: intent != null && onTap == null ? Alpha.muted : 1,
        child: Hover(
          onTap: onTap,
          selected: selected,
          selectedColor: context.colors.bgPressed,
          borderRadius: context.shape.ctl,
          padding:
              padding ??
              EdgeInsets.symmetric(horizontal: context.metrics.insetX),
          child: child,
        ),
      ),
    );
  }
}
