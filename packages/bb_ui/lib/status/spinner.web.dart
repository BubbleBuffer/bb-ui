// Spinner on the web: the same arc as an SVG, turned by CSS.
import 'dart:math' as math;

import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'spinner.dart';

/// The arc's sweep in half turns, as the painter's.
const _sweep = 1.4;

Widget webSpinner(BuildContext context, Spinner spinner) {
  final size = spinner.size.px, middle = size / 2, r = middle - Stroke.bold;
  String at(double angle) =>
      '${cssNum(middle + r * math.cos(angle))} ${cssNum(middle + r * math.sin(angle))}';
  return Dom(
    tag: 'svg',
    attrs: {
      'viewBox': '0 0 ${cssNum(size)} ${cssNum(size)}',
      'role': 'progressbar',
      'data-spin': '',
    },
    css: {
      'width': px(size),
      'height': px(size),
      'color': (spinner.color ?? context.colors.iconSecondary).css,
      '--spin': '${Motion.spin.inMilliseconds}ms',
    },
    children: [
      Dom(
        tag: 'path',
        attrs: {
          'd':
              'M ${at(0)} A ${cssNum(r)} ${cssNum(r)} 0 1 1 ${at(math.pi * _sweep)}',
          'stroke-width': cssNum(Stroke.bold),
        },
        css: const {
          'fill': 'none',
          'stroke': 'currentColor',
          'stroke-linecap': 'round',
        },
      ),
    ],
  );
}
