// A head and a foot that stay in sight around a body that scrolls: a column
// whose middle gives way.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'dialog_stack.dart';

Widget webDialogStack(BuildContext context, DialogStack stack) {
  final [head, body, foot] = stack.children;
  final room = DialogRoom.of(context);
  const stays = {'flex': '0 0 auto'};
  return Dom(
    fill: true,
    css: {
      'flex': '0 1 auto',
      'min-height': '0',
      if (room.isFinite) 'max-height': px(room),
    },
    children: [
      // A box of their own: a control's outermost one may be none, which no
      // rule of a column reaches.
      Dom(css: stays, children: [head]),
      Merge(
        css: {'flex': '0 1 auto', 'min-height': px(Space.xxxl)},
        child: body,
      ),
      Dom(css: const {...stays, 'margin-top': 'auto'}, children: [foot]),
    ],
  );
}
