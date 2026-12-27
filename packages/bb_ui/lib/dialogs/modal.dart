// Modal frames: a centred panel over the dimmed page (desktop dialogs such
// as page history and import), a small confirm dialog, a full-screen
// scaffold with a back button (mobile screens such as trash and history),
// and a spinner for work in progress.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../fields/fields.dart';
import '../foundation/pop_in.dart';
import '../foundation/pressable.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../menus/menu.dart';
import '../tokens.dart';
import 'routes.dart';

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

  final _body = GlobalKey();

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
    // The key keeps its state when it moves into the scroll view and back.
    final body = KeyedSubtree(key: _body, child: builder(context));
    final content = shrink && keyboard > 0
        ? SingleChildScrollView(child: body)
        : body;
    final panel = Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Center(
        child: Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
          },
          child: RouteDismissActions(
            child: FocusFallback(
              child: ConstrainedBox(
                constraints: shrink
                    ? BoxConstraints(maxWidth: w, minWidth: w, maxHeight: h)
                    : BoxConstraints.tight(Size(w, h)),
                child: PopIn(child: MenuSurface(ears: true, child: content)),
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

/// Takes the keyboard focus when its route opens, unless something inside asks
/// for it: a field with `autofocus` comes first.
class FocusFallback extends StatefulWidget {
  const FocusFallback({super.key, required this.child});
  final Widget child;

  @override
  State<FocusFallback> createState() => _FocusFallbackState();
}

class _FocusFallbackState extends State<FocusFallback> {
  final _node = FocusNode(debugLabel: 'Route');

  @override
  void initState() {
    super.initState();
    // The first to ask gets the focus, and a text field asks at the end of the
    // frame that builds it.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => scheduleMicrotask(() {
        if (mounted) FocusScope.of(context).autofocus(_node);
      }),
    );
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: _node, child: widget.child);
}

/// Asks to confirm an action. Completes with true when confirmed.
///
/// [danger] colours the confirm button as a destructive step. With
/// [sideBySide] the two buttons share one row (cancel, then confirm) when the
/// dialog is wide enough for both, and stack otherwise. [body] stands between
/// the [message] and the buttons, for what the person has to look at first, and
/// scrolls when it is too tall.
Future<bool> showConfirm(
  BuildContext context, {
  required String title,
  String? message,
  Widget? body,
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
      body: body,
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
    this.body,
    required this.confirmLabel,
    required this.onDone,
    this.cancelLabel = 'Cancel',
    this.danger = false,
    this.sideBySide = false,
  });
  final String title, confirmLabel, cancelLabel;
  final String? message;

  /// What stands between the [message] and the buttons.
  final Widget? body;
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
    final ok = Button(
      key: const ValueKey('confirm-ok'),
      label: confirmLabel,
      tone: danger ? ButtonTone.danger : ButtonTone.accent,
      intent: Run(() => onDone(true)),
      fill: true,
      outline: false,
      expand: true,
    );
    final cancel = Button.secondary(
      key: const ValueKey('confirm-cancel'),
      label: cancelLabel,
      intent: Run(() => onDone(false)),
      expand: true,
    );
    return Padding(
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
          if (body != null) ...[
            const Gap(Space.md),
            // The buttons stay in sight however tall it is.
            Flexible(child: SingleChildScrollView(child: body)),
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

/// A full-screen page: a bar with back, [title] and [actions], then [body].
///
/// Back shows only where it does something: on a page with another one below
/// it, or under a [PopScope] that answers going back itself.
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
    final route = ModalRoute.of(context);
    final back =
        route != null &&
        (route.canPop || route.popDisposition == RoutePopDisposition.doNotPop);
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
                  if (back) ...[
                    const Gap(Space.xxs),
                    RouteDismissActions(
                      child: Button.icon(
                        Ico.chevronLeft,
                        key: const ValueKey('screen-back'),
                        intent: const DismissIntent(),
                        size: ControlSize.xl,
                        glyph: IconSize.xl,
                        color: c.iconPrimary,
                        semanticLabel: 'Back',
                      ),
                    ),
                  ] else
                    const Gap(Space.lg),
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
                  // As much room above and below as at the side.
                  for (final action in actions)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: Space.sm),
                      child: action,
                    ),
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
    return Pressable(
      intent: intent,
      control: PanelRow,
      controlKey: key,
      touchTarget: false,
      selected: selected,
      selectedColor: context.colors.bgPressed,
      borderRadius: context.shape.ctl,
      padding:
          padding ?? EdgeInsets.symmetric(horizontal: context.metrics.insetX),
      builder: (context, state) => Opacity(
        opacity: intent != null && !state.enabled ? Alpha.muted : 1,
        child: child,
      ),
    );
  }
}
