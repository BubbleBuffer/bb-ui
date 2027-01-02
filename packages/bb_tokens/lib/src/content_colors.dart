// The nine colours a person can give words or a block in what they write, for
// text and for a wash behind it, in light and dark.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// A colour of written content: on text, or behind it.
enum ContentColor {
  gray,
  brown,
  orange,
  yellow,
  green,
  blue,
  purple,
  pink,
  red,
}

const _text = [
  Color(0xFF7D7A75),
  Color(0xFF9F765A),
  Color(0xFFD27B2D),
  Color(0xFFCB9434),
  Color(0xFF50946E),
  Color(0xFF387DC9),
  Color(0xFF9A6BB4),
  Color(0xFFC14C8A),
  Color(0xFFCF5148),
];

final _lightFills = [
  Color.fromRGBO(42, 28, 0, .07),
  Color.fromRGBO(139, 46, 0, .086),
  Color.fromRGBO(224, 101, 1, .13),
  Color.fromRGBO(211, 168, 0, .137),
  Color.fromRGBO(0, 100, 45, .09),
  Color.fromRGBO(0, 124, 215, .094),
  Color.fromRGBO(102, 0, 178, .08),
  Color.fromRGBO(197, 0, 93, .086),
  Color.fromRGBO(223, 22, 0, .094),
];

final _darkFills = [
  Color.fromRGBO(255, 255, 235, .1),
  Color.fromRGBO(255, 177, 129, .192),
  Color.fromRGBO(255, 147, 75, .28),
  Color.fromRGBO(255, 205, 75, .24),
  Color.fromRGBO(108, 255, 172, .157),
  Color.fromRGBO(67, 155, 255, .24),
  Color.fromRGBO(200, 125, 255, .2),
  Color.fromRGBO(255, 103, 177, .23),
  Color.fromRGBO(255, 104, 92, .24),
];

const _lightCallouts = [
  Color(0xFFF0EFED),
  Color(0xFFF5EDE9),
  Color(0xFFFBEBDE),
  Color(0xFFF9F3DC),
  Color(0xFFE8F1EC),
  Color(0xFFE5F2FC),
  Color(0xFFF3EBF9),
  Color(0xFFFAE9F1),
  Color(0xFFFCE9E7),
];

const _darkCallouts = [
  Color(0xFF383836),
  Color(0xFF45362D),
  Color(0xFF53361F),
  Color(0xFF504425),
  Color(0xFF263D30),
  Color(0xFF233850),
  Color(0xFF3C2D47),
  Color(0xFF4E2B3C),
  Color(0xFF502C29),
];

/// How readable words have to be, and in how many steps a colour goes towards
/// the ink until they are.
const _readable = 4.5, _steps = 64;

final _inks = Expando<Map<ContentColor, Color>>();

extension ContentColors on AppColors {
  /// [color] behind words: a wash over what is there.
  Color contentFill(ContentColor color) =>
      (dark ? _darkFills : _lightFills)[color.index];

  /// The surface of a callout of [color].
  Color contentCallout(ContentColor color) =>
      (dark ? _darkCallouts : _lightCallouts)[color.index];

  /// [color] for words: as it is where it reads at 4.5:1 on every surface
  /// written content stands on, otherwise as far towards [textPrimary] as that
  /// takes.
  Color contentText(ContentColor color) =>
      (_inks[this] ??= {})[color] ??= _readableText(this, _text[color.index]);
}

Color _readableText(AppColors c, Color color) {
  final surfaces = [
    c.bgPrimary,
    c.bgSecondary,
    c.desk,
    Color.alphaBlend(c.attnBg, c.bgPrimary),
    Color.alphaBlend(c.bgSelectedBlock, c.bgPrimary),
    for (final other in ContentColor.values) ...[
      c.contentCallout(other),
      Color.alphaBlend(c.contentFill(other), c.bgPrimary),
    ],
  ];
  final lights = [for (final s in surfaces) s.computeLuminance()];
  bool reads(Color ink) {
    final own = ink.computeLuminance();
    return lights.every(
      (light) =>
          (math.max(own, light) + .05) / (math.min(own, light) + .05) >=
          _readable,
    );
  }

  for (var step = 0; step <= _steps; step++) {
    final candidate = Color.lerp(color, c.textPrimary, step / _steps)!;
    if (reads(candidate)) return candidate;
  }
  return c.textPrimary;
}
