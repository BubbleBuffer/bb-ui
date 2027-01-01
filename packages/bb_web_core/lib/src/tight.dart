// The stand-in lays nothing out. What a box above holds its child to is still
// plain from what was written there: a SizedBox, an AspectRatio, a positioned
// child of a Stack, a LayoutBuilder's width.
import 'framework.dart';
import 'node.dart';
import 'widgets.dart';

({double? width, double? height, double? ratio, bool laidOut}) boxAbove(
  Element element,
) {
  double? width, height;
  var across = 0.0, down = 0.0;
  var laidOut = false;
  double? length(String? css) => css == '0'
      ? 0
      : css != null && css.endsWith('px')
      ? double.tryParse(css.substring(0, css.length - 2))
      : null;

  for (
    var e = element.parent;
    e != null && (width == null || height == null);
    e = e.parent
  ) {
    final widget = e.widget;
    if (widget is LayoutBuilder) {
      if (width == null && e.width != null) {
        width = e.width! - across;
        laidOut = true;
      }
      continue;
    }
    if (widget is! Dom) continue;
    final css = widget.css;
    if (width == null) {
      if (length(css['width']) case final own?) width = own - across;
    }
    if (height == null) {
      if (length(css['height']) case final own?) height = own - down;
    }
    if (css['aspect-ratio'] case final ratio?)
      return (
        width: width,
        height: height,
        ratio: double.parse(ratio),
        laidOut: laidOut,
      );
    if (css['position'] == 'absolute' || widget.attrs.containsKey('data-stack'))
      continue;
    // A box of several shares its size among them.
    if (widget.children.length > 1) break;
    if (css['padding']?.split(' ') case [
      final top,
      final right,
      final bottom,
      final left,
    ]) {
      across += length(left)! + length(right)!;
      down += length(top)! + length(bottom)!;
    }
  }
  return (width: width, height: height, ratio: null, laidOut: laidOut);
}
