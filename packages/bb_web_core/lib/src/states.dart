import 'framework.dart';
import 'node.dart';
import 'passes.dart';

/// A control built once for each of its states. [rest] is the page's element;
/// what the others differ in becomes CSS for their selector, such as `:hover`,
/// so a pointer that moves runs no Dart.
class States extends NodeWidget {
  const States({super.key, required this.rest, required this.states});
  final Widget Function() rest;
  final Map<String, Widget Function()> states;

  @override
  VNode render(Element element) {
    VNode built(Widget Function() widget) {
      final node = element.child(widget());
      settle(node);
      return node;
    }

    // The page has the rules of the other states until this is built again.
    if (adopting) return element.child(rest())..control = true;

    // In the browser the other states wait until a pointer or the focus comes
    // to the control. Building all four on every change is most of its cost.
    if (retained && !element.allStates) {
      return element.child(rest())
        ..control = true
        ..stateless = element;
    }
    // A control in another is built once for each of the other's states, each
    // time with all of its own: at rest the last time, a pointer still on it
    // would have the whole of both built again, over and over.
    if (forced == 0) element.allStates = false;

    final VNode base;
    final others = <String, VNode>{};
    if (!retained) {
      base = built(rest);
      states.forEach((selector, widget) => others[selector] = built(widget));
    } else {
      // All afresh, and the rest last, so that the elements below are its own.
      forced++;
      states.forEach((selector, widget) => others[selector] = built(widget));
      base = built(rest);
      forced--;
    }
    base.control = true;
    others.forEach((selector, other) => fold(base, other, selector));
    return base;
  }
}
