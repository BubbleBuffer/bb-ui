import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../icons/icons.dart';
import '../tokens.dart';
import 'buttons.dart';

/// A secondary button: 1 px border, text in the primary colour.
/// Forwards to [Button.secondary], or [Button.danger] when [danger], at
/// `ControlSize.md`; kept until apps have moved.
class OutlineButton extends StatelessWidget {
  const OutlineButton({
    super.key,
    required this.label,
    required this.intent,
    this.danger = false,
    this.icon,
    this.keyHint,
  });
  final String label;
  final Intent intent;
  final bool danger;

  /// A leading icon, drawn in the label's colour.
  final Ico? icon;

  /// The shortcut that does the same, shown after the label as a key cap.
  final String? keyHint;

  @override
  Widget build(BuildContext context) {
    if (danger) {
      return Button.danger(
        label: label,
        intent: intent,
        size: ControlSize.md,
        icon: icon,
        keyHint: keyHint,
        touchTarget: false,
        markAs: OutlineButton,
        controlKey: key,
      );
    }
    return Button.secondary(
      label: label,
      intent: intent,
      size: ControlSize.md,
      icon: icon,
      keyHint: keyHint,
      touchTarget: false,
      markAs: OutlineButton,
      controlKey: key,
    );
  }
}

/// A small icon button that copies [text] to the clipboard and shows a check
/// for two seconds.
class CopyButton extends StatefulWidget {
  const CopyButton(
    this.text, {
    super.key,
    this.size = ControlSize.xs,
    this.glyph = IconSize.sm,
  });
  final String text;
  final ControlSize size;
  final IconSize glyph;

  @override
  State<CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<CopyButton> {
  bool _copied = false;
  int _presses = 0;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (!mounted) return;
    final press = ++_presses;
    setState(() => _copied = true);
    await Future<void>.delayed(Motion.confirm);
    if (mounted && press == _presses) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) => IconBtn(
    _copied ? Ico.check : Ico.copy,
    size: widget.size,
    glyph: widget.glyph,
    semanticLabel: _copied ? 'Copied' : 'Copy',
    // Not busy while it shows the tick.
    intent: Run(() => unawaited(_copy())),
  );
}
