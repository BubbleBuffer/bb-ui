// Test support: an Intent that carries a tag, and a wrapper that answers it.
// Controls take Intents; a test hands them a [Ping] and counts the answers.

import 'package:flutter/widgets.dart';

/// An Intent with an optional [tag] (for a value control, the value).
class Ping extends Intent {
  const Ping([this.tag]);
  final Object? tag;
}

/// Answers every [Ping] below it with [onPing].
class Answer extends StatelessWidget {
  const Answer({super.key, required this.onPing, required this.child});
  final void Function(Ping ping) onPing;
  final Widget child;

  @override
  Widget build(BuildContext context) => Actions(
    actions: {
      Ping: CallbackAction<Ping>(
        onInvoke: (ping) {
          onPing(ping);
          return null;
        },
      ),
    },
    child: child,
  );
}
