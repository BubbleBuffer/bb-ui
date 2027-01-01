// The running mark on the web: the same breath, run by CSS. The page does no
// work for it, and motion turned off stills it.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../../tokens.dart';

Widget web$$_breathing(
  bool enabled,
  Duration period,
  double scale,
  Widget child,
) => Dom(
  attrs: {'data-tight': '', if (enabled) 'data-pulse': ''},
  css: {
    '--pulse': '${period.inMilliseconds}ms',
    '--pulse-opacity': cssNum(Alpha.wash),
    '--pulse-scale': cssNum(scale),
  },
  children: [child],
);
