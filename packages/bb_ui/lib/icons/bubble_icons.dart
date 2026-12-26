// BubbleBuffer's own icons: finely faceted outlines, drawn from
// bubble_paths.g.dart. A new Ico needs a drawing there first.

import 'package:flutter/widgets.dart';

import '../motion/path_data.dart';
import '../tokens.dart';
import 'icons.dart';
import 'stroke_path.dart';

/// The apricot of the beans for an icon drawn in [color], or null for an icon
/// in one colour. Only an icon in plain ink has apricot beans: on an accent
/// fill, in a status colour or disabled, the colour already says something.
Color? beanColor(AppColors c, Color color) =>
    [
      c.textPrimary,
      c.textSecondary,
      c.iconPrimary,
      c.iconSecondary,
    ].contains(color)
    ? c.palette.spaceApricot
    : null;

/// Whether an icon of [size] logical pixels is the small drawing.
bool isSmallIcon(double size) => size < IconSize.xl.px;

/// Paints [icon] into the square [rect], for painters that draw icons inline.
/// Below [IconSize.xl] it is the small drawing, chunkier and with fewer
/// corners. With [bean] (see [beanColor]) its details take that colour. [filled]
/// fills the outline too (a filled star).
void paintIco(
  Canvas canvas,
  Ico icon,
  Rect rect,
  Color color, {
  Color? bean,
  bool filled = false,
}) {
  final (:regular, :small) = icon.drawing;
  final strokes = isSmallIcon(rect.height) ? small : regular;
  paintInk(canvas, rect, color, (ink) {
    for (final (width, d, bean: isBean) in strokes) {
      var path = pathOf(d);
      // A filled shape has no gap in its outline.
      if (filled && width > 0) path = Path.from(path)..close();
      final color = isBean ? bean ?? ink : ink;
      if (filled || width == 0) canvas.drawPath(path, Paint()..color = color);
      if (width > 0) canvas.drawPath(path, strokePaint(color, width));
    }
  });
}

/// Paints an [Ico], as [Icon20] does.
class IcoPainter extends CustomPainter {
  const IcoPainter(
    this.icon,
    this.color, {
    this.bean,
    this.filled = false,
    super.repaint,
  });

  final Ico icon;
  final Color color;
  final Color? bean;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) => paintIco(
    canvas,
    icon,
    Offset.zero & size,
    color,
    bean: bean,
    filled: filled,
  );

  @override
  bool shouldRepaint(IcoPainter old) =>
      old.icon != icon ||
      old.color != color ||
      old.bean != bean ||
      old.filled != filled;
}
