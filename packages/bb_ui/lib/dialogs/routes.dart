// Page routes and scrolling behaviour.

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../navigation/mobile_navigation_gesture.dart';
import '../tokens.dart';

/// Route progress at or below which releasing a horizontal drag commits pop
/// (dragged at least 35% across the viewport).
const _dismissProgress = 0.65;

/// Horizontal fling speed (logical px/s) that commits a swipe-back pop.
const _dismissVelocity = 500.0;

/// A [slide] page (a full-screen page on a phone) slides in from the right (or
/// left when [fromLeft] is true) and supports interactive swipe-back when
/// [swipeBack] is true. Setting [bidirectional] lets a swipe in either
/// horizontal direction dismiss the route. Desktop sheet routes stay
/// transparent and animate their sheet inside the frame so the rail remains
/// fixed. Other pages appear at once.
Route<T> pageRoute<T>(
  WidgetBuilder builder, {
  required bool slide,
  required MotionDurations motion,
  RouteSettings? settings,
  bool desktopSheet = false,
  bool fromLeft = false,
  bool bidirectional = false,
  bool swipeBack = true,
}) {
  if (slide && swipeBack) {
    return _SwipePageRoute<T>(
      builder: builder,
      motion: motion,
      fromLeft: fromLeft,
      bidirectional: bidirectional,
      settings: settings,
    );
  }
  return PageRouteBuilder<T>(
    settings: settings,
    opaque: !desktopSheet,
    maintainState: true,
    transitionDuration: slide || desktopSheet ? motion.sheet : Duration.zero,
    reverseTransitionDuration: slide
        ? motion.standard
        : desktopSheet
        ? motion.sheet
        : Duration.zero,
    pageBuilder: (c, a, b) => builder(c),
    transitionsBuilder: (c, a, b, child) {
      if ((!slide && !desktopSheet) || MediaQuery.disableAnimationsOf(c)) {
        return child;
      }
      if (!slide) return child; // The desktop frame moves only the sheet, leaving the rail fixed.
      final t = CurvedAnimation(parent: a, curve: Motion.easing);
      return SlideTransition(
        position: Tween(
          begin: Offset(fromLeft ? -1 : 1, 0),
          end: Offset.zero,
        ).animate(t),
        child: DecoratedBox(
          decoration: BoxDecoration(boxShadow: c.colors.shadowStack),
          child: child,
        ),
      );
    },
  );
}

class _SwipePageRoute<T> extends PageRoute<T> {
  _SwipePageRoute({
    required this.builder,
    required this.motion,
    required this.fromLeft,
    required this.bidirectional,
    super.settings,
  });

  final WidgetBuilder builder;
  final MotionDurations motion;
  final bool fromLeft;
  final bool bidirectional;

  double _width = 1;
  int _dragDir = 0;
  bool _dragging = false;

  @override
  bool get opaque => true;

  @override
  bool get barrierDismissible => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => motion.sheet;

  @override
  Duration get reverseTransitionDuration => motion.standard;

  void _onDragStart() {
    if (navigator == null || controller == null) return;
    controller!.stop();
    _dragDir = 0;
    _dragging = true;
    navigator!.didStartUserGesture();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final ctl = controller;
    if (!_dragging || ctl == null) return;
    final dx = details.delta.dx;
    if (_dragDir == 0 && dx != 0) {
      if (bidirectional) {
        _dragDir = dx > 0 ? 1 : -1;
      } else if (fromLeft && dx < 0) {
        _dragDir = -1;
      } else if (!fromLeft && dx > 0) {
        _dragDir = 1;
      } else {
        return;
      }
    }
    if (_dragDir == 0) return;
    final signedDx = dx * _dragDir;
    ctl.value = (ctl.value - signedDx / _width).clamp(0.0, 1.0);
  }

  void _onDragEnd(BuildContext context, DragEndDetails details) {
    final ctl = controller;
    final nav = navigator;
    if (!_dragging || ctl == null || nav == null) return;
    _dragging = false;
    if (_dragDir == 0) {
      nav.didStopUserGesture();
      return;
    }
    final velocity = details.velocity.pixelsPerSecond.dx * _dragDir;
    if (ctl.value <= _dismissProgress || velocity > _dismissVelocity) {
      nav.pop();
      nav.didStopUserGesture();
    } else if (MediaQuery.disableAnimationsOf(context)) {
      ctl.value = 1.0;
      _dragDir = 0;
      nav.didStopUserGesture();
    } else {
      ctl
          .animateTo(1.0, duration: motion.standard, curve: Motion.easing)
          .whenComplete(() {
            _dragDir = 0;
            if (nav.mounted) nav.didStopUserGesture();
          });
    }
  }

  void _onDragCancel(BuildContext context) {
    final ctl = controller;
    final nav = navigator;
    if (!_dragging || ctl == null || nav == null) return;
    _dragging = false;
    if (_dragDir == 0 || MediaQuery.disableAnimationsOf(context)) {
      ctl.value = 1.0;
      _dragDir = 0;
      nav.didStopUserGesture();
      return;
    }
    ctl
        .animateTo(1.0, duration: motion.standard, curve: Motion.easing)
        .whenComplete(() {
          _dragDir = 0;
          if (nav.mounted) nav.didStopUserGesture();
        });
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => LayoutBuilder(
    builder: (ctx, box) {
      _width = box.maxWidth > 0 ? box.maxWidth : 1;
      return MobileNavigationGesture(
        enabled: ctx.touch,
        canStart: () => !isFirst,
        onStart: _onDragStart,
        onUpdate: _onDragUpdate,
        onEnd: (details) => _onDragEnd(ctx, details),
        onCancel: () => _onDragCancel(ctx),
        child: builder(ctx),
      );
    },
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final gestureActive = navigator?.userGestureInProgress == true;
    if (!gestureActive && MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final begin = _dragDir != 0
        ? Offset(_dragDir.toDouble(), 0)
        : Offset(fromLeft ? -1 : 1, 0);
    final t = gestureActive
        ? animation
        : CurvedAnimation(parent: animation, curve: Motion.easing);
    return SlideTransition(
      position: Tween(begin: begin, end: Offset.zero).animate(t),
      child: DecoratedBox(
        decoration: BoxDecoration(boxShadow: context.colors.shadowStack),
        child: child,
      ),
    );
  }
}

/// No glow or stretch overscroll; a thin scrollbar on desktop.
class AppScrollBehavior extends ScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.trackpad,
  };

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (context.touch ||
        details.direction == AxisDirection.left ||
        details.direction == AxisDirection.right) {
      return child;
    }
    final c = context.colors;
    return RawScrollbar(
      controller: details.controller,
      thumbColor: c.palette.thumb,
      thickness: Stroke.seam,
      radius: const Radius.circular(Radii.sm),
      crossAxisMargin: Space.hair,
      child: child,
    );
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const ClampingScrollPhysics();
}
