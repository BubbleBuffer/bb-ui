// One frame of the written page: the tree for each kind of device, merged
// into one.
import 'env.dart';
import 'framework.dart';
import 'island_page.dart';
import 'layout_builder.dart';
import 'node.dart';
import 'passes.dart';
import 'ui.dart';
import 'widgets.dart';

const _media = {
  '@media (prefers-color-scheme:dark)': Env(dark: true),
  '@media (pointer:coarse)': Env(touch: true),
};
const _narrow = Env(window: Size(390, 800));

/// The devices a page is built for.
const devices = [Env(), Env(dark: true), Env(touch: true), _narrow];

/// A compact window, for code that asks how wide the window is.
const _compact = '@media (max-width:599.98px)';

class _Root extends Widget {
  const _Root();
}

class Page {
  /// A [whole] page is taken over by one script, so it may hold other elements
  /// at other widths anywhere; else only inside an island.
  Page(this.build, {this.whole = false}) {
    layoutBox = renderLayout;
    wholePage = whole;
    entering = whole ? null : probes.enter;
  }
  final bool whole;
  final probes = Probes();
  final Widget Function() build;
  final _root = Element(const _Root(), null);

  /// The tree of a light device with a pointer, with every device's styles.
  VNode frame() {
    currentPass++;
    VNode pass(Env env, {bool widths = false}) {
      currentEnv = env;
      layingOut = widths;
      final node = _root.child(build());
      settle(node);
      return node;
    }

    // Whether the code asked how large the window is.
    var windowed = false;
    final told = onWindowRead;
    onWindowRead = () {
      windowed = true;
      told?.call();
    };
    final base = pass(const Env(), widths: true);
    onWindowRead = told;
    for (final MapEntry(key: query, value: env) in _media.entries) {
      merge(base, pass(env), mediaLayer, query);
    }
    // A narrow window may also hold other elements; a script builds those.
    // Code that never asked would build the same again.
    if (windowed) {
      merge(
        base,
        pass(_narrow),
        mediaLayer,
        _compact,
        partial: true,
        inside: whole,
      );
    }
    // The window is a tight box: the first box in it fills it, and so do the
    // only children under it, down to the first one that paints.
    for (VNode? box = base; box != null;) {
      final only = box.children.length == 1 ? box.children.first : null;
      if (box.css['display'] != 'contents') {
        box.css['flex-grow'] = '1';
        if (box.css.containsKey('background-color') ||
            box.css.containsKey('justify-content'))
          break;
      }
      box = only;
    }
    currentEnv = const Env();
    _root.sweep(currentPass);
    return base;
  }
}
