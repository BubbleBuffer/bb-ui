// A gap on the web takes its extent along whichever way the flex box runs.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import 'layout.dart';

/// A column that is a grid reads it from `--gap`.
Widget webGap(BuildContext context, Gap gap) => Dom(
  attrs: const {'data-gap': ''},
  css: {'flex': '0 0 var(--gap)', '--gap': px(gap.extent)},
);

/// A browser presses what a box shows past its edges as it is. What sticks out
/// above is read before what it sits on, as in Flutter, and stays on top.
Widget webOverhang(BuildContext context, Overhang overhang) {
  final stack = overhang.child! as Stack;
  // A Positioned may come wrapped: an animation or a scope around it.
  bool above(Widget child) => switch (child) {
    Positioned() => (child.top ?? 0) < 0,
    SingleChildRenderObjectWidget(:final child?) => above(child),
    ProxyWidget(:final child) => above(child),
    _ => false,
  };
  return Stack(
    alignment: stack.alignment,
    fit: stack.fit,
    clipBehavior: stack.clipBehavior,
    children: [
      for (final child in stack.children)
        if (above(child)) Merge(css: const {'z-index': '1'}, child: child),
      for (final child in stack.children)
        if (!above(child)) child,
    ],
  );
}
