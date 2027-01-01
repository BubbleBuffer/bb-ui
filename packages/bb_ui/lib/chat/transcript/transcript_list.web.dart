// The transcript list on the web.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

/// A scrollbar that takes room takes the same on the other side too, so that
/// the column stays in the middle of the pane, over the composer, as it does
/// under Flutter's scrollbar, which lies over the list.
Widget web$$_centred(Widget list) => Dom(
  css: const {
    'display': 'contents',
    '>[data-list]|scrollbar-gutter': 'stable both-edges',
  },
  children: [list],
);
