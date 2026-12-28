// Where the keyboard focus goes when a panel opens.

import 'dart:async';

import 'package:flutter/widgets.dart';

/// Takes the keyboard focus when its route opens, unless something inside asks
/// for it: a field with `autofocus` comes first.
class RouteFocus extends StatefulWidget {
  const RouteFocus({super.key, required this.child});
  final Widget child;

  @override
  State<RouteFocus> createState() => _RouteFocusState();
}

class _RouteFocusState extends State<RouteFocus> {
  final _node = FocusNode(debugLabel: 'Route');

  @override
  void initState() {
    super.initState();
    // The first to ask gets the focus, and a text field asks at the end of the
    // frame that builds it.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => scheduleMicrotask(() {
        if (mounted) FocusScope.of(context).autofocus(_node);
      }),
    );
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: _node, child: widget.child);
}
