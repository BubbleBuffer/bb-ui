import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../icons/icons.dart';
import '../tokens.dart';
import 'buttons.dart';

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
  Widget build(BuildContext context) => Button.icon(
    _copied ? Ico.check : Ico.copy,
    size: widget.size,
    glyph: widget.glyph,
    semanticLabel: _copied ? 'Copied' : 'Copy',
    // Not busy while it shows the tick.
    intent: Run(() => unawaited(_copy())),
  );
}
