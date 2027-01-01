// A code block on the web: preformatted text that scrolls sideways, without
// highlighting.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../../foundation/block.web.dart';
import '../../tokens.dart';
import '../shared/row_parts.dart';
import '../theme/theme.dart';
import 'code_block.dart';

Widget webCodeBlock(BuildContext context, CodeBlock block) {
  final t = context.bb;
  final language = block.language;
  final cut = context.shape.field;
  // Its own face, not a BlockDecoration behind it: a box that scrolls over
  // nothing of its own loses the screen's sharp text.
  return Dom(
    tag: 'pre',
    fill: true,
    children: [
      Dom(tag: 'code', text: block.code, css: const {'font': 'inherit'}),
    ],
    attrs: {
      'role': 'group',
      'aria-label': language == null || language.isEmpty
          ? 'Code'
          : 'Code, $language',
      'tabindex': '0',
      // The corners as the decoration names them, for the parity check.
      'data-cut':
          '${cut.topLeft.x},${cut.topRight.x},${cut.bottomRight.x},${cut.bottomLeft.x}',
    },
    css: {
      ...monoStyle(t.typeScale.code, t.ink).css,
      'margin': '0',
      'padding': '${px(Space.md)} ${px(Space.lg)}',
      'background-color': t.surface2.css,
      'clip-path': polygon(cutCorners(cut)),
      'overflow-x': 'auto',
      'white-space': 'pre',
    },
  );
}
