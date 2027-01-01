// Screens, dialogs and menus, by the browser's own means. The first route of
// the page's navigator is the page. Every route above it is a <dialog> opened
// as modal, or, for one that only floats, such as a menu, a popover. The
// browser's Back button closes the top one.
//
// Only what is listed here is there; the rest of Navigator says so.
import 'dart:async';

import 'animation.dart';
import 'env.dart' show windowSize;
import 'events_vm.dart' if (dart.library.js_interop) 'events_web.dart';
import 'framework.dart';
import 'gestures.dart';
import 'node.dart';
import 'painting.dart';
import 'pointer.dart';
import 'route_dom_vm.dart'
    if (dart.library.js_interop) 'route_dom_web.dart'
    as dom;
import 'transitions.dart';
import 'ui.dart';
import 'widgets.dart';

class RouteSettings {
  const RouteSettings({this.name, this.arguments});
  final String? name;
  final Object? arguments;
}

enum RoutePopDisposition { pop, doNotPop, bubble }

typedef RoutePredicate = bool Function(Route<dynamic> route);
typedef RoutePageBuilder = Widget Function(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
);
typedef RouteTransitionsBuilder = Widget Function(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
);

/// How a route stands in the page.
enum _Kind { page, dialog, popover, inside }

var _routes = 0;

abstract class Route<T> {
  Route({RouteSettings? settings, this.requestFocus})
    : settings = settings ?? const RouteSettings();
  final RouteSettings settings;

  /// False for one that leaves the focus where it is.
  final bool? requestFocus;

  NavigatorState? get navigator => _navigator;
  NavigatorState? _navigator;
  final _id = _routes++;
  final _popped = Completer<T?>();
  Future<T?> get popped => _popped.future;

  /// Popped, and on its way out.
  var _leaving = false;
  var _kind = _Kind.page;
  _LayerState? _layer;

  /// What had the focus as it came, the nearest first.
  var _openers = const <Object>[];

  bool get isActive => _navigator != null && !_leaving;
  bool get isCurrent => isActive && identical(_navigator!._current, this);
  bool get isFirst => isActive && identical(_navigator!._first, this);

  void install() {}
  void didPush() {}
  bool didPop(T? result) {
    if (!_popped.isCompleted) _popped.complete(result);
    return true;
  }

  RoutePopDisposition get popDisposition =>
      isFirst ? RoutePopDisposition.bubble : RoutePopDisposition.pop;
  void onPopInvokedWithResult(bool didPop, T? result) {}
  void dispose() {}
}

abstract class OverlayRoute<T> extends Route<T> {
  OverlayRoute({super.settings, super.requestFocus});
}

abstract class TransitionRoute<T> extends OverlayRoute<T> {
  TransitionRoute({super.settings, super.requestFocus});
  Duration get transitionDuration;
  Duration get reverseTransitionDuration => transitionDuration;

  /// Whether what is under it is out of sight once it is there.
  bool get opaque;

  AnimationController? get controller => _controller;
  AnimationController? _controller;
  Animation<double>? get animation => _controller;

  /// A route under another one stays as it is.
  Animation<double>? get secondaryAnimation => kAlwaysDismissedAnimation;

  @override
  void install() {
    super.install();
    _controller = AnimationController(
      duration: transitionDuration,
      reverseDuration: reverseTransitionDuration,
      vsync: navigator!,
    );
  }

  @override
  void didPush() {
    super.didPush();
    _controller!.forward();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }
}

abstract class ModalRoute<T> extends TransitionRoute<T> {
  ModalRoute({super.settings, super.requestFocus});

  static ModalRoute<T>? of<T extends Object?>(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ModalScope>()?.route
          as ModalRoute<T>?;

  Color? get barrierColor;
  bool get barrierDismissible;
  String? get barrierLabel;
  Curve get barrierCurve => Curves.ease;
  bool get maintainState;

  final _scope = FocusScopeNode();
  final _guards = <_PopScopeState<Object?>>{};

  bool get canPop => isActive && !isFirst;
  bool get impliesAppBarDismissal => canPop;

  @override
  RoutePopDisposition get popDisposition =>
      _guards.any((guard) => !guard.widget.canPop)
      ? RoutePopDisposition.doNotPop
      : super.popDisposition;

  @override
  void onPopInvokedWithResult(bool didPop, T? result) {
    for (final guard in [..._guards]) {
      guard._invoked(didPop, result);
    }
    super.onPopInvokedWithResult(didPop, result);
  }

  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  );

  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;

  /// The shade between the route and what is under it. Where a press lands is
  /// asked of the whole route, so this is only looked at.
  Widget buildModalBarrier() {
    const all = {'position': 'absolute', 'inset': '0'};
    final color = barrierColor;
    if (color == null) return const Dom(css: all);
    return FadeTransition(
      opacity: animation!.drive(CurveTween(curve: barrierCurve)),
      child: Dom(css: {...all, 'background-color': color.css}),
    );
  }

  void _changed() => _layer?._changed();
}

abstract class PageRoute<T> extends ModalRoute<T> {
  PageRoute({
    super.settings,
    super.requestFocus,
    this.fullscreenDialog = false,
  });
  final bool fullscreenDialog;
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
}

abstract class PopupRoute<T> extends ModalRoute<T> {
  PopupRoute({super.settings, super.requestFocus});
  @override
  bool get opaque => false;
  @override
  bool get maintainState => true;
}

class PageRouteBuilder<T> extends PageRoute<T> {
  PageRouteBuilder({
    super.settings,
    super.requestFocus,
    super.fullscreenDialog,
    required this.pageBuilder,
    this.transitionsBuilder = _still,
    this.transitionDuration = const Duration(milliseconds: 300),
    this.reverseTransitionDuration = const Duration(milliseconds: 300),
    this.opaque = true,
    this.barrierDismissible = false,
    this.barrierColor,
    this.barrierLabel,
    this.maintainState = true,
  });
  final RoutePageBuilder pageBuilder;
  final RouteTransitionsBuilder transitionsBuilder;
  @override
  final Duration transitionDuration, reverseTransitionDuration;
  @override
  final bool opaque, barrierDismissible, maintainState;
  @override
  final Color? barrierColor;
  @override
  final String? barrierLabel;

  static Widget _still(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => pageBuilder(context, animation, secondaryAnimation);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => transitionsBuilder(context, animation, secondaryAnimation, child);
}

Never _missing(String what) =>
    throw UnsupportedError('$what is not in the web build');

class Navigator extends StatefulWidget {
  const Navigator({super.key, this.initialRoute, this.onGenerateRoute});
  final String? initialRoute;
  final Route<dynamic>? Function(RouteSettings settings)? onGenerateRoute;

  static NavigatorState? maybeOf(
    BuildContext context, {
    bool rootNavigator = false,
  }) {
    final element = context as Element;
    var found = element.state is NavigatorState
        ? element.state! as NavigatorState
        : null;
    if (rootNavigator) {
      element.visitAncestorElements((above) {
        if (above.state case final NavigatorState state) found = state;
        return true;
      });
    } else {
      found ??= context.findAncestorStateOfType<NavigatorState>();
    }
    return found;
  }

  static NavigatorState of(
    BuildContext context, {
    bool rootNavigator = false,
  }) =>
      maybeOf(context, rootNavigator: rootNavigator) ??
      (throw UnsupportedError('Navigator.of: no Navigator above'));

  static Future<T?> push<T extends Object?>(
    BuildContext context,
    Route<T> route,
  ) => of(context).push(route);
  static void pop<T extends Object?>(BuildContext context, [T? result]) =>
      of(context).pop(result);
  static Future<bool> maybePop<T extends Object?>(
    BuildContext context, [
    T? result,
  ]) => of(context).maybePop(result);
  static bool canPop(BuildContext context) => of(context).canPop();
  static void popUntil(BuildContext context, RoutePredicate predicate) =>
      of(context).popUntil(predicate);
  static Never pushNamed(BuildContext context, String name) =>
      _missing('Navigator.pushNamed');
  static Never pushReplacement(BuildContext context, Object route) =>
      _missing('Navigator.pushReplacement');
  static Never pushAndRemoveUntil(
    BuildContext context,
    Object route,
    RoutePredicate predicate,
  ) => _missing('Navigator.pushAndRemoveUntil');

  @override
  State<Navigator> createState() => NavigatorState();
}

class NavigatorState extends State<Navigator>
    with TickerProviderStateMixin<Navigator> {
  final _stack = <Route<Object?>>[];
  final _overlay = OverlayState._();
  OverlayState? get overlay => _overlay;

  /// The page's own navigator: only its routes cover the window.
  var _root = false;

  var _gestures = 0;
  bool get userGestureInProgress => _gestures > 0;
  void didStartUserGesture() {
    _gestures++;
    _changed();
  }

  void didStopUserGesture() {
    _gestures--;
    _changed();
  }

  Route<Object?>? get _current {
    for (final route in _stack.reversed) {
      if (!route._leaving) return route;
    }
    return null;
  }

  Route<Object?>? get _first {
    for (final route in _stack) {
      if (!route._leaving) return route;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _root = context.findAncestorStateOfType<NavigatorState>() == null;
    _overlay._navigator = this;
    if (_root) _History.add(this);
    final route = widget.onGenerateRoute?.call(
      RouteSettings(name: widget.initialRoute ?? '/'),
    );
    if (route == null) _missing('Navigator without a first route');
    _add(route as Route<Object?>, first: true);
  }

  @override
  void dispose() {
    _History.remove(this);
    for (final route in _stack) {
      route.dispose();
    }
    super.dispose();
  }

  void _add(Route<Object?> route, {bool first = false}) {
    route._navigator = this;
    if (!first) {
      final under = _current;
      route._openers = [?dom.focusedElement(), ...?under?._openers];
    }
    route.install();
    route._kind = !_root
        ? _Kind.inside
        : first
        ? _Kind.page
        : route is ModalRoute<Object?> &&
              !route.opaque &&
              route.barrierColor == null &&
              route.barrierDismissible
        ? _Kind.popover
        : _Kind.dialog;
    _stack.add(route);
    if (route is TransitionRoute<Object?>) {
      if (first) {
        route._controller?.value = 1;
      } else {
        route.didPush();
      }
      route._controller?.addStatusListener((_) => _changed());
    }
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    for (final route in _stack) {
      if (route is ModalRoute<Object?>) route._changed();
    }
    if (_root) _History.sync();
  }

  Future<T?> push<T extends Object?>(Route<T> route) {
    _add(route);
    _changed();
    return route.popped;
  }

  /// Closes the top route. The first one stays: leaving the page is the
  /// browser's.
  void pop<T extends Object?>([T? result]) {
    final route = _current;
    if (route == null || identical(route, _first)) return;
    if (!route.didPop(result)) return;
    route._leaving = true;
    route.onPopInvokedWithResult(true, result);
    _changed();
    final controller = route is TransitionRoute<Object?>
        ? route._controller
        : null;
    if (controller == null) {
      _remove(route);
    } else {
      controller.reverse().whenComplete(() => _remove(route));
    }
  }

  Future<bool> maybePop<T extends Object?>([T? result]) async {
    final route = _current;
    switch (route?.popDisposition) {
      case null || RoutePopDisposition.bubble:
        return false;
      case RoutePopDisposition.pop:
        pop(result);
      case RoutePopDisposition.doNotPop:
        route!.onPopInvokedWithResult(false, result);
    }
    return true;
  }

  bool canPop() => !identical(_current, _first);

  void popUntil(RoutePredicate predicate) {
    for (
      var route = _current;
      route != null && !identical(route, _first) && !predicate(route);
      route = _current
    ) {
      pop<Object?>();
      if (identical(route, _current)) return;
    }
  }

  Never pushNamed(String name, {Object? arguments}) =>
      _missing('Navigator.pushNamed');
  Never pushReplacement(Object route, {Object? result}) =>
      _missing('Navigator.pushReplacement');
  Never pushReplacementNamed(String name, {Object? result}) =>
      _missing('Navigator.pushReplacementNamed');
  Never pushAndRemoveUntil(Object route, RoutePredicate predicate) =>
      _missing('Navigator.pushAndRemoveUntil');
  Never removeRoute(Object route) => _missing('Navigator.removeRoute');

  void _remove(Route<Object?> route) {
    if (!mounted || !_stack.contains(route)) return;
    final host = route._layer?._host;
    if (host != null && route._kind != _Kind.page) {
      final free = dom.focusFree(host);
      // What floats in it is not to leave with it.
      _overlay._seat(without: route);
      dom.closeHost(host);
      // Back to what opened it, or to what opened that.
      if (free && route.requestFocus != false) {
        for (final opener in route._openers) {
          if (dom.usable(opener)) {
            dom.focusOn(opener);
            break;
          }
        }
      }
    }
    _stack.remove(route);
    _changed();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      route.dispose();
      route._navigator = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    // What a route that covers all is over is not seen, nor reached.
    var cover = 0;
    for (var i = 0; i < _stack.length; i++) {
      final route = _stack[i];
      if (route case final TransitionRoute<Object?> over
          when !over._leaving && over.opaque && over.animation!.isCompleted)
        cover = i;
    }
    // What floats stands inside the dialog under it, whose rest of the page is
    // out of reach.
    final layers = <(int, List<int>)>[];
    for (var i = 0; i < _stack.length; i++) {
      if (_stack[i]._kind == _Kind.popover &&
          layers.isNotEmpty &&
          _stack[layers.last.$1]._kind == _Kind.dialog) {
        layers.last.$2.add(i);
      } else {
        layers.add((i, []));
      }
    }
    Widget layer(int i, [List<int> floats = const []]) => _Layer(
      key: ValueKey(_stack[i]._id),
      route: _stack[i] as ModalRoute<Object?>,
      hidden: i < cover,
      floats: [for (final float in floats) layer(float)],
    );
    return Dom(
      fill: true,
      tall: true,
      attrs: const {'data-nav': '', 'data-tight': ''},
      css: const {'flex-grow': '1'},
      children: [
        for (final (i, floats) in layers) layer(i, floats),
        _OverlayHost(key: const ValueKey('overlay'), overlay: _overlay),
      ],
    );
  }
}

/// The browser's history: one entry for every route above the page's first, so
/// that Back closes the top one.
abstract final class _History {
  static final _navigators = <NavigatorState>[];

  /// The entry the page shows now.
  static var _at = 0;
  static var _going = false, _due = false, _set = false;

  static void add(NavigatorState navigator) {
    _navigators.add(navigator);
    if (_set) return;
    _set = true;
    FocusNode.autofocuser = dom.autofocusMark;
    FocusManager.holder = () {
      final at = dom.focusedElement();
      return at == null || _navigators.isEmpty
          ? null
          : _Held(at, _navigators.first.context);
    };
    // Loaded again with a route open, which is gone now.
    _at = dom.historyDepth();
    dom.onHistory(_heard);
    sync();
  }

  static void remove(NavigatorState navigator) => _navigators.remove(navigator);

  /// Makes the history as deep as the routes, once what changes them is done:
  /// one route closed and another opened at once is no step.
  static void sync() {
    if (_due) return;
    _due = true;
    scheduleMicrotask(() {
      _due = false;
      if (_going) return;
      var open = 0;
      for (final navigator in _navigators) {
        for (final route in navigator._stack) {
          if (!route._leaving) open++;
        }
        open--;
      }
      if (open > _at) {
        while (_at < open) {
          dom.historyPush(++_at);
        }
      } else if (open < _at) {
        _going = true;
        dom.historyGo(open - _at);
      }
    });
  }

  static void _heard(int depth) {
    if (_going) {
      _going = false;
      _at = depth;
    } else if (depth < _at) {
      var back = _at - depth;
      _at = depth;
      while (back-- > 0) {
        for (final navigator in _navigators.reversed) {
          if (!navigator.canPop()) continue;
          navigator.maybePop<Object?>();
          break;
        }
      }
    } else if (depth > _at) {
      // Forward opens nothing again.
      _going = true;
      dom.historyGo(_at - depth);
      return;
    }
    sync();
  }
}

/// The element that has the focus, to give it back to.
class _Held extends FocusNode {
  _Held(this.element, this.anchor);
  final Object element;
  final BuildContext anchor;

  @override
  BuildContext? get context => dom.usable(element) ? anchor : null;
  @override
  void requestFocus() => dom.focusOn(element);
}

class _ModalScope extends InheritedWidget {
  _ModalScope({required this.route, required super.child})
    : seen = (route.canPop, route.popDisposition, route.isCurrent);
  final ModalRoute<Object?> route;
  final (bool, RoutePopDisposition, bool) seen;
  @override
  bool updateShouldNotify(_ModalScope old) =>
      old.seen != seen || !identical(old.route, route);
}

class _Dismiss extends Action<DismissIntent> {
  _Dismiss(this.route);
  final ModalRoute<Object?> route;
  @override
  bool isEnabled(DismissIntent intent) => route.barrierDismissible;
  @override
  Object? invoke(DismissIntent intent) {
    route.navigator?.maybePop<Object?>();
    return null;
  }
}

class _Page extends StatelessWidget {
  const _Page(this.route);
  final ModalRoute<Object?> route;
  @override
  Widget build(BuildContext context) =>
      route.buildPage(context, route.animation!, route.secondaryAnimation!);
}

/// A dialog or popover covers the window, and what it shows is placed in it.
const _window = {
  'position': 'fixed',
  'inset': '0',
  'width': '100%',
  'height': '100dvh',
  'max-width': 'none',
  'max-height': 'none',
  'margin': '0',
  'padding': '0',
  'border': '0',
  'background': 'transparent',
  'color': 'inherit',
  'overflow': 'hidden',
  'outline': 'none',
};

class _Layer extends StatefulWidget {
  const _Layer({
    super.key,
    required this.route,
    required this.hidden,
    required this.floats,
  });
  final ModalRoute<Object?> route;
  final bool hidden;
  final List<Widget> floats;
  @override
  State<_Layer> createState() => _LayerState();
}

class _LayerState extends State<_Layer> {
  /// Kept, so that a step of a transition builds the page's content no anew.
  late final Widget _page = _Page(widget.route);

  /// Its dialog or popover.
  Object? _host;

  /// A press began beside what the route shows.
  var _beside = false;

  void _changed() => setState(() {});

  @override
  void initState() {
    super.initState();
    widget.route._layer = this;
    if (widget.route._kind != _Kind.page)
      SchedulerBinding.instance.addPostFrameCallback(_open);
  }

  @override
  void dispose() {
    widget.route._layer = null;
    super.dispose();
  }

  void _open(Duration _) {
    if (!mounted) return;
    final host = _host = domOf?.call(context);
    if (host == null) return;
    switch (widget.route._kind) {
      case _Kind.dialog:
        dom.openModal(host);
      case _Kind.popover:
        dom.openPopover(host);
      case _Kind.page || _Kind.inside:
        break;
    }
    widget.route.navigator?._overlay._seat();
  }

  void _dismiss() {
    final route = widget.route;
    if (route.barrierDismissible && route.isCurrent)
      route.navigator!.maybePop<Object?>();
  }

  /// What happens in a route that stands in this one is that one's.
  bool _own(Object? event) => dom.own(_host!, event);

  Map<String, Handler> get _handlers => {
    'keydown': (event) {
      if (_host == null || dom.cancelled(event) || !_own(event)) return;
      if (keyOf(event)!.logicalKey != LogicalKeyboardKey.escape)
        return dom.trapTab(event, _host!);
      keyTaken(event);
      _dismiss();
    },
    'pointerdown': (event) {
      if (_host == null || !_own(event)) return;
      _beside = dom.outside(event, _host!);
      if (widget.route.requestFocus == false) keepFocus(event);
    },
    'click': (event) {
      if (_host == null || !_own(event)) return;
      final beside = _beside && dom.outside(event, _host!);
      _beside = false;
      if (beside) _dismiss();
    },
    // A press of Back where the system hands it to the dialog.
    'cancel': (event) {
      dom.cancel(event);
      _dismiss();
    },
    // Closed by the browser all the same.
    'close': (event) {
      final route = widget.route;
      if (!route.isActive) return;
      if (route.popDisposition == RoutePopDisposition.pop && route.isCurrent) {
        route.navigator!.pop<Object?>();
      } else {
        dom.openModal(_host!);
      }
    },
  };

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final leaving = route._leaving;
    final content = Dom(
      key: const ValueKey('content'),
      attrs: const {'data-tight': '', 'data-content': ''},
      css: {
        if (route._kind != _Kind.page) ...{
          'position': 'absolute',
          'inset': '0',
        } else
          'flex-grow': '1',
        if (widget.hidden) 'visibility': 'hidden',
      },
      children: [
        if (route.maintainState || !widget.hidden)
          _ModalScope(
            route: route,
            child: Actions(
              actions: {DismissIntent: _Dismiss(route)},
              child: ScopeProvider(
                node: route._scope,
                child: Builder(
                  builder: (context) => route.buildTransitions(
                    context,
                    route.animation!,
                    route.secondaryAnimation!,
                    _page,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    if (route._kind == _Kind.page) {
      return Dom(
        attrs: const {'data-tight': ''},
        css: const {'flex-grow': '1'},
        children: [content, ...widget.floats],
      );
    }
    final popover = route._kind == _Kind.popover;
    final inside = route._kind == _Kind.inside;
    return Dom(
      tag: route._kind == _Kind.dialog ? 'dialog' : 'div',
      attrs: {
        if (!inside) ...{'data-route': '', 'tabindex': '-1'},
        if (popover) 'popover': 'manual',
        if (route._kind == _Kind.dialog) 'closedby': 'none',
        // Pressing in a menu that keeps the focus leaves it where it is.
        if (route.requestFocus == false) 'data-keep': '',
      },
      css: {
        if (inside) ...{'position': 'absolute', 'inset': '0'} else ..._window,
        if (!popover && !inside) '::backdrop|background': 'transparent',
        // On its way out it takes no press.
        if (leaving) 'pointer-events': 'none',
      },
      on: inside ? null : _handlers,
      children: [
        Dom(
          key: const ValueKey('barrier'),
          attrs: const {'data-through': ''},
          css: const {'position': 'absolute', 'inset': '0'},
          children: [route.buildModalBarrier()],
        ),
        content,
        ...widget.floats,
      ],
    );
  }
}

/// Answers going back for the route it stands in.
class PopScope<T> extends StatefulWidget {
  const PopScope({
    super.key,
    this.canPop = true,
    this.onPopInvokedWithResult,
    required this.child,
  });
  final bool canPop;
  final void Function(bool didPop, T? result)? onPopInvokedWithResult;
  final Widget child;
  @override
  State<PopScope<T>> createState() => _PopScopeState<T>();
}

class _PopScopeState<T> extends State<PopScope<T>> {
  ModalRoute<Object?>? _route;

  void _invoked(bool didPop, Object? result) =>
      widget.onPopInvokedWithResult?.call(didPop, result as T?);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of<Object?>(context);
    if (identical(route, _route)) return;
    _leave();
    _route = route;
    route?._guards.add(this);
    if (!widget.canPop) _tell();
  }

  @override
  void didUpdateWidget(PopScope<T> old) {
    super.didUpdateWidget(old);
    if (old.canPop != widget.canPop) _tell();
  }

  /// What reads the route is built after this build.
  void _tell() {
    final route = _route;
    scheduleMicrotask(() => route?._changed());
  }

  void _leave() => _route?._guards.remove(this);

  @override
  void dispose() {
    _leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class OverlayEntry {
  OverlayEntry({
    required this.builder,
    this.opaque = false,
    this.maintainState = false,
  });
  final WidgetBuilder builder;
  final bool opaque, maintainState;
  final _id = _routes++;
  OverlayState? _overlay;

  bool get mounted => _overlay != null;

  void remove() {
    _overlay?._remove(this);
    _overlay = null;
  }

  void markNeedsBuild() => _overlay?._changed();
  void dispose() {}
}

/// What floats above a navigator's routes, such as a toast. It stands in the
/// dialog that is open, as the rest of the page is out of reach then.
class OverlayState {
  OverlayState._();
  final _entries = <OverlayEntry>[];
  late NavigatorState _navigator;
  _OverlayHostState? _host;

  /// The element that holds the entries, once it is seen in the page.
  Object? _box;

  BuildContext get context => _host!.context;
  bool get mounted => _host != null;

  void insert(OverlayEntry entry, {OverlayEntry? below, OverlayEntry? above}) {
    final at = below != null
        ? _entries.indexOf(below)
        : above != null
        ? _entries.indexOf(above) + 1
        : _entries.length;
    _entries.insert(at, entry);
    entry._overlay = this;
    _changed();
  }

  void insertAll(Iterable<OverlayEntry> entries) => entries.forEach(insert);

  void _remove(OverlayEntry entry) {
    _entries.remove(entry);
    _changed();
  }

  void _changed() {
    _host?._changed();
    SchedulerBinding.instance.addPostFrameCallback((_) => _seat());
  }

  /// Moves the box to where it can be reached.
  void _seat({Route<Object?>? without}) {
    final host = _host;
    if (host == null || !host.mounted) return;
    final slot = domOf?.call(host.context);
    if (slot == null) return;
    final box = _box ??= dom.firstChild(slot);
    if (box == null) return;
    var target = slot;
    for (final route in _navigator._stack) {
      if (route._kind == _Kind.dialog &&
          !route._leaving &&
          !identical(route, without)) {
        if (route._layer?._host case final dialog?) target = dialog;
      }
    }
    if (dom.parentOf(box) != target) dom.moveInto(box, target);
  }
}

class _OverlayHost extends StatefulWidget {
  const _OverlayHost({super.key, required this.overlay});
  final OverlayState overlay;
  @override
  State<_OverlayHost> createState() => _OverlayHostState();
}

/// Presses pass through a floating layer, except on what takes them.
const _through = {
  'pointer-events': 'none',
  ' :is(button,a,input,textarea,select,[tabindex],[data-focus])|pointer-events':
      'auto',
};

class _OverlayHostState extends State<_OverlayHost> {
  @override
  void initState() {
    super.initState();
    widget.overlay._host = this;
  }

  @override
  void dispose() {
    widget.overlay._host = null;
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) => Dom(
    attrs: const {'data-through': ''},
    css: const {'display': 'contents'},
    children: [
      Dom(
        attrs: const {'data-route': '', 'data-overlay': ''},
        css: const {
          'position': 'fixed',
          'inset': '0',
          'z-index': '1000',
          ..._through,
        },
        children: [
          for (final entry in widget.overlay._entries)
            Dom(
              key: ValueKey(entry._id),
              attrs: const {'data-tight': ''},
              css: const {'position': 'absolute', 'inset': '0'},
              children: [Builder(builder: entry.builder)],
            ),
        ],
      ),
    ],
  );
}

class Overlay {
  static OverlayState? maybeOf(
    BuildContext context, {
    bool rootOverlay = false,
  }) => Navigator.maybeOf(context, rootNavigator: rootOverlay)?.overlay;

  static OverlayState of(BuildContext context, {bool rootOverlay = false}) =>
      maybeOf(context, rootOverlay: rootOverlay) ??
      (throw UnsupportedError('Overlay.of: no Navigator above'));
}

/// A widget of Flutter's that some code asks a context whether it is.
abstract class StatefulElement implements BuildContext {
  State get state;
}

class OverlayPortalController {
  OverlayPortalController({String? debugLabel});
  _OverlayPortalState? _state;
  var _shown = false;
  bool get isShowing => _shown;
  void show() => _set(true);
  void hide() => _set(false);
  void toggle() => _set(!_shown);
  void _set(bool shown) {
    if (shown == _shown) return;
    _shown = shown;
    _state?._changed();
  }
}

/// Shows its overlay child in a popover of its own, above all, while what it
/// builds stays a part of this place in the tree.
class OverlayPortal extends StatefulWidget {
  const OverlayPortal({
    super.key,
    required this.controller,
    required this.overlayChildBuilder,
    this.child,
  });
  final OverlayPortalController controller;
  final WidgetBuilder overlayChildBuilder;
  final Widget? child;
  @override
  State<OverlayPortal> createState() => _OverlayPortalState();
}

class _OverlayPortalState extends State<OverlayPortal> {
  @override
  void initState() {
    super.initState();
    widget.controller._state = this;
  }

  @override
  void didUpdateWidget(OverlayPortal old) {
    super.didUpdateWidget(old);
    widget.controller._state = this;
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) => Dom(
    attrs: const {'data-through': ''},
    css: const {'display': 'contents'},
    children: [
      ?widget.child,
      if (widget.controller.isShowing)
        _Floating(child: Builder(builder: widget.overlayChildBuilder)),
    ],
  );
}

class _Floating extends StatefulWidget {
  const _Floating({required this.child});
  final Widget child;
  @override
  State<_Floating> createState() => _FloatingState();
}

class _FloatingState extends State<_Floating> {
  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (domOf?.call(context) case final host?) dom.openPopover(host);
    });
  }

  @override
  Widget build(BuildContext context) => Dom(
    attrs: const {
      'popover': 'manual',
      'data-route': '',
      'data-keep': '',
      'data-tight': '',
    },
    css: const {..._window, ..._through},
    children: [widget.child],
  );
}

/// The app's frame: a navigator whose first route shows [home].
class WidgetsApp extends StatelessWidget {
  const WidgetsApp({
    super.key,
    this.navigatorKey,
    this.home,
    this.pageRouteBuilder,
    this.builder,
    this.title = '',
    required this.color,
    this.debugShowCheckedModeBanner = true,
  });
  final GlobalKey<NavigatorState>? navigatorKey;
  final Widget? home;
  final PageRoute<T> Function<T>(RouteSettings settings, WidgetBuilder builder)?
  pageRouteBuilder;
  final Widget Function(BuildContext context, Widget? child)? builder;
  final String title;
  final Color color;
  final bool debugShowCheckedModeBanner;

  @override
  Widget build(BuildContext context) {
    final navigator = home == null
        ? null
        : Navigator(
            key: navigatorKey,
            onGenerateRoute: (settings) =>
                pageRouteBuilder!<dynamic>(settings, (context) => home!),
          );
    final around = builder;
    return around == null
        ? navigator!
        : Builder(builder: (context) => around(context, navigator));
  }
}

/// Keys pressed at or below [child] ask for an intent, as seen from where the
/// focus is.
class Shortcuts extends StatelessWidget {
  const Shortcuts({super.key, required this.shortcuts, required this.child});
  final Map<SingleActivator, Intent> shortcuts;
  final Widget child;

  /// The deepest element below [from] that shows where [event] happened.
  static Element _at(Element from, Object? event) {
    Element? found;
    from.visitChildElements((child) {
      if (found != null) return;
      final element = child;
      final shown = domOf?.call(element);
      if (shown != null && dom.under(shown, event)) found = _at(element, event);
    });
    return found ?? from;
  }

  @override
  Widget build(BuildContext context) => Merge(
    on: {
      'keydown': (event) {
        final key = keyOf(event)!.logicalKey;
        for (final MapEntry(key: activator, value: intent)
            in shortcuts.entries) {
          if (activator.trigger != key) continue;
          final run = Actions.handler(_at(context as Element, event), intent);
          if (run == null) continue;
          keyTaken(event);
          run();
          return;
        }
      },
    },
    child: child,
  );
}

class CallbackShortcuts extends StatelessWidget {
  const CallbackShortcuts({
    super.key,
    required this.bindings,
    required this.child,
  });
  final Map<SingleActivator, VoidCallback> bindings;
  final Widget child;
  @override
  Widget build(BuildContext context) => Merge(
    on: {
      'keydown': (event) {
        final key = keyOf(event)!.logicalKey;
        for (final MapEntry(key: activator, value: run) in bindings.entries) {
          if (activator.trigger != key) continue;
          keyTaken(event);
          run();
          return;
        }
      },
    },
    child: child,
  );
}

/// A press here leaves a text field its focus.
class TextFieldTapRegion extends StatelessWidget {
  const TextFieldTapRegion({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Merge(on: const {'pointerdown': keepTyping}, child: child);
}

abstract class SingleChildLayoutDelegate {
  const SingleChildLayoutDelegate();
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints;
  Offset getPositionForChild(Size size, Size childSize) => Offset.zero;
  bool shouldRelayout(covariant SingleChildLayoutDelegate oldDelegate);
}

/// The child takes its own size, is measured, and is then put where
/// [delegate] says.
class CustomSingleChildLayout extends StatefulWidget {
  const CustomSingleChildLayout({
    super.key,
    required this.delegate,
    this.child,
  });
  final SingleChildLayoutDelegate delegate;
  final Widget? child;
  @override
  State<CustomSingleChildLayout> createState() => _PlacedState();
}

class _PlacedState extends State<CustomSingleChildLayout> {
  Offset? _at;
  Size _size = windowSize;

  void _place(Duration _) {
    if (!mounted) return;
    final element = domOf?.call(context);
    if (element == null) return;
    final size = (context.findRenderObject()! as RenderBox).size;
    final (width, height) = dom.childSize(element);
    final at = widget.delegate.getPositionForChild(size, Size(width, height));
    if (at != _at || size.width != _size.width || size.height != _size.height)
      setState(() {
        _at = at;
        _size = size;
      });
  }

  @override
  Widget build(BuildContext context) {
    SchedulerBinding.instance.addPostFrameCallback(_place);
    final room = widget.delegate.getConstraintsForChild(
      BoxConstraints.tight(_size),
    );
    final at = _at;
    return Dom(
      fill: true,
      tall: true,
      css: const {'position': 'relative', 'flex-grow': '1'},
      children: [
        Dom(
          css: {
            'position': 'absolute',
            'left': px(at?.dx ?? 0),
            'top': px(at?.dy ?? 0),
            'width': 'max-content',
            if (room.minWidth > 0) 'min-width': px(room.minWidth),
            if (room.maxWidth.isFinite) 'max-width': px(room.maxWidth),
            if (room.maxHeight.isFinite) 'max-height': px(room.maxHeight),
            // Not seen before it has its place.
            if (at == null) 'opacity': '0',
          },
          children: [?widget.child],
        ),
      ],
    );
  }
}

enum OverflowBarAlignment { start, end, center }

/// A row that wraps where it has not the room.
class OverflowBar extends StatelessWidget {
  const OverflowBar({
    super.key,
    this.spacing = 0,
    this.alignment,
    this.overflowSpacing = 0,
    this.overflowDirection = VerticalDirection.down,
    this.children = const [],
  });
  final double spacing, overflowSpacing;
  final MainAxisAlignment? alignment;
  final VerticalDirection overflowDirection;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Dom(
    css: {
      'flex-direction': 'row',
      'flex-wrap': overflowDirection == VerticalDirection.up
          ? 'wrap-reverse'
          : 'wrap',
      'align-items': 'center',
      if (alignment case final along?)
        'justify-content': switch (along) {
          MainAxisAlignment.start => 'flex-start',
          MainAxisAlignment.end => 'flex-end',
          MainAxisAlignment.center => 'center',
          MainAxisAlignment.spaceBetween => 'space-between',
          MainAxisAlignment.spaceAround => 'space-around',
          MainAxisAlignment.spaceEvenly => 'space-evenly',
        },
      'column-gap': px(spacing),
      'row-gap': px(overflowSpacing),
    },
    children: children,
  );
}

abstract final class MatrixUtils {
  /// The box around [rect] as [transform] shows it.
  static Rect transformRect(Matrix4 transform, Rect rect) => Rect.fromLTRB(
    rect.left * transform.scale + transform.x,
    rect.top * transform.scale + transform.y,
    rect.right * transform.scale + transform.x,
    rect.bottom * transform.scale + transform.y,
  );
}
