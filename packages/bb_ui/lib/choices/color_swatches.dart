// Colour swatches, swatch grids, an HSVA + hex colour picker panel, and a
// popover helper anchored to a trigger widget.

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/hover.dart';
import '../menus/tooltip.dart';
import '../tokens.dart';

const _channelMax = 255.0;
const _channelByteMax = 255;
const _hexRadix = 16;
const _hexShort = 3;
const _hexRgb = 6;
const _hexRgba = 8;
const _byteStartG = 2;
const _byteStartB = 4;
const _byteStartA = 6;
const _nibbleScale = 17;
const _hexWidth = 2;
const _opaqueAlpha = 1.0;

final _hexChars = RegExp(r'^[0-9a-fA-F]+$');

/// Parses `#RGB`, `#RRGGBB`, or `#RRGGBBAA` (with or without leading `#`).
/// Returns `null` for invalid input.
Color? parseHexColor(String input) {
  var hex = input.trim();
  if (hex.startsWith('#')) hex = hex.substring(1);
  if (!_hexChars.hasMatch(hex)) return null;

  int r, g, b, a;
  if (hex.length == _hexShort) {
    r = int.parse(hex[0], radix: _hexRadix) * _nibbleScale;
    g = int.parse(hex[1], radix: _hexRadix) * _nibbleScale;
    b = int.parse(hex[2], radix: _hexRadix) * _nibbleScale;
    a = _channelByteMax;
  } else if (hex.length == _hexRgb) {
    r = int.parse(hex.substring(0, _byteStartG), radix: _hexRadix);
    g = int.parse(hex.substring(_byteStartG, _byteStartB), radix: _hexRadix);
    b = int.parse(hex.substring(_byteStartB, _hexRgb), radix: _hexRadix);
    a = _channelByteMax;
  } else if (hex.length == _hexRgba) {
    r = int.parse(hex.substring(0, _byteStartG), radix: _hexRadix);
    g = int.parse(hex.substring(_byteStartG, _byteStartB), radix: _hexRadix);
    b = int.parse(hex.substring(_byteStartB, _byteStartA), radix: _hexRadix);
    a = int.parse(hex.substring(_byteStartA, _hexRgba), radix: _hexRadix);
  } else {
    return null;
  }
  // User-supplied hex colour parsed from text input.
  // ignore: bb_lints/no_raw_colors
  return Color.fromARGB(a, r, g, b);
}

/// Formats [color] as uppercase `#RRGGBB`, or `#RRGGBBAA` when translucent or
/// when [includeAlpha] is true.
String formatHexColor(Color color, {bool includeAlpha = false}) {
  String hexByte(double channel) => (channel * _channelMax)
      .round()
      .clamp(0, _channelByteMax)
      .toRadixString(_hexRadix)
      .padLeft(_hexWidth, '0')
      .toUpperCase();

  final r = hexByte(color.r);
  final g = hexByte(color.g);
  final b = hexByte(color.b);
  final aByte = (color.a * _channelMax).round().clamp(0, _channelByteMax);
  if (includeAlpha || aByte < _channelByteMax) {
    final a = aByte
        .toRadixString(_hexRadix)
        .padLeft(_hexWidth, '0')
        .toUpperCase();
    return '#$r$g$b$a';
  }
  return '#$r$g$b';
}

/// A square colour swatch button.
///
/// Renders a checkerboard underneath translucent colours and a diagonal line
/// when [color] is `null` ("none").
class SwatchButton extends StatelessWidget {
  const SwatchButton({
    super.key,
    required this.color,
    this.intent,
    this.selected = false,
    this.size,
    this.semanticLabel,
    this.tooltip,
  });

  /// The colour displayed by this swatch, or `null` for the "none" state.
  final Color? color;

  /// What a tap or activation does; null, or no enabled Action for it,
  /// disables interaction. With an Intent nothing answers the swatch is drawn
  /// disabled (half strength, its colour still readable); with none it is a
  /// plain swatch in its normal look.
  final Intent? intent;

  /// Draws an accent selection ring around the swatch.
  final bool selected;

  /// Optional square size; defaults to `ControlSize.xs` (pointer) or
  /// `ControlSize.md` (touch).
  final ControlSize? size;

  /// Accessible label; defaults to [tooltip], `"None"`, or the formatted hex.
  final String? semanticLabel;

  /// Optional tooltip shown on hover, focus, or long-press.
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final onPressed = intentHandler(context, intent);
    final enabled = onPressed != null;
    final dim =
        (size ?? (context.touch ? ControlSize.md : ControlSize.xs)).height;
    final label =
        semanticLabel ??
        tooltip ??
        (color == null ? 'None' : formatHexColor(color!));

    final box = Align(
      alignment: Alignment.centerLeft,
      widthFactor: 1,
      heightFactor: 1,
      child: Semantics(
        button: true,
        selected: selected,
        enabled: enabled,
        label: label,
        excludeSemantics: true,
        onTap: onPressed,
        child: Hover(
          onTap: onPressed,
          lift: 0,
          radius: Radii.sm,
          child: Opacity(
            opacity: intent != null && !enabled ? Alpha.muted : 1,
            child: Container(
              width: dim,
              height: dim,
              decoration: BlockDecoration(
                borderRadius: BorderRadius.circular(Radii.sm),
                border: Border.all(
                  color: selected
                      ? c.accent
                      : enabled
                      ? c.borderStrong
                      : c.borderSubtle,
                  width: selected ? Stroke.bold : Stroke.hair,
                ),
              ),
              child: BlockClip(
                borderRadius: BorderRadius.circular(Radii.sm),
                child: CustomPaint(
                  painter: _SwatchPainter(
                    color: color,
                    surface: c.bgPrimary,
                    checkerLight: c.bgPrimary,
                    checkerDark: c.border,
                    noneStroke: c.palette.dangerInk,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return ControlMark(
      intent: intent,
      control: runtimeType,
      controlKey: key,
      enabled: enabled,
      tooltip: tooltip,
      semanticLabel: label,
      child: tooltip == null ? box : AppTooltip(label: tooltip!, child: box),
    );
  }
}

class _SwatchPainter extends CustomPainter {
  const _SwatchPainter({
    required this.color,
    required this.surface,
    required this.checkerLight,
    required this.checkerDark,
    required this.noneStroke,
  });

  final Color? color;
  final Color surface;
  final Color checkerLight;
  final Color checkerDark;
  final Color noneStroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (color == null) {
      canvas.drawRect(rect, Paint()..color = surface);
      canvas.drawLine(
        Offset(0, size.height),
        Offset(size.width, 0),
        Paint()
          ..color = noneStroke
          ..strokeWidth = Stroke.bold
          ..strokeCap = StrokeCap.round,
      );
      return;
    }
    if (color!.a < _opaqueAlpha) {
      _paintCheckerboard(canvas, size, checkerLight, checkerDark);
    }
    canvas.drawRect(rect, Paint()..color = color!);
  }

  @override
  bool shouldRepaint(_SwatchPainter old) =>
      old.color != color ||
      old.surface != surface ||
      old.checkerLight != checkerLight ||
      old.checkerDark != checkerDark ||
      old.noneStroke != noneStroke;
}

void _paintCheckerboard(Canvas canvas, Size size, Color light, Color dark) {
  canvas.drawRect(Offset.zero & size, Paint()..color = light);
  const cell = Space.xxs;
  final paint = Paint()..color = dark;
  final cols = (size.width / cell).ceil();
  final rows = (size.height / cell).ceil();
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      if ((r + c).isOdd) {
        canvas.drawRect(Rect.fromLTWH(c * cell, r * cell, cell, cell), paint);
      }
    }
  }
}

/// A wrapped grid of [SwatchButton] choices with an optional leading "none"
/// swatch.
class SwatchGrid extends StatelessWidget {
  const SwatchGrid({
    super.key,
    required this.colors,
    this.selected,
    required this.intent,
    this.allowNone = false,
    this.swatchSize,
    this.spacing = Space.xs,
  });

  /// Preset colours shown in the grid.
  final List<Color> colors;

  /// Currently selected colour (or `null` when "none" is selected).
  final Color? selected;

  /// The Intent for a tapped swatch, built from its colour (`null` for the
  /// "none" swatch). A null function makes every swatch inert; each swatch
  /// is also disabled when no enabled Action answers its Intent.
  final Intent Function(Color? color)? intent;

  /// Whether to prepend a "none" swatch.
  final bool allowNone;

  /// Optional square size for each swatch.
  final ControlSize? swatchSize;

  /// Spacing between swatches horizontally and vertically.
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final intentFor = intent;
    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: [
        if (allowNone)
          SwatchButton(
            color: null,
            selected: selected == null,
            size: swatchSize,
            tooltip: 'None',
            intent: intentFor?.call(null),
          ),
        for (final c in colors)
          SwatchButton(
            color: c,
            selected: selected != null && selected!.toARGB32() == c.toARGB32(),
            size: swatchSize,
            tooltip: formatHexColor(c),
            intent: intentFor?.call(c),
          ),
      ],
    );
  }
}
