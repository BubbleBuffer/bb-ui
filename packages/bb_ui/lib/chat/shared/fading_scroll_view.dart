// A vertical scroll view that shows that there is more: at an edge with more
// beyond it, the body fades into what lies behind.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../bb_ui.dart' show Space;
import '../theme/theme.dart';

/// Under half a pixel is rounding, not more to see.
const _rounding = .5;

/// The most of the height one fade takes, so that two never cross.
const _half = .5;

/// [child], scrolling when it is higher than its room, faded at each edge that
/// has more beyond it. A child that fits looks as it is.
class FadingScrollView extends StatefulWidget {
  /// Creates the view.
  const FadingScrollView({super.key, this.padding, required this.child});

  /// The space around [child], which scrolls with it.
  final EdgeInsetsGeometry? padding;

  /// What scrolls.
  final Widget child;

  @override
  State<FadingScrollView> createState() => FadingScrollViewState();
}

/// The state of a [FadingScrollView].
class FadingScrollViewState extends State<FadingScrollView> {
  double _top = 0;
  double _bottom = 0;

  // The scroll view keeps its state as the mask comes and goes.
  final _view = GlobalKey();

  /// How far the fade reaches in from each edge: 0 where there is no more.
  ({double top, double bottom}) get fade => (top: _top, bottom: _bottom);

  bool _take(ScrollMetrics metrics, int depth) {
    // A field in the body scrolls too.
    if (depth != 0) return false;
    double reach(double more) =>
        more < _rounding ? 0 : math.min(Space.xl, more);
    final top = reach(metrics.extentBefore);
    final bottom = reach(metrics.extentAfter);
    if (top != _top || bottom != _bottom) {
      setState(() {
        _top = top;
        _bottom = bottom;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _take(n.metrics, n.depth),
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) => _take(n.metrics, n.depth),
          child: _masked(
            context,
            SingleChildScrollView(
              key: _view,
              primary: false,
              padding: widget.padding,
              child: widget.child,
            ),
          ),
        ),
      );

  Widget _masked(BuildContext context, Widget view) {
    // No layer over a body with nothing to fade: one changes how its text is
    // drawn.
    if (_top == 0 && _bottom == 0) return view;
    final solid = context.bb.ink;
    final clear = solid.withValues(alpha: 0);
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) {
        double share(double reach) =>
            bounds.height <= 0 ? 0 : math.min(_half, reach / bounds.height);
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _top > 0 ? clear : solid,
            solid,
            solid,
            _bottom > 0 ? clear : solid,
          ],
          stops: [0, share(_top), 1 - share(_bottom), 1],
        ).createShader(bounds);
      },
      child: view,
    );
  }
}
