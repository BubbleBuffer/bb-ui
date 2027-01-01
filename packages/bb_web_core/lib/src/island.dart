// A part of a page the browser attaches to by itself: a Builder whose builder
// is one of the functions named here. The rest of the page is plain HTML.
import 'framework.dart';
import 'widgets.dart';

/// What stands around an island in the browser, as it does in the page: the
/// theme, rebuilt from the device.
typedef IslandFrame = Widget Function(Widget child);

class Island {
  Island(this.name, this.build, this.frame);
  final String name;
  final WidgetBuilder build;
  final IslandFrame? frame;

  /// The island as it is built alone, with what it read from above in the
  /// page.
  Widget alone(Iterable<Widget Function(Widget child)> read) {
    Widget child = IslandRoot(Builder(builder: build));
    for (final give in read) {
      child = give(child);
    }
    return frame?.call(child) ?? child;
  }
}

final islands = <WidgetBuilder, Island>{};

void island(String name, WidgetBuilder build, {IslandFrame? frame}) =>
    islands[build] = Island(name, build, frame);
