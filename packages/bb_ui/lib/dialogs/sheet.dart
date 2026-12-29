// Bottom sheets (mobile): a route that slides up over a dimmed barrier and a
// surface with a grab handle that closes when dragged down.

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../icons/icons.dart';
import '../tokens.dart';
import '../layout/layout.dart';
import '../lists/list_row.dart';

// Dragging a sheet: how far it follows the finger, and the distance or
// downward speed (logical px per second) that dismisses it.
const _maxDrag = 600.0, _dismissDrag = 120.0, _dismissVelocity = 700.0;

class SheetRoute<T> extends PopupRoute<T> {
  SheetRoute({
    required this.builder,
    required this.barrier,
    this.duration = Motion.sheet,
    this.opener,
  });
  final WidgetBuilder builder;
  final Color barrier;
  final Duration duration;

  /// The context that opened the sheet: controls inside find the Actions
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
    // The sheet stands on the keyboard and ends below the status bar. What is
    // inside sees no keyboard, so it does not make room for it again.
    final page = RouteDismissActions(
      child: Padding(
        padding: EdgeInsets.only(
          top: MediaQuery.paddingOf(context).top,
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: MediaQuery.removeViewInsets(
          context: context,
          removeBottom: true,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Builder(builder: builder),
          ),
        ),
      ),
    );
    final from = opener;
    return from == null ? page : RouteOpener(opener: from, child: page);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final t = CurvedAnimation(
      parent: animation,
      curve: Motion.easing,
      reverseCurve: Motion.easing.flipped,
    );
    return SlideTransition(
      position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(t),
      child: child,
    );
  }
}

/// Shows [builder] in a bottom sheet; completes with what it pops.
Future<T?> showSheet<T>(BuildContext context, WidgetBuilder builder) =>
    Navigator.of(context).push(
      SheetRoute<T>(
        builder: builder,
        barrier: context.colors.overlay,
        duration: Motion.of(context).sheet,
        opener: context,
      ),
    );

/// The sheet's surface: rounded top, grab handle, drag down to close. The
/// [children] scroll when they are taller than the sheet.
///
/// With a [title] the title and a close button, which sends a [DismissIntent],
/// stay above the scrolling [children], which get the sheet's side padding.
/// The sheet is announced by its title.
class SheetSurface extends StatefulWidget {
  const SheetSurface({
    super.key,
    required this.children,
    this.footer,
    this.scroll,
    this.title,
  });
  final List<Widget> children;

  /// Names the sheet, above the [children].
  final String? title;

  /// Scrolls the [children]; without one the sheet has its own.
  final ScrollController? scroll;

  /// Stays in view below the [children] while they scroll: the buttons.
  final Widget? footer;

  @override
  State<SheetSurface> createState() => _SheetSurfaceState();
}

class _SheetSurfaceState extends State<SheetSurface> {
  double _drag = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // A bottom sheet sizes against the screen it rises from.
    // ignore: bb_lints/no_window_size
    final screen = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final title = widget.title;
    final sheet = Transform.translate(
      offset: Offset(0, _drag),
      child: GestureDetector(
        onVerticalDragUpdate: (d) =>
            setState(() => _drag = (_drag + d.delta.dy).clamp(0, _maxDrag)),
        onVerticalDragEnd: (d) {
          if (_drag > _dismissDrag ||
              d.velocity.pixelsPerSecond.dy > _dismissVelocity) {
            Navigator.of(context).pop();
          } else {
            setState(() => _drag = 0);
          }
        },
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(
            maxHeight: screen.height * Layout.sheetHeight,
          ),
          decoration: BlockDecoration(
            color: c.bgElevated,
            borderRadius: context.shape.panel,
            border: Border.all(color: c.edge, width: Stroke.bold),
          ),
          padding: EdgeInsets.only(bottom: safe.bottom + Space.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Gap(Space.sm),
              Center(
                child: Container(
                  width: Sizes.grabWidth,
                  height: Sizes.grabHeight,
                  decoration: BlockDecoration(
                    color: c.borderStrong,
                    borderRadius: Radii.pill,
                  ),
                ),
              ),
              const Gap(Space.md),
              if (title != null) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Layout.gutter,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: tsDisplay(
                              context.type.h3,
                              c.textPrimary,
                              weight: Weight.displayStrong,
                            ),
                          ),
                        ),
                      ),
                      const Gap(Space.sm),
                      const Button.icon(
                        Ico.close,
                        key: ValueKey('dialog-close'),
                        semanticLabel: 'Close',
                        intent: DismissIntent(),
                      ),
                    ],
                  ),
                ),
                const Gap(Space.sm),
              ],
              Flexible(
                child: SingleChildScrollView(
                  controller: widget.scroll,
                  padding: title == null
                      ? null
                      : const EdgeInsets.symmetric(horizontal: Layout.gutter),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: widget.children,
                  ),
                ),
              ),
              if (widget.footer != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Layout.gutter,
                    Space.lg,
                    Layout.gutter,
                    Space.sm,
                  ),
                  child: widget.footer,
                ),
            ],
          ),
        ),
      ),
    );
    if (title == null) return sheet;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: title,
      child: sheet,
    );
  }
}

/// The grey label above a group of sheet rows.
class SheetHeader extends StatelessWidget {
  const SheetHeader(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      Layout.gutter,
      Space.xxs,
      Layout.gutter,
      Space.sm,
    ),
    child: Text(
      text,
      style: ts(context.type.uiSmall, context.colors.textTertiary),
    ),
  );
}

/// One 48 px sheet row: icon, label, a check when [selected].
/// Forwards to [ListRow]; kept until apps have moved.
class SheetItem extends StatelessWidget {
  const SheetItem({
    super.key,
    required this.label,
    required this.intent,
    this.icon,
    this.leading,
    this.selected = false,
    this.danger = false,
    this.detail,
  });
  final String label;

  /// A second, quieter line under the label.
  final String? detail;

  /// What a tap does. With no enabled Action for it the row is inert.
  final Intent intent;
  final Ico? icon;
  final Widget? leading;
  final bool selected;
  final bool danger;

  @override
  Widget build(BuildContext context) => ListRow(
    label: label,
    intent: intent,
    icon: icon,
    leading: leading,
    detail: detail,
    selected: selected,
    danger: danger,
    tall: true,
    touchTarget: false,
    markAs: SheetItem,
    controlKey: key,
  );
}
