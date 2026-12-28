// The colours of code, taken from the kit's palette, and the sizes only the
// code widgets have.

import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../tokens.dart';
import 'code_language.dart';

/// The colour of each [CodeToken] on one background, light or dark. Every one
/// reads on it with a contrast of at least [contrast].
class CodeColors {
  CodeColors._(this.background, this._colors);

  /// The colours on [background], by default the surface code stands on.
  factory CodeColors.of(AppColors colors, {Color? background}) {
    final behind = background == null
        ? colors.bgSecondary
        : Color.alphaBlend(background, colors.bgSecondary);
    final key = (colors, behind);
    // A dark theme may have a light tint.
    final ink = ratio(colors.textPrimary, behind) >= contrast
        ? colors.textPrimary
        : colors.bgPrimary;
    return _made[key] ??= CodeColors._(behind, [
      for (final token in CodeToken.values)
        _readable(_hue(token, colors), behind, ink),
    ]);
  }

  static final _made = <(AppColors, Color), CodeColors>{};

  /// The least contrast of a colour with its background.
  static const contrast = 4.5;

  final Color background;
  final List<Color> _colors;

  Color operator [](CodeToken token) => _colors[token.index];

  static Color _hue(CodeToken token, AppColors c) {
    final p = c.palette;
    final blue = c.dark ? p.spaceSky : p.selectedIcon;
    final sky = Color.lerp(blue, p.focus, c.dark ? .55 : .2)!;
    return switch (token) {
      CodeToken.plain => c.textPrimary,
      CodeToken.keyword || CodeToken.tag => c.accentInk,
      CodeToken.heading => c.accentInk,
      CodeToken.string => p.constructiveInk,
      CodeToken.comment => c.textTertiary,
      CodeToken.number => c.dark ? p.attentionInk : p.dangerInk,
      CodeToken.type => Color.lerp(p.dangerInk, sky, .45)!,
      CodeToken.function || CodeToken.property || CodeToken.link => sky,
      CodeToken.meta => c.textSecondary,
    };
  }

  /// [color], moved towards [ink] until it reads on [behind].
  static Color _readable(Color color, Color behind, Color ink) {
    var mixed = Color.alphaBlend(color, behind);
    for (var step = 1; step <= _steps; step++) {
      if (ratio(mixed, behind) >= contrast) break;
      mixed = Color.lerp(color, ink, step / _steps)!;
    }
    return mixed;
  }

  static const _steps = 20;

  /// The contrast of two opaque colours, from 1 to 21.
  static double ratio(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return (math.max(x, y) + .05) / (math.min(x, y) + .05);
  }
}

/// The style of code: every character as it was typed, so without ligatures.
TextStyle codeStyle(TypeSpec spec, Color color) =>
    ts(spec, color, mono: true).copyWith(
      fontFeatures: const [
        FontFeature.disable('calt'),
        FontFeature.disable('liga'),
      ],
    );

/// [codeStyle] for rows with a height in whole pixels, and that height. Rows on
/// fractions leave hairlines between their fills.
(TextStyle, double) codeRowStyle(
  TypeSpec spec,
  Color color,
  TextScaler scaler,
) {
  final size = scaler.scale(spec.size);
  final row = (size * spec.line / spec.size).roundToDouble();
  return (codeStyle(spec, color).copyWith(height: row / size), row);
}

/// Sizes only the code widgets have.
abstract final class CodeSizes {
  /// The least number of digits the gutter has room for, so that it does not
  /// jump while a short text grows.
  static const int gutterDigits = 3;

  /// The bar of a marked line, at the gutter's edge.
  static const double markBar = Stroke.seam;

  /// How strong a marked line is tinted.
  static const double markTint = .45;

  /// How strong the other places a search found are tinted.
  static const double foundTint = .55;

  /// A place no more than this many rows out of view moves the code by as much;
  /// one further off comes to the middle.
  static const int stepRows = 3;

  /// The least number of characters in a wrapped row.
  static const int columns = 12;

  /// How long reading ahead for the colours may take at a time.
  static const slice = Duration(milliseconds: 4);

  /// How often the text moves on while a selection is dragged past its edge.
  static const drag = Duration(milliseconds: 50);
}
