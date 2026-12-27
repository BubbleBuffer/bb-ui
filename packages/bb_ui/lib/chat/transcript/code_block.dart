// A fenced code block: `pre.code` in the mockup. Mono text on the surface-2
// well, scrolling sideways, in the colours of its language when the app gives
// that one with CodeLanguages.

import 'package:flutter/widgets.dart';

import '../shared/row_parts.dart';

import 'package:bb_ui/bb_ui.dart';

import '../../code/code_rows.dart';
import '../../code/code_scope.dart';
import '../../code/code_text.dart';
import '../theme/theme.dart';

class CodeBlock extends StatelessWidget {
  const CodeBlock(this.code, {super.key, this.language});

  /// The code, without the fences.
  final String code;

  /// The info string after the opening fence, if any.
  final String? language;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    final lang = language;
    final colored = CodeLanguages.find(context, lang?.split(' ').first);
    final style = monoStyle(t.typeScale.code, t.ink);
    return Semantics(
      container: true,
      label: lang == null || lang.isEmpty ? 'Code' : 'Code, $lang',
      child: DecoratedBox(
        decoration: BlockDecoration(
          color: t.surface2,
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
        child: SizedBox(
          width: double.infinity,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: Space.lg,
              vertical: Space.md,
            ),
            child: colored == null
                ? Text(
                    code.split('\n').map(CodeRows.spaced).join('\n'),
                    softWrap: false,
                    style: style,
                  )
                : CodeText(code, language: colored, style: style),
          ),
        ),
      ),
    );
  }
}
