// A part of the page that is out of sight for now and keeps its state.

import 'package:flutter/widgets.dart';

/// [child], or while it is [parked] nothing: no room, no picture, no moving
/// parts and no Tab stop. It stays in the tree, so what is typed in it and how
/// far it is scrolled is there when it comes back.
///
/// A focus inside goes back to what had it before. A host may give a control
/// inside the focus again just before it comes back.
class Parked extends StatefulWidget {
  const Parked({super.key, required this.parked, required this.child});

  final bool parked;
  final Widget child;

  @override
  State<Parked> createState() => _ParkedState();
}

class _ParkedState extends State<Parked> {
  final _node = FocusNode(
    debugLabel: 'Parked',
    canRequestFocus: false,
    skipTraversal: true,
  );

  @override
  void initState() {
    super.initState();
    if (widget.parked) _letGo();
  }

  @override
  void didUpdateWidget(Parked old) {
    super.didUpdateWidget(old);
    if (widget.parked && !old.parked) _letGo();
  }

  /// After the frame, when the focus tree has its new shape.
  void _letGo() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !widget.parked || !_node.hasFocus) return;
    FocusManager.instance.primaryFocus?.unfocus(
      disposition: UnfocusDisposition.previouslyFocusedChild,
    );
  });

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: widget.parked,
    child: TickerMode(
      enabled: !widget.parked,
      child: Focus(
        focusNode: _node,
        includeSemantics: false,
        descendantsAreTraversable: !widget.parked,
        child: widget.child,
      ),
    ),
  );
}
