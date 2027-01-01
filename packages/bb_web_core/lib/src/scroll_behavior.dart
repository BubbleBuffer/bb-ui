// How the scroll views below are scrolled: whether a mouse drags them, and
// whether they show a bar.
import 'framework.dart';
import 'gestures.dart';

class ScrollBehavior {
  const ScrollBehavior({this.scrollbars = true, this.dragDevices});
  final bool scrollbars;

  /// Null drags by what Flutter does unasked: all but a mouse.
  final Set<PointerDeviceKind>? dragDevices;

  ScrollBehavior copyWith({
    bool? scrollbars,
    Set<PointerDeviceKind>? dragDevices,
  }) => ScrollBehavior(
    scrollbars: scrollbars ?? this.scrollbars,
    dragDevices: dragDevices ?? this.dragDevices,
  );
}

class ScrollConfiguration extends InheritedWidget {
  const ScrollConfiguration({
    super.key,
    required this.behavior,
    required super.child,
  });
  final ScrollBehavior behavior;

  static ScrollBehavior of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<ScrollConfiguration>()
          ?.behavior ??
      const ScrollBehavior();

  @override
  bool updateShouldNotify(ScrollConfiguration old) => old.behavior != behavior;
}
