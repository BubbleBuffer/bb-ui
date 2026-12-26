import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../buttons/settings_buttons.dart';
import '../layout/layout.dart';
import '../tokens.dart';

/// Monospace text that can be copied, with a "Copy" button. An [inline] one
/// has no box: the text with a small copy icon after it, for identifiers
/// in running layouts. [type] is the text's role, `context.type.code` when
/// null.
class CopyableText extends StatefulWidget {
  const CopyableText(
    this.text, {
    super.key,
    this.textKey,
    this.inline = false,
    this.type,
    this.color,
  });
  final String text;
  final Key? textKey;
  final bool inline;
  final TypeSpec? type;
  final Color? color;

  @override
  State<CopyableText> createState() => _CopyableTextState();
}

class _CopyableTextState extends State<CopyableText> {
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
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = ts(
      widget.type ?? context.type.code,
      widget.color ?? c.textPrimary,
      mono: true,
    );
    if (widget.inline) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(widget.text, key: widget.textKey, style: style),
          ),
          const Gap(Space.xxs),
          CopyButton(widget.text),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(
        Space.md,
        Space.xs,
        Space.xxs,
        Space.xs,
      ),
      decoration: BlockDecoration(
        color: c.bgSecondary,
        borderRadius: context.shape.field,
        border: Border.all(color: c.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(widget.text, key: widget.textKey, style: style),
          ),
          const Gap(Space.sm),
          Button.quiet(
            label: _copied ? 'Copied' : 'Copy',
            // Not busy while it says "Copied".
            intent: Run(() => unawaited(_copy())),
            color: c.textSecondary,
          ),
        ],
      ),
    );
  }
}
