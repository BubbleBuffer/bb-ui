// What a painter draws on. Every shape is a path, so the canvas of the page and
// the one that writes SVG need only paths, clips, moves and words.
import 'foundation.dart';
import 'painting.dart';
import 'path.dart';
import 'ui.dart';

abstract class Canvas {
  void save();
  void restore();
  void translate(double dx, double dy);
  void scale(double sx, [double? sy]);
  void rotate(double radians);
  void clipPath(Path path, {bool doAntiAlias = true});

  /// What is drawn up to the matching [restore] is laid on as one, as
  /// see-through as [paint] says. [bounds] is left to the browser.
  void saveLayer(Rect? bounds, Paint paint);
  void clipRect(Rect rect, {bool doAntiAlias = true}) =>
      clipPath(Path()..addRect(rect));
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) =>
      clipPath(Path()..addRRect(rrect));

  void drawPath(Path path, Paint paint);
  void drawRect(Rect rect, Paint paint) =>
      drawPath(Path()..addRect(rect), paint);
  void drawRRect(RRect rrect, Paint paint) =>
      drawPath(Path()..addRRect(rrect), paint);
  void drawOval(Rect rect, Paint paint) =>
      drawPath(Path()..addOval(rect), paint);
  void drawCircle(Offset at, double radius, Paint paint) =>
      drawOval(Rect.fromCircle(center: at, radius: radius), paint);

  /// A line is stroked, whatever the paint's style says.
  void drawLine(Offset a, Offset b, Paint paint) {
    final style = paint.style;
    paint.style = PaintingStyle.stroke;
    drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy),
      paint,
    );
    paint.style = style;
  }

  /// One line of words from a TextPainter, its box's top left at [at], with the
  /// letters standing [baseline] below that.
  void drawText(String text, TextStyle style, Offset at, double baseline);
}

/// What draws itself again when [repaint] tells it, or when the one that takes
/// its place says it differs.
abstract class CustomPainter implements Listenable {
  const CustomPainter({Listenable? repaint}) : _repaint = repaint;
  final Listenable? _repaint;
  void paint(Canvas canvas, Size size);
  bool shouldRepaint(covariant CustomPainter oldDelegate);
  @override
  void addListener(VoidCallback listener) => _repaint?.addListener(listener);
  @override
  void removeListener(VoidCallback listener) =>
      _repaint?.removeListener(listener);
}
