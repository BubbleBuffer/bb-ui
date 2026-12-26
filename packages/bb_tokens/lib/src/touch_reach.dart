// Press areas that reach past a control's layout box.
//
// Flutter stops a hit test at the bounds of every parent, so a control cannot
// take a press outside its row by itself. The theme's root can: it sees every
// press first, and hands one that lands just beside a control to that control.

import 'package:flutter/gestures.dart' show HitTestTarget;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A control whose press area is larger than its layout box.
abstract interface class TouchReachTarget implements RenderBox {
  /// The size of the press area, centred on the box. A side that is smaller
  /// than the box adds nothing.
  Size get touchReach;
}

/// Hands a press just beside a [TouchReachTarget] to it. `AppTheme` places one;
/// below another one it does nothing.
///
/// A press goes to the nearest control in reach. One on something else that
/// takes presses stays there, so two press areas never overlap, and a control
/// under a menu, a dialog or a clip gets nothing.
class TouchReachHost extends SingleChildRenderObjectWidget {
  const TouchReachHost({super.key, super.child});

  @override
  RenderTouchReachHost createRenderObject(BuildContext context) =>
      RenderTouchReachHost();
}

class RenderTouchReachHost extends RenderProxyBox {
  final _targets = <TouchReachTarget>{};

  /// The outermost host above [node], or null.
  static RenderTouchReachHost? above(RenderObject node) {
    RenderTouchReachHost? host;
    for (var at = node.parent; at != null; at = at.parent) {
      if (at is RenderTouchReachHost) host = at;
    }
    return host;
  }

  void add(TouchReachTarget target) => _targets.add(target);
  void remove(TouchReachTarget target) => _targets.remove(target);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      super.hitTestChildren(result, position: _aim(position) ?? position);

  /// The point on a control that a press at [position] is meant for, or null
  /// when the press is not just beside one.
  Offset? _aim(Offset position) {
    final near = <({TouchReachTarget target, Offset point, double distance})>[];
    for (final target in _targets) {
      final toHost = target.getTransformTo(this);
      final toTarget = Matrix4.tryInvert(toHost);
      if (toTarget == null) continue;
      final at = MatrixUtils.transformPoint(toTarget, position);
      final box = Offset.zero & target.size;
      if (box.isEmpty || box.contains(at)) continue;
      final reach = Rect.fromCenter(
        center: box.center,
        width: target.touchReach.width,
        height: target.touchReach.height,
      ).expandToInclude(box);
      if (!reach.contains(at)) continue;
      // Just inside the edge, so that the control is what is hit.
      final inside = box.deflate(box.shortestSide / 8);
      final edge = Offset(
        at.dx.clamp(inside.left, inside.right),
        at.dy.clamp(inside.top, inside.bottom),
      );
      final beside = Offset(
        at.dx.clamp(box.left, box.right),
        at.dy.clamp(box.top, box.bottom),
      );
      near.add((
        target: target,
        point: MatrixUtils.transformPoint(toHost, edge),
        distance: (at - beside).distance,
      ));
    }
    if (near.isEmpty) return null;
    near.sort((a, b) => a.distance.compareTo(b.distance));
    // What takes presses at the point itself, innermost first.
    final there = _path(position).whereType<RenderPointerListener>().toList();
    for (final (:target, :point, distance: _) in near) {
      final around = <RenderObject>{};
      for (RenderObject? at = target; at != null; at = at.parent) {
        around.add(at);
      }
      if (!there.every(around.contains)) continue;
      if (_path(point).contains(target)) return point;
    }
    return null;
  }

  Iterable<HitTestTarget> _path(Offset position) {
    final result = BoxHitTestResult();
    super.hitTestChildren(result, position: position);
    return result.path.map((entry) => entry.target);
  }
}
