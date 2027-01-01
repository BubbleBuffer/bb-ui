// A blank is as wide as told, also where the words are larger than the width
// was chosen for, as a reader's font size makes them: then it is as wide as its
// label, at most as much wider as the words are larger.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

Widget web$$_blank(double? width, double height, Widget child) => width == null
    ? SizedBox(
        height: height,
        child: Center(widthFactor: 1, child: child),
      )
    : Dom(
        css: {
          'display': 'grid',
          'grid-template-columns': 'minmax(0,1fr)',
          'place-items': 'center',
          'width': 'max-content',
          'min-width': px(width),
          'max-width': '${cssNum(width / 16)}rem',
          'height': px(height),
        },
        children: [child],
      );
