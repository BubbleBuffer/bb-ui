// The islands of a written page: what each reads from above it, what the page
// puts on its element, and that it looks the same built alone.
import 'dart:async';

import 'env.dart';
import 'events_vm.dart';
import 'framework.dart';
import 'island.dart';
import 'layout_builder.dart';
import 'node.dart';
import 'passes.dart';
import 'widgets.dart';

/// One island in the page. What is below its Builder is its own.
class Probe extends Owner {
  Probe(this.island, this.index);
  final Island island;
  final int index;

  /// What it took from widgets above it, and in words for those that have any.
  final taken = <Type, Object>{};
  final words = <Type, Set<String>>{};

  /// How it looked in the page, by device.
  final seen = <String, Set<String>>{};

  @override
  String get mark => 'i$index';

  @override
  void read(Element from) {
    if (identical(from.owner, this)) return;
    final value = from.provided!;
    final type = value.runtimeType;
    taken[type] = value;
    for (final scope in scopes.values) {
      if (scope.type == type) (words[type] ??= {}).add(scope.encode(value));
    }
  }

  @override
  void found(Element above) {
    if (identical(above.owner, this)) return;
    throw UnsupportedError(
      'the island "${island.name}" looks for ${above.widget.runtimeType} above it, which the browser does not have: '
      'give what it needs as an inherited widget with a webEncode and a webDecode',
    );
  }
}

/// What the page had on an island's element before the boxes around it added
/// theirs, which the browser keeps as it is.
class IslandMark {
  IslandMark(this.probe, VNode node)
    : css = {...node.css},
      attrs = {...node.attrs};
  final Probe probe;
  final Css css;
  final Map<String, String> attrs;
}

String _device() =>
    '${currentEnv.dark}/${currentEnv.touch}/${currentEnv.window.width}';

/// The islands a page's passes come across.
class Probes {
  final _of = Expando<Probe>();
  final all = <Probe>[];

  VNode Function(VNode node)? enter(Element element, Widget widget) {
    if (widget is! Builder) return null;
    final island = islands[widget.builder];
    if (island == null) return null;
    var probe = _of[element];
    if (element.owner != null && !identical(element.owner, probe)) return null;
    if (probe == null) {
      probe = _of[element] = Probe(island, all.length);
      all.add(probe);
      element.owner = probe;
    }
    final here = probe;
    return (node) {
      settle(node);
      if (!probingWidths) {
        final text = StringBuffer();
        signature(node, text);
        (here.seen[_device()] ??= {}).add(text.toString());
      }
      return node..island = IslandMark(here, node);
    };
  }
}

/// Marks the islands of the finished [tree] for the browser, after checking
/// that each can be built there: that what it reads from above is either in its
/// frame or has words, and that alone it looks as it does in the page.
/// Returns the names of those in the page.
Set<String> markIslands(VNode tree, List<Env> devices) {
  final names = <String>{};
  void walk(VNode node, bool window) {
    var below = window;
    if (window && node.css['display'] != 'contents') {
      below =
          node.children.length == 1 &&
          !node.css.containsKey('background-color') &&
          !node.css.containsKey('justify-content');
    }
    if (node.island case final IslandMark mark) {
      names.add(mark.probe.island.name);
      _mark(node, mark, devices, window);
      return;
    }
    if (node.on?.isNotEmpty ?? false) {
      if (!(node.tag == 'a' &&
          (node.attrs['href']?.startsWith('#') ?? false))) {
        throw UnsupportedError(
          '<${node.tag}> of ${node.from} listens for ${node.on!.keys.join(', ')} outside every island, '
          'where no script runs',
        );
      }
    }
    for (final child in node.children) {
      walk(child, below && node.children.length == 1);
    }
  }

  walk(tree, true);
  return names;
}

void _mark(VNode node, IslandMark mark, List<Env> devices, bool window) {
  final probe = mark.probe, island = probe.island;
  final given = <(Scope, String)>[];
  List<Widget Function(Widget)> wraps() => [
    for (final (scope, words) in given) (child) => scope.decode(words, child),
  ];

  // The island alone, in its frame, on each device: the node of its Builder,
  // which is what the page had too. One tree for the devices, the light one
  // first, as the page is built.
  final alone = Probe(island, probe.index);
  final root = Element(const _Alone(), null)..owner = alone;
  Element? inner;
  VNode build(Env env) {
    currentEnv = env;
    layingOut = identical(env, devices.first);
    VNode? own;
    final before = entering;
    entering = (element, widget) =>
        widget is Builder && identical(widget.builder, island.build)
        ? (node) {
            inner = element;
            return own = node;
          }
        : null;
    currentPass++;
    root.child(island.alone(wraps()));
    entering = before;
    settle(own!);
    return own!;
  }

  // One that sets a timer or asks for frames as it is first built moves by
  // itself, so the browser takes it over as soon as it is in view.
  var moves = false;
  final frames = framesAsked;
  runZoned(
    () => build(devices.first),
    zoneSpecification: ZoneSpecification(
      createTimer: (self, parent, zone, duration, run) {
        moves = true;
        return parent.createTimer(zone, duration, run);
      },
      createPeriodicTimer: (self, parent, zone, period, run) {
        moves = true;
        return parent.createPeriodicTimer(zone, period, run);
      },
    ),
  );
  moves = moves || framesAsked != frames;
  for (final type in probe.taken.keys) {
    if (inner!.inherited.containsKey(type)) continue;
    final scope = scopes.values.where((s) => s.type == type).firstOrNull;
    if (scope == null) {
      throw UnsupportedError(
        'the island "${island.name}" reads $type from above it, which its frame does not give: '
        'write webEncode$type and webDecode$type beside its web part',
      );
    }
    final words = probe.words[type]!;
    if (words.length != 1) {
      throw UnsupportedError(
        'the island "${island.name}" reads more than one $type from above: ${words.join(' and ')}',
      );
    }
    given.add((scope, words.single));
  }
  for (final env in devices) {
    currentEnv = env;
    final expected = probe.seen[_device()];
    if (expected == null) continue;
    final text = StringBuffer();
    signature(build(env), text);
    if (!expected.contains(text.toString())) {
      throw UnsupportedError(
        'the island "${island.name}" built alone differs from the page (dark ${env.dark}, touch ${env.touch}, '
        '${env.window.width} wide): something above it that its frame does not give changes it',
      );
    }
  }
  currentPass++;
  root.sweep(currentPass);
  currentEnv = devices.first;
  layingOut = false;

  final css = {
    for (final MapEntry(:key, :value) in node.css.entries)
      if (mark.css[key] != value) key: value,
  };
  final keep = [
    for (final MapEntry(:key, :value) in node.attrs.entries)
      if (mark.attrs[key] != value) key,
  ];
  node.attrs.addAll({
    'data-island': island.name,
    'data-island-at': '${probe.index}',
    if (css.isNotEmpty)
      'data-island-css': css.entries
          .map((e) => '${e.key}:${e.value}')
          .join(';'),
    if (keep.isNotEmpty) 'data-island-keep': keep.join(' '),
    if (window) 'data-island-window': '',
    if (moves) 'data-island-moves': '',
    for (final (scope, words) in given)
      'data-scope-${scope.name.toLowerCase()}': words,
  });
}

class _Alone extends Widget {
  const _Alone();
}
