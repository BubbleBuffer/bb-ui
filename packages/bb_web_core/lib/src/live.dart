// The browser's frame: the elements are retained, and only those that changed
// are built again. Nothing here touches the page, so it also runs in the VM.
import 'env.dart';
import 'framework.dart';
import 'layout_builder.dart';
import 'node.dart';
import 'painting.dart';
import 'tight.dart';
import 'widgets.dart';

class _Root extends Widget {
  const _Root();
}

/// A node of the last frame, and what stands in its place now.
typedef Change = (VNode, VNode);

/// A page may hold several, one for each island: each builds only what is its
/// own.
class Retained extends Owner {
  Retained(this.build, Env env, {this.mark = ''}) : _env = env {
    retained = true;
    currentEnv = env;
    layoutBox = _boxes;
    onDeviceRead = _deviceRead;
    onWindowRead = _windowRead;
    _root.owner = this;
  }

  final Widget Function() build;
  @override
  final String mark;
  void Function() wake = () {};

  /// Told before what an inherited widget gives changes.
  void Function() before = () {};

  @override
  void beforeNotify() => before();

  @override
  void dirtied(Element element) {
    _dirty.add(element);
    wake();
  }

  static VNode _boxes(
    Element element,
    Widget Function(BuildContext, BoxConstraints) builder,
  ) => (element.owner! as Retained)._box(element, builder);
  Env _env;
  final _root = Element(const _Root(), null);
  final _dirty = <Element>{};

  /// Who asked about the device, and about the size of its window.
  final _device = <Element>{}, _window = <Element>{};

  /// What the page shows of it: all, or from where the island begins.
  VNode get tree => _top ?? _root.node!;
  VNode? _top;

  static VNode? _island(VNode node) {
    if (node.island != null) return node;
    for (final child in node.children) {
      if (_island(child) case final found?) return found;
    }
    return null;
  }

  static void _deviceRead() {
    final element = building;
    if (element?.owner case final Retained tree) tree._device.add(element!);
  }

  static void _windowRead() {
    final element = building;
    if (element?.owner case final Retained tree) tree._window.add(element!);
  }

  /// Builds everything, as the page was written.
  VNode first() {
    adopting = true;
    _root.node = _root.child(build());
    adopting = false;
    _top = _island(_root.node!);
    return tree;
  }

  /// The device is another, or its window: what asked about it is built again.
  void device(Env env) {
    final was = _env;
    currentEnv = _env = env;
    if (env.dark != was.dark ||
        env.touch != was.touch ||
        env.still != was.still)
      _again(_device);
    if (env.window != was.window) _again(_window);
  }

  static bool _left(Element element) => element.unmounted;

  static void _again(Set<Element> readers) {
    readers.removeWhere(_left);
    for (final element in [...readers]) {
      element.dependenciesChanged();
    }
  }

  /// Builds what is dirty, the shallowest first.
  List<Change> frame() {
    for (final node in carried) {
      node
        ..carried = false
        ..moved = null;
    }
    carried.clear();
    final changes = <Change>[];
    for (var round = 0; _dirty.isNotEmpty && round < 8; round++) {
      final batch = _dirty.toList()..sort((a, b) => a.depth - b.depth);
      _dirty.clear();
      for (final element in batch) {
        // One built with something above it needs no second build.
        if (element.unmounted || !element.dirty) continue;
        final change = _rebuild(element);
        if (change != null) changes.add(change);
      }
    }
    if (_dirty.isNotEmpty) wake();
    // What has left is not kept for the next change of the device or window.
    _device.removeWhere(_left);
    _window.removeWhere(_left);
    unmountLeft();
    // Something above the island was built again, and with it the island.
    if (_top case final old?) {
      final top = _island(_root.node!)!;
      if (!identical(top, old)) changes.insert(0, (old, _top = top));
    }
    return changes;
  }

  /// Builds what was put off: a [Later], or a LayoutBuilder's box for [width].
  /// With [stands], the page already shows it.
  Change? take(Element element, {required bool stands, double? width}) {
    final was = adopting;
    element
      ..waiting = null
      ..width = width;
    adopting = stands;
    final change = _rebuild(element);
    adopting = was;
    unmountLeft();
    // What was built anew can be where the island begins.
    if (_top case final top?) {
      final now = _island(_root.node!)!;
      if (!identical(now, top)) return (top, _top = now);
    }
    return change;
  }

  VNode _box(
    Element element,
    Widget Function(BuildContext, BoxConstraints) builder,
  ) {
    if (element.width == null) {
      element.waiting = element.widget;
      return layoutNode(VNode('div'))
        ..children.clear()
        ..later = element;
    }
    final child = element.child(
      Builder(
        builder: (context) {
          final height = boxAbove(element).height;
          return builder(
            context,
            element.measure == null
                ? offered(element.width!, height)
                : Unmeasured(element, height),
          );
        },
      ),
    );
    // The box's own node stays with what is in it: only a width changes it.
    if (element.node case final last?
        when forced == 0 &&
            last.stays &&
            last.fixed &&
            identical(last.children.firstOrNull, child)) {
      if (last.attrs['data-widths'] == element.limits?.join(' ')) return last;
    }
    return layoutNode(
      child,
      container: element.limits == null
          ? null
          : const {'container-type': 'inline-size'},
      limits: element.limits,
    );
  }

  /// Builds [element] and puts its node where the last one was: in every
  /// element up to the one that holds it among its children.
  Change? _rebuild(Element element) {
    var old = element.node!;
    var node = element.rebuild();
    if (identical(old, node)) return null;
    for (var above = element.parent; above != null; above = above.parent) {
      final held = above.node!..forget();
      final widget = above.widget;
      if (widget is Merge && partFor(widget) == null) {
        old = held;
        node = above.node = widget.decorate(node.copy())
          ..island ??= held.island;
      } else if (identical(held, old)) {
        above.node = node..island ??= held.island;
      } else {
        node.key ??= old.key;
        held.children[held.children.indexWhere((c) => identical(c, old))] =
            node;
        for (
          var higher = above.parent;
          higher != null;
          higher = higher.parent
        ) {
          higher.node!.forget();
        }
        break;
      }
    }
    // Where the island begins stays so, whatever stands there now.
    node.island ??= old.island;
    return (old, node);
  }
}
