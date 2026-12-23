import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'motion_values.dart';

/// Lets [child] grow into place on a spring when it appears.
class PopIn extends StatefulWidget {
  const PopIn({
    super.key,
    required this.child,
    this.from = Blocks.popFrom,
    this.alignment = Alignment.center,
  });
  final Widget child;

  /// The size it starts at, as a share of its own.
  final double from;

  /// The point that stays in place.
  final Alignment alignment;

  @override
  State<PopIn> createState() => _PopInState();
}

class _PopInState extends State<PopIn> with SingleTickerProviderStateMixin {
  late final MotionValues _values = MotionValues(this, [1]);
  late final Animation<double> _scale = _values.animation(0);
  bool _shown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shown) return;
    _shown = true;
    if (Motion.of(context).reduced) return;
    _values
      ..jump(0, widget.from)
      ..to(0, 1, const Move.spring(Blocks.popSpring));
  }

  @override
  void dispose() {
    _values.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: _scale,
    alignment: widget.alignment,
    child: widget.child,
  );
}
