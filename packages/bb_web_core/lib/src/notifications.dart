// Flutter's notifications, as far as scrolling needs them: what a scroll view
// tells the widgets above it.
import 'framework.dart';

/// Something that happened below, told to the listeners above.
abstract class Notification {
  /// Tells the listeners above [target], the nearest first, until one says
  /// that none further up is to hear it.
  void dispatch(BuildContext? target) {
    for (var e = (target as Element?)?.parent; e != null; e = e.parent) {
      final widget = e.widget;
      if (widget is NotificationListener && widget._hear(this)) return;
      if (widget is ViewportWidget) passed();
    }
  }

  /// A scroll view stands between what told and who hears from here on.
  void passed() {}
}

class NotificationListener<T extends Notification> extends StatelessWidget {
  const NotificationListener({
    super.key,
    required this.child,
    this.onNotification,
  });
  final Widget child;

  /// Says whether the listeners further up are not to hear it.
  final bool Function(T notification)? onNotification;

  bool _hear(Notification notification) =>
      notification is T && (onNotification?.call(notification) ?? false);

  @override
  Widget build(BuildContext context) => child;
}

/// Whether a [NotificationListener] stands above [context].
bool listened(BuildContext context) {
  for (var e = (context as Element).parent; e != null; e = e.parent) {
    if (e.widget is NotificationListener) return true;
  }
  return false;
}

/// What every scroll view stands in; a notification counts the ones it passes.
abstract class ViewportWidget extends StatefulWidget {
  const ViewportWidget({super.key});
}

/// Which way a person scrolls: [forward] toward the start, [reverse] toward
/// the end.
enum ScrollDirection { idle, forward, reverse }

/// How far a scroll view is scrolled and how far it goes.
abstract mixin class ScrollMetrics {
  double get pixels;
  double get viewportDimension;
  double get maxScrollExtent;
  double get minScrollExtent => 0;
  bool get hasPixels => true;
  bool get hasViewportDimension => true;
  bool get hasContentDimensions => true;
  double get extentBefore => pixels > 0 ? pixels : 0;
  double get extentInside => viewportDimension;
  double get extentAfter =>
      maxScrollExtent > pixels ? maxScrollExtent - pixels : 0;
  bool get atEdge => pixels <= minScrollExtent || pixels >= maxScrollExtent;
}

/// The metrics at one moment.
class FixedScrollMetrics with ScrollMetrics {
  FixedScrollMetrics({
    required this.pixels,
    required this.viewportDimension,
    required this.maxScrollExtent,
  });
  @override
  final double pixels;
  @override
  final double viewportDimension;
  @override
  final double maxScrollExtent;
}

abstract class ScrollNotification extends Notification {
  ScrollNotification({required this.metrics, required this.context});
  final ScrollMetrics metrics;
  final BuildContext context;

  /// How many scroll views it has passed on the way to the listener.
  int get depth => _depth;
  var _depth = 0;

  @override
  void passed() => _depth++;
}

class ScrollStartNotification extends ScrollNotification {
  ScrollStartNotification({required super.metrics, required super.context});
}

class ScrollUpdateNotification extends ScrollNotification {
  ScrollUpdateNotification({
    required super.metrics,
    required super.context,
    this.scrollDelta,
  });
  final double? scrollDelta;
}

class ScrollEndNotification extends ScrollNotification {
  ScrollEndNotification({required super.metrics, required super.context});
}

/// The person turned to scroll [direction], or stopped. A scroll by the code
/// does not tell of it.
class UserScrollNotification extends ScrollNotification {
  UserScrollNotification({
    required super.metrics,
    required super.context,
    required this.direction,
  });
  final ScrollDirection direction;
}

/// The room or the content of a scroll view changed its size.
class ScrollMetricsNotification extends Notification {
  ScrollMetricsNotification({required this.metrics, required this.context});
  final ScrollMetrics metrics;
  final BuildContext context;

  int get depth => _depth;
  var _depth = 0;

  @override
  void passed() => _depth++;
}
