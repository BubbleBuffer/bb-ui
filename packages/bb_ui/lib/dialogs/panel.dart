// A panel for a few settings or a form: a sheet on a phone, beside the page or
// in the middle of it on a wide window.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'sheet.dart';

/// Where [showPanel] puts a panel in a window that is not compact.
enum PanelPlace {
  /// At the end of the window, as tall as it, so that the page stays in view.
  side,

  /// In the middle, as tall as its content.
  middle,
}

/// Shows [builder] under [title]: a bottom sheet in a compact window, at
/// [place] in a wider one. A window that is resized moves the open panel from
/// one to the other and keeps what is typed in it and how far it is scrolled.
///
/// The content scrolls. [footer] stays in view below it, for the buttons. A
/// field in the content with `autofocus` gets the focus. Escape, the close
/// button and a press beside the panel close it; completes with what it pops.
Future<T?> showPanel<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  WidgetBuilder? footer,
  PanelPlace place = PanelPlace.side,
  double width = Widths.notice,
}) => Navigator.of(context).push(
  PanelRoute<T>(
    title: title,
    builder: builder,
    footer: footer,
    place: place,
    width: width,
    barrier: context.colors.overlay,
    duration: Motion.of(context).sheet,
    opener: context,
  ),
);

/// The route of [showPanel].
class PanelRoute<T> extends PopupRoute<T> {
  PanelRoute({
    required this.title,
    required this.builder,
    required this.barrier,
    this.footer,
    this.place = PanelPlace.side,
    this.width = Widths.notice,
    this.duration = Motion.sheet,
    this.opener,
  });
  final String title;
  final WidgetBuilder builder;
  final WidgetBuilder? footer;
  final PanelPlace place;
  final double width;
  final Color barrier;
  final Duration duration;

  /// The context that opened the panel: controls inside find the Actions
  /// visible there (see [RouteOpener]).
  final BuildContext? opener;

  // They keep their state when the panel changes its form.
  final _body = GlobalKey(), _foot = GlobalKey();
  final _scroll = _KeptScroll();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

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
    final body = Padding(
      key: _body,
      padding: const EdgeInsets.symmetric(horizontal: Layout.gutter),
      child: Builder(builder: builder),
    );
    final foot = footer == null ? null : Builder(key: _foot, builder: footer!);
    final head = _PanelHead(title);
    final compact = context.windowSizeClass.isCompact;
    final media = MediaQuery.of(context);
    final page = Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: RouteDismissActions(
        child: _RouteFocus(
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: title,
            child: Padding(
              // It stands on the keyboard and ends below the status bar.
              padding: EdgeInsets.only(
                top: media.padding.top,
                bottom: media.viewInsets.bottom,
              ),
              child: MediaQuery.removeViewInsets(
                context: context,
                removeBottom: true,
                child: compact
                    ? Align(
                        alignment: Alignment.bottomCenter,
                        child: SheetSurface(
                          scroll: _scroll,
                          footer: foot,
                          children: [head, body],
                        ),
                      )
                    : _Wide(
                        head: head,
                        body: body,
                        foot: foot,
                        scroll: _scroll,
                        place: place,
                        width: width,
                      ),
              ),
            ),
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
    final compact = context.windowSizeClass.isCompact;
    final along = animation.drive(CurveTween(curve: Motion.easing));
    final middle = !compact && place == PanelPlace.middle;
    final start = compact
        ? const Offset(0, 1)
        : middle
        ? Offset.zero
        : const Offset(1, 0);
    return FadeTransition(
      opacity: middle ? along : kAlwaysCompleteAnimation,
      child: SlideTransition(
        position: along.drive(Tween(begin: start, end: Offset.zero)),
        textDirection: Directionality.of(context),
        child: child,
      ),
    );
  }
}

class _PanelHead extends StatelessWidget {
  const _PanelHead(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(
      Layout.gutter,
      0,
      Space.sm,
      Space.sm,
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
                context.colors.textPrimary,
                weight: Weight.displayStrong,
              ),
            ),
          ),
        ),
        const Gap(Space.sm),
        const Button.icon(
          Ico.close,
          semanticLabel: 'Close',
          intent: DismissIntent(),
        ),
      ],
    ),
  );
}

/// The panel in a window that is not compact.
class _Wide extends StatelessWidget {
  const _Wide({
    required this.head,
    required this.body,
    required this.foot,
    required this.scroll,
    required this.place,
    required this.width,
  });
  final Widget head, body;
  final Widget? foot;
  final ScrollController scroll;
  final PanelPlace place;
  final double width;

  @override
  Widget build(BuildContext context) {
    final side = place == PanelPlace.side;
    return Align(
      alignment: side ? AlignmentDirectional.centerEnd : Alignment.center,
      child: Padding(
        padding: const EdgeInsets.all(Space.lg),
        child: SizedBox(
          width: width,
          height: side ? double.infinity : null,
          child: BlockCard(
            child: BlockClip(
              borderRadius: context.shape.panel,
              child: Padding(
                padding: const EdgeInsets.only(top: Space.md),
                child: Column(
                  mainAxisSize: side ? MainAxisSize.max : MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    head,
                    Flexible(
                      fit: side ? FlexFit.tight : FlexFit.loose,
                      child: SingleChildScrollView(
                        controller: scroll,
                        padding: const EdgeInsets.only(bottom: Space.lg),
                        child: body,
                      ),
                    ),
                    if (foot != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          Layout.gutter,
                          Space.sm,
                          Layout.gutter,
                          Layout.gutter,
                        ),
                        child: foot,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Starts the next scroll view it is given to where the last one was.
class _KeptScroll extends ScrollController {
  _KeptScroll() : super(keepScrollOffset: false) {
    addListener(() {
      if (positions.length == 1) _at = position.pixels;
    });
  }
  double _at = 0;

  @override
  double get initialScrollOffset => _at;
}

/// Takes the keyboard focus when its route opens, unless something inside asks
/// for it: a field with `autofocus` comes first.
class _RouteFocus extends StatefulWidget {
  const _RouteFocus({required this.child});
  final Widget child;

  @override
  State<_RouteFocus> createState() => _RouteFocusState();
}

class _RouteFocusState extends State<_RouteFocus> {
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
