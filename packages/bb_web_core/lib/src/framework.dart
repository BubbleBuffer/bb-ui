// Widgets, elements and state. There is no layout or painting: building yields
// HTML nodes. Two modes share it. Where the page is written, every pass walks
// the whole tree from the root and elements only keep State alive between
// passes. In the browser the elements are [retained]: each keeps the node it
// last yielded, and only those that changed are built again.
import 'gestures.dart' show RenderBox, RenderObject;
import 'foundation.dart';
import 'node.dart';
import 'states.dart';
import 'ui.dart';

/// Whether the elements keep what they yielded, as in the browser.
bool retained = false;

/// The page is being taken over: what is built now stands there already.
bool adopting = false;

/// What a part of the tree belongs to: an island of the page, with a frame of
/// its own in the browser, or the written page's record of one.
abstract class Owner {
  /// An element below is to be built again.
  void dirtied(Element element) {}

  /// Told before what an inherited widget gives changes, while the old is read.
  void beforeNotify() {}

  /// Told what an element below took from the one that gives it.
  void read(Element from) {}

  /// Told of a widget or state an element below found above it.
  void found(Element above) {}

  /// A name no other island gives, the same where the page is written and in
  /// the browser.
  String name(String kind) => '$mark$kind${_named++}';
  String get mark => '';
  int _named = 0;
}

var _unowned = 0;

/// A name for an element's id that no other part of the page gives.
String nameIn(BuildContext context, String kind) =>
    (context as Element).owner?.name(kind) ?? '$kind${_unowned++}';

/// Asked, where the page is written, before [element] builds [widget]. For the
/// start of an island it gives what takes the built node.
VNode Function(VNode node)? Function(Element element, Widget widget)? entering;

/// Above zero, identical widgets are built again too.
int forced = 0;

/// The element whose build is running.
Element? building;

abstract class Key {
  const factory Key(String value) = ValueKey<String>;
  const Key.empty();
}

class LocalKey extends Key {
  const LocalKey() : super.empty();
}

class ValueKey<T> extends LocalKey {
  const ValueKey(this.value);
  final T value;
  @override
  bool operator ==(Object other) =>
      other is ValueKey &&
      other.runtimeType == runtimeType &&
      other.value == value;
  @override
  int get hashCode => runtimeType.hashCode ^ value.hashCode;
}

class ObjectKey extends LocalKey {
  const ObjectKey(this.value);
  final Object? value;
  @override
  bool operator ==(Object other) =>
      other is ObjectKey && identical(other.value, value);
  @override
  int get hashCode => identityHashCode(value);
}

class UniqueKey extends LocalKey {}

class GlobalKey<T extends State> extends Key {
  GlobalKey({String? debugLabel}) : super.empty();
  Element? _element;
  BuildContext? get currentContext => _element;
  T? get currentState => _element?.state as T?;
}

abstract class Widget {
  const Widget({this.key});
  final Key? key;
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {}

  /// Whether this yields what [old], a widget of the same type and key, did, so
  /// that what was built from it stays. The rule: only plain values are
  /// compared (numbers, strings, enums, colours, styles, insets). A handler is
  /// no look, as events ask the element's current widget. Never true for a
  /// widget with a field whose content can change while the object stays (a
  /// controller, a list, a model) or with a builder: those are built again.
  bool looksAs(Widget old) => false;

  /// Whether [child], put where [old] stood, would yield what [old] did.
  static bool looksTheSame(Widget? child, Widget? old) =>
      identical(child, old) ||
      child != null &&
          old != null &&
          child.runtimeType == old.runtimeType &&
          child.key == old.key &&
          child.looksAs(old);
}

abstract class StatelessWidget extends Widget {
  const StatelessWidget({super.key});
  Widget build(BuildContext context);
}

abstract class StatefulWidget extends Widget {
  const StatefulWidget({super.key});
  State createState();
}

abstract class State<T extends StatefulWidget> {
  late T _widget;
  Element? _element;
  T get widget => _widget;
  BuildContext get context => _element!;
  bool get mounted => _element != null;

  void initState() {}
  void didChangeDependencies() {}
  void didUpdateWidget(covariant T oldWidget) {}
  void deactivate() {}
  void dispose() {}
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {}

  void setState(VoidCallback change) {
    change();
    if (retained) _element?.markDirty();
  }

  Widget build(BuildContext context);
}

/// Where an island begins under its frame in the browser: the node [child]
/// yields is the island's element, what is above it the page has already.
class IslandRoot extends Widget {
  const IslandRoot(this.child);
  final Widget child;
}

abstract class ProxyWidget extends Widget {
  const ProxyWidget({super.key, required this.child});
  final Widget child;
}

abstract class InheritedWidget extends ProxyWidget {
  const InheritedWidget({super.key, required super.child});
  bool updateShouldNotify(covariant InheritedWidget oldWidget);
}

abstract class InheritedNotifier<T extends Listenable> extends InheritedWidget {
  const InheritedNotifier({super.key, this.notifier, required super.child});
  final T? notifier;
  @override
  bool updateShouldNotify(InheritedNotifier<T> oldWidget) =>
      oldWidget.notifier != notifier;
}

/// A widget the stand-in turns into a node itself.
abstract class NodeWidget extends Widget {
  const NodeWidget({super.key});
  VNode render(Element element);
}

abstract class BuildContext {
  Widget get widget;
  bool get mounted;
  T? dependOnInheritedWidgetOfExactType<T extends InheritedWidget>();
  T? getInheritedWidgetOfExactType<T extends InheritedWidget>();
  T? findAncestorWidgetOfExactType<T extends Widget>();
  T? findAncestorStateOfType<T extends State>();
  RenderObject? findRenderObject();
  Size? get size;
  void visitChildElements(void Function(Element element) visitor);
  void visitAncestorElements(bool Function(Element element) visitor);
}

typedef Part = Widget Function(BuildContext context, Widget widget);

final _partList = <(bool Function(Object), Function)>[];
final _partCache = <Type, Function?>{};
final _registered = <Type>{};

/// Each island's script registers what it needs, and some need the same.
void _register(Type type, bool Function(Object) test, Function build) {
  if (!_registered.add(type)) return;
  _partList.add((test, build));
  _partCache.clear();
}

/// A web part takes the place of [T]'s own build.
void part<T extends Widget>(
  Widget Function(BuildContext context, T widget) build,
) {
  _register(
    T,
    (o) => o is T,
    (BuildContext context, Object widget) => build(context, widget as T),
  );
}

/// A web part that draws the decoration [T] around a child.
void decorationPart<T extends Object>(
  Widget Function(BuildContext context, T decoration, Widget? child) build,
) {
  _register(
    T,
    (o) => o is T,
    (BuildContext context, Object decoration, Widget? child) =>
        build(context, decoration as T, child),
  );
}

/// An inherited widget an island may read from above it: written into the page
/// as words, and built from them in the browser.
class Scope {
  Scope(this.name, this.type, this.encode, this.decode);
  final String name;
  final Type type;
  final String Function(InheritedWidget scope) encode;
  final Widget Function(String words, Widget child) decode;
}

final scopes = <String, Scope>{};

void scope<T extends InheritedWidget>(
  String name,
  String Function(T scope) encode,
  Widget Function(String words, Widget child) decode,
) {
  scopes[name] = Scope(name, T, (s) => encode(s as T), decode);
}

Function? partFor(Object subject) =>
    _partCache.putIfAbsent(subject.runtimeType, () {
      for (final (test, build) in _partList) {
        if (test(subject)) return build;
      }
      return null;
    });

/// Elements with a [GlobalKey] somewhere below that a build left out: unmounted
/// once the frame is over, unless another place took them first, as in Flutter.
final _leaving = <Element>{};

/// Nodes whose element went to another place in this frame: the page moves what
/// shows them instead of making it anew.
final carried = <VNode>{};

void unmountLeft() {
  for (final element in [..._leaving]) {
    element.unmount();
  }
  _leaving.clear();
}

class Element implements BuildContext {
  Element(this._widget, this.parent)
    : depth = parent == null ? 0 : parent.depth + 1,
      owner = parent?.owner {
    inherited = parent?.inherited ?? const {};
  }

  Owner? owner;

  Widget _widget;
  Element? parent;
  int depth;

  /// The node this showed before it was moved, until it is built in its place.
  VNode? _from;
  State? state;

  /// The element that gives each inherited widget to this one.
  late Map<Type, Element> inherited;

  /// What this element gives to the ones below, who asked, and what it asked.
  InheritedWidget? provided;
  Set<Element>? _dependents, _dependencies;
  Listenable? _heard;

  /// The child at each place. A keyed one is found by its key wherever it
  /// stands, and one whose place another type or key has taken
  /// stands aside, so a build that yields another shape does not lose the
  /// state of this one before it is over.
  final _placed = <Element?>[];
  Map<(Type, Key), Element>? _keyed;
  List<Element>? _aside;
  int _place = 0;

  /// The web part that builds this element's widget, asked for once.
  Function? _part;
  bool _asked = false;

  /// The pass, or the parent's build, that last reached this element.
  int pass = -1;
  int _stamp = 0;
  static int _builds = 0;

  // Retained elements only.

  /// What this element last yielded.
  VNode? node;

  /// A control here builds all of its states the next time, not only its rest.
  bool allStates = false;
  bool dirty = false;
  bool unmounted = false;
  bool _newValues = false;

  /// The widget a [Later] here has not built yet; a box not yet measured.
  Widget? waiting;

  /// A LayoutBuilder here: the width it is built for, where its outcome
  /// changes, and the name of the width query that says the same.
  double? width;
  List<int>? limits;
  String? query;

  /// A LayoutBuilder here whose written box nobody has asked the width of:
  /// asking measures it, and from then on it is followed.
  double Function()? measure;

  /// This element or one below looked something up the tree, and nothing tells
  /// it that what it found has changed: it is built again with its parent even
  /// where its widget stayed.
  bool looked = false;

  static void _looked() {
    for (var e = building; e != null && !e.looked; e = e.parent) {
      e.looked = true;
    }
  }

  @override
  Widget get widget => _widget;
  @override
  bool get mounted => !unmounted;

  @override
  T? dependOnInheritedWidgetOfExactType<T extends InheritedWidget>() {
    final from = inherited[T];
    return from == null ? null : _dependOn<T>(from);
  }

  /// The nearest [T] above that is [wanted], behind any others of its type.
  /// Only that one is depended on.
  T? dependOnWhere<T extends InheritedWidget>(bool Function(T widget) wanted) {
    for (
      var from = inherited[T];
      from != null;
      from = from.parent?.inherited[T]
    ) {
      if (wanted(from.provided as T)) return _dependOn<T>(from);
    }
    return null;
  }

  T? _dependOn<T extends InheritedWidget>(Element from) {
    if (retained && !identical(from, this)) {
      (from._dependents ??= {}).add(this);
      (_dependencies ??= {}).add(from);
    }
    owner?.read(from);
    return from.provided as T?;
  }

  @override
  T? getInheritedWidgetOfExactType<T extends InheritedWidget>() {
    final from = inherited[T];
    if (from != null) owner?.read(from);
    _looked();
    return from?.provided as T?;
  }

  /// Gives [value] to this element and those below.
  void provide(InheritedWidget value) {
    inherited = {...inherited, value.runtimeType: this};
    final old = provided;
    if (retained) {
      final notifier = value is InheritedNotifier ? value.notifier : null;
      if (!identical(notifier, _heard)) {
        _heard?.removeListener(_notify);
        (_heard = notifier)?.addListener(_notify);
      }
      if (old != null &&
          !identical(old, value) &&
          value.updateShouldNotify(old)) {
        // What has not been taken over yet must see the old value first.
        owner?.beforeNotify();
        provided = value;
        _notify();
        return;
      }
    }
    provided = value;
  }

  void _notify() {
    for (final dependent in [...?_dependents]) {
      dependent.dependenciesChanged();
    }
  }

  /// Something it asked for is different: a State is told before it builds.
  void dependenciesChanged() {
    _newValues = true;
    markDirty();
  }

  /// Has this element built again with the next frame. Inside a control it is
  /// the whole control, whose states are compared with each other.
  void markDirty() {
    if (unmounted) return;
    var target = this;
    for (Element? e = this; e != null; e = e.parent) {
      if (e._widget is States) target = e;
    }
    target.dirty = true;
    target.owner?.dirtied(target);
  }

  @override
  T? findAncestorWidgetOfExactType<T extends Widget>() {
    _looked();
    for (var e = parent; e != null; e = e.parent) {
      if (e.widget is T) {
        owner?.found(e);
        return e.widget as T;
      }
    }
    return null;
  }

  @override
  RenderObject? findRenderObject() {
    _looked();
    return RenderBox(this);
  }

  @override
  Size? get size => RenderBox(this).size;

  @override
  T? findAncestorStateOfType<T extends State>() {
    _looked();
    for (var e = parent; e != null; e = e.parent) {
      if (e.state is T) {
        owner?.found(e);
        return e.state as T;
      }
    }
    return null;
  }

  @override
  void visitChildElements(void Function(Element element) visitor) {
    _looked();
    _children(visitor);
  }

  void _children(void Function(Element element) visitor) {
    for (final element in _placed) {
      if (element != null) visitor(element);
    }
    _keyed?.values.forEach(visitor);
    _aside?.forEach(visitor);
  }

  bool _is(Widget child) =>
      _widget.runtimeType == child.runtimeType && _widget.key == child.key;

  /// The element for [child] at place [slot], new if there is none.
  Element _at(Widget child, int slot) {
    final key = child.key;
    if (key != null)
      return (_keyed ??= {})[(child.runtimeType, key)] ??=
          (key is GlobalKey ? _take(key, child) : null) ?? Element(child, this);
    while (_placed.length <= slot) {
      _placed.add(null);
    }
    final here = _placed[slot];
    if (here != null && here._is(child)) return here;
    if (_aside case final aside?) {
      for (final element in aside) {
        if (element._place == slot && element._is(child)) return element;
      }
    }
    if (here != null) (_aside ??= []).add(here);
    return _placed[slot] = Element(child, this).._place = slot;
  }

  /// The element that has [key] somewhere else, moved here with its state.
  Element? _take(GlobalKey key, Widget child) {
    final found = key._element;
    if (!retained ||
        found == null ||
        found.unmounted ||
        found.owner != owner ||
        found._widget.runtimeType != child.runtimeType)
      return null;
    for (Element? e = this; e != null; e = e.parent) {
      if (identical(e, found)) return null;
    }
    if (!_leaving.remove(found)) found.parent?._forget(found);
    found
      ..parent = this
      .._moved();
    if (found.node case final was?) {
      carried.add(was..carried = true);
      found._from = was;
    }
    return found;
  }

  void _forget(Element child) {
    for (var i = 0; i < _placed.length; i++) {
      if (identical(_placed[i], child)) _placed[i] = null;
    }
    _keyed?.removeWhere((_, e) => identical(e, child));
    _aside?.remove(child);
  }

  /// Everything below is built again where it now stands: what it inherits, and
  /// asked for, may be another.
  void _moved() {
    depth = parent!.depth + 1;
    inherited = parent!.inherited;
    dirty = true;
    if (_dependencies case final from?) {
      for (final element in from) {
        element._dependents?.remove(this);
      }
      _dependencies = null;
      _newValues = true;
    }
    _children((child) => child._moved());
  }

  bool get _holdsGlobal {
    var found = _widget.key is GlobalKey;
    if (!found) _children((child) => found = found || child._holdsGlobal);
    return found;
  }

  /// Unmounts and forgets each child [keep] is not true of.
  void _drop(bool Function(Element child) keep) {
    bool gone(Element child) {
      if (keep(child)) return false;
      if (retained && child._holdsGlobal) {
        // Cut off, so that nothing it builds reaches what is still shown.
        _leaving.add(child..parent = null);
      } else {
        child.unmount();
      }
      return true;
    }

    for (var i = 0; i < _placed.length; i++) {
      if (_placed[i] case final child? when gone(child)) _placed[i] = null;
    }
    while (_placed.isNotEmpty && _placed.last == null) {
      _placed.removeLast();
    }
    _keyed?.removeWhere((_, child) => gone(child));
    _aside?.removeWhere(gone);
  }

  @override
  void visitAncestorElements(bool Function(Element element) visitor) {
    _looked();
    for (var e = parent; e != null && visitor(e); e = e.parent) {}
  }

  /// The node of [child] at place [slot] under this element.
  VNode child(Widget child, [int slot = 0]) {
    final element = _at(child, slot);
    // Only a new one has no node and has not been built.
    final fresh = element.pass < 0;
    element.inherited = inherited;
    if (!retained) {
      element.pass = currentPass;
    } else {
      element.pass = _stamp;
      // As in Flutter, the same widget yields what it did before, and so does
      // one that looks the same.
      if (!element.dirty && forced == 0 && !element.looked) {
        final was = element._widget;
        if (identical(was, child) || child.looksAs(was)) {
          final last = element.node;
          if (last != null) {
            element._widget = child;
            return last;
          }
        }
      }
    }
    final result = element._render(child, fresh);
    if (element._from case final was?) {
      element._from = null;
      if (!identical(result, was)) carried.add(result..moved = was);
    }
    return result;
  }

  /// [child] at place [slot], or where the browser's slice of time is up, a
  /// place held for it: it is built in a later one, like a [Later].
  VNode due(Widget child, int slot) {
    if (adopting && (overTime?.call() ?? false)) {
      final element = _at(child, slot);
      if (element.node == null) {
        element
          ..inherited = inherited
          ..pass = _stamp
          .._widget = child;
        return element.node = VNode('div')..later = element;
      }
    }
    return this.child(child, slot);
  }

  /// Builds this element again, for the widget it has.
  VNode rebuild() => _render(_widget, false);

  VNode _render(Widget next, bool fresh) {
    if (!retained) return _build(next, fresh);
    final before = building;
    building = this;
    _stamp = ++_builds;
    dirty = false;
    final result = _build(next, fresh);
    building = before;
    final stamp = _stamp;
    _drop((child) => child.pass == stamp);
    return node = result;
  }

  VNode _build(Widget next, bool fresh) {
    final old = _widget;
    _widget = next;
    final key = next.key;
    if (key is GlobalKey) key._element = this;

    if (next is InheritedWidget) provide(next);
    if (entering?.call(this, next) case final leave?)
      return leave(_make(old, next, fresh));
    // Where the page is written, or taken over, an error is the build's own.
    if (!retained || adopting) return _make(old, next, fresh);
    try {
      final result = _make(old, next, fresh);
      _failed = false;
      return result;
    } catch (error, stack) {
      // Said once, until it builds again.
      if (!_failed) print('Exception in build: $error\n$stack');
      _failed = true;
      // As in Flutter, an error box stands for what this one would show, and
      // what was built on the way is dropped.
      _stamp = ++_builds;
      return child(const _ErrorBox());
    }
  }

  var _failed = false;

  VNode _make(Widget old, Widget next, bool fresh) {
    if (!_asked) {
      _asked = true;
      _part = partFor(next);
    }
    if (_part case final part?) return this.child((part as Part)(this, next));

    switch (next) {
      case NodeWidget():
        return next.render(this);
      case StatelessWidget():
        return this.child(next.build(this));
      case StatefulWidget():
        var s = state;
        if (s == null) {
          s = state = next.createState()
            .._element = this
            .._widget = next;
          s.initState();
          s.didChangeDependencies();
        } else {
          if (!identical(old, next)) {
            s._widget = next;
            s.didUpdateWidget(old as StatefulWidget);
          }
          if (_newValues) s.didChangeDependencies();
        }
        _newValues = false;
        return this.child(s.build(this));
      case ProxyWidget():
        return this.child(next.child);
      case IslandRoot():
        return this.child(next.child)..island = true;
      default:
        throw UnsupportedError('Unsupported widget: ${next.runtimeType}');
    }
  }

  /// Drops what the pass [keep] did not reach.
  void sweep(int keep) {
    _drop((child) {
      if (child.pass < keep) return false;
      child.sweep(keep);
      return true;
    });
  }

  void unmount() {
    _children((child) => child.unmount());
    unmounted = true;
    _heard?.removeListener(_notify);
    for (final from in [...?_dependencies]) {
      from._dependents?.remove(this);
    }
    final s = state;
    if (s != null) {
      s.deactivate();
      s.dispose();
      s._element = null;
    }
    // Another element may have the key by now.
    if (_widget.key case final GlobalKey key when identical(key._element, this))
      key._element = null;
  }
}

/// What stands where a build threw: a grey box, as Flutter's release builds
/// show.
class _ErrorBox extends NodeWidget {
  const _ErrorBox();
  @override
  VNode render(Element element) => VNode(
    'div',
    attrs: {'data-error': ''},
    css: {
      'background-color': 'rgb(192 192 192 / 94%)',
      'align-self': 'stretch',
      'flex': '1 1 auto',
      'min-height': '24px',
    },
  );
}

/// Whether the slice of time the browser builds in is up.
bool Function()? overTime;

/// The number of the pass being built.
int currentPass = 0;

/// Builds [child] when the reader's device has time for it: the browser takes
/// a long list over row by row. Until then the page's element stands as it is.
class Later extends NodeWidget {
  const Later({super.key, required this.child});
  final Widget child;

  @override
  VNode render(Element element) {
    // Put off only while it is the widget the page was written from.
    if (retained &&
        (element.waiting != null
            ? identical(element.waiting, child)
            : adopting && element.node == null)) {
      element.waiting = child;
      return element.node ?? (VNode('div')..later = element);
    }
    element.waiting = null;
    return element.child(child);
  }
}

/// The bases of widgets that draw themselves. Only a web part can show one.
abstract class RenderObjectWidget extends Widget {
  const RenderObjectWidget({super.key});
}

abstract class LeafRenderObjectWidget extends RenderObjectWidget {
  const LeafRenderObjectWidget({super.key});
}

abstract class SingleChildRenderObjectWidget extends RenderObjectWidget {
  const SingleChildRenderObjectWidget({super.key, this.child});
  final Widget? child;
}

abstract class MultiChildRenderObjectWidget extends RenderObjectWidget {
  const MultiChildRenderObjectWidget({super.key, this.children = const []});
  final List<Widget> children;
}
