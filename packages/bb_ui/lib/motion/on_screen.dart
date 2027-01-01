import 'package:flutter/rendering.dart';

/// Whether any of [box] was painted where it can be seen in the last frame:
/// not scrolled or clipped away, and not in a hidden part of the tree. What
/// lies on top of it does not count.
bool isOnScreen(RenderObject? box) {
  if (box is! RenderBox || !box.attached || !box.hasSize) return false;
  var rect = Offset.zero & box.size;
  // Most of what cannot be seen is outside of the window, which one look tells.
  RenderObject top = box;
  for (var above = box.parent; above != null; above = above.parent) {
    top = above;
  }
  if (top is RenderView &&
      !MatrixUtils.transformRect(
        box.getTransformTo(null),
        rect,
      ).overlaps(Offset.zero & top.size)) {
    return false;
  }
  RenderObject child = box;
  for (var parent = box.parent; parent != null; parent = parent.parent) {
    if (!parent.paintsChild(child)) return false;
    final clip = parent is RenderView
        ? Offset.zero & parent.size
        : parent.describeApproximatePaintClip(child);
    // The root turns logical pixels into those of the screen.
    if (parent is! RenderView) {
      final transform = Matrix4.identity();
      parent.applyPaintTransform(child, transform);
      rect = MatrixUtils.transformRect(transform, rect);
    }
    if (clip != null) {
      if (!rect.overlaps(clip)) return false;
      rect = rect.intersect(clip);
    }
    child = parent;
  }
  return true;
}
