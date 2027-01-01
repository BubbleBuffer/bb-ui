// An icon as an inline SVG of the same strokes. It does not move when pressed.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'bubble_icons.dart';
import 'icons.dart';

// Icons do not move on the web.
// Not on the web, Icon20: playOn
Widget webIcon20(BuildContext context, Icon20 icon) {
  final size = icon.size.px;
  final (:regular, :small) = icon.icon.drawing;
  final bean = icon.mono ? null : beanColor(context.colors, icon.color);
  return Dom(
    tag: 'svg',
    attrs: {
      'viewBox': '0 0 24 24',
      'data-icon': icon.icon.name,
      'aria-hidden': 'true',
    },
    css: {
      'width': px(size),
      'height': px(size),
      'color': icon.color.css,
      'stroke-linecap': 'round',
      'stroke-linejoin': 'round',
    },
    children: [
      for (final (width, d, bean: isBean)
          in isSmallIcon(size) ? small : regular)
        Dom(
          tag: 'path',
          attrs: {
            'd': icon.filled && width > 0 ? '${d}Z' : d,
            'stroke-width': cssNum(width),
          },
          css: {
            'stroke': width > 0
                ? (isBean ? bean?.css ?? 'currentColor' : 'currentColor')
                : 'none',
            'fill': icon.filled || width == 0
                ? (isBean ? bean?.css ?? 'currentColor' : 'currentColor')
                : 'none',
          },
        ),
    ],
  );
}
