// FairColumn on the web: the column of loose children it stands for, which the
// web core lays out as a grid that shares the height the same way.
import 'package:flutter/widgets.dart';

import 'fair_column.dart';
import 'layout.dart';

// A grid track cannot be held to a least height and still follow a child that
// is lower, so the cards shrink as far as the page makes them.
// Not on the web, FairColumn: least
// A grid cannot offer rows in proportion either: they are offered equal shares.
// Not on the web, FairColumn: weights
Widget webFairColumn(BuildContext context, FairColumn widget) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    for (final child in widget.children) ...[
      Flexible(key: child.key, child: child),
      Gap(widget.gap),
    ],
  ],
);
