// The user's bubble on the web. The width is CSS; a long prompt is not folded,
// and the chips and the rewind action are not there yet.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../../tokens.dart';
import '../theme/kit_tokens.dart';
import '../theme/theme.dart';
import 'messages.dart';

// A bubble with refs is an error here, so there is no chip to tap.
// Not on the web, UserBubble: onRefTap
Widget webUserBubble(BuildContext context, UserBubble bubble) {
  final message = bubble.message;
  if (message.refs.isNotEmpty || bubble.onRewind != null) {
    throw UnsupportedError('UserBubble with refs or onRewind');
  }
  final t = context.bb;
  const size = KitSizes.userBubble;
  return Align(
    alignment: Alignment.centerRight,
    heightFactor: 1,
    child: Dom(
      css: {'max-width': 'min(${px(size.max)},${cssNum(size.share * 100)}%)'},
      children: [
        DecoratedBox(
          decoration: BlockDecoration(
            color: t.surface2,
            borderRadius: context.shape.panel,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.lg,
              vertical: Space.sm,
            ),
            child: Text(message.text, style: ts(t.typeScale.body, t.ink)),
          ),
        ),
      ],
    ),
  );
}
