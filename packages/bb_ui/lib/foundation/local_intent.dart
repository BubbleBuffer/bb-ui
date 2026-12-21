// How bb_ui's own widgets wire the controls they are built from. A widget
// that owns a behaviour (a confirm box, a copy button) hands its control a
// LocalIntent and answers it with LocalActions. Apps never use these: they
// define their own Intents and Actions.

import 'package:flutter/widgets.dart';

/// An Intent that carries the closure the widget that made it runs.
class LocalIntent extends Intent {
  const LocalIntent(this.run);

  /// What the owning widget does when the intent is invoked.
  final VoidCallback run;
}

/// Answers every [LocalIntent] below it by running its closure; with [enabled]
/// false the controls below are drawn disabled.
class LocalActions extends StatelessWidget {
  const LocalActions({super.key, this.enabled = true, required this.child});

  final bool enabled;
  final Widget child;

  static final Map<Type, Action<Intent>> _on = {LocalIntent: _RunLocal(true)};
  static final Map<Type, Action<Intent>> _off = {LocalIntent: _RunLocal(false)};

  @override
  Widget build(BuildContext context) =>
      Actions(actions: enabled ? _on : _off, child: child);
}

class _RunLocal extends Action<LocalIntent> {
  _RunLocal(this._enabled);

  final bool _enabled;

  @override
  bool isEnabled(LocalIntent intent) => _enabled;

  @override
  Object? invoke(LocalIntent intent) {
    intent.run();
    return null;
  }
}
