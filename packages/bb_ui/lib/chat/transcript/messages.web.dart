// The user's bubble is the kit's own on the web. Only whether a prompt is long
// enough to fold is the browser's to say.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

/// As many lines as the kit folds to.
const _lines = 8;

Widget web$$_folded(
  String text,
  TextStyle style,
  double width,
  bool expanded,
  Widget toggle,
  BuildContext context,
) => Clipped(
  held: !expanded,
  child: Text(
    text,
    maxLines: expanded ? null : _lines,
    overflow: TextOverflow.ellipsis,
    style: style,
  ),
  builder: (text, long) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [text, if (long) toggle],
  ),
);
