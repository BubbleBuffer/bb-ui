// The approval card's two rows on the web, laid out by CSS.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../../tokens.dart';
import '../theme/kit_tokens.dart';

/// The request beside its actions while it keeps its least width, else the
/// actions on a line of their own, at its end.
Widget web$$_wrapActs(Widget what, Widget acts) => Dom(
  css: {
    'flex-direction': 'row',
    'flex-wrap': 'wrap',
    'align-items': 'center',
    'column-gap': px(Space.md),
    'row-gap': px(Space.sm),
  },
  children: [
    Dom(
      css: {'flex': '1 1 ${px(KitSizes.approvalRequestMin)}'},
      children: [what],
    ),
    Dom(
      css: const {'margin-left': 'auto', 'max-width': '100%'},
      children: [acts],
    ),
  ],
);

/// Each button at its own width and an equal share of what its row has left,
/// wrapping where a row is full; equal thirds where the widest fits in each.
Widget web$$_actionRow(double spacing, List<Widget> children) => Dom(
  attrs: const {'data-inline': 'each'},
  css: {
    'flex-direction': 'row',
    'flex-wrap': 'wrap',
    'align-items': 'center',
    'gap': px(spacing),
    '>*|flex': '1 1 auto',
    '>*|min-width': 'max-content',
    '[data-fits=true]>*|flex-basis': '0',
  },
  children: [
    for (final child in children) Dom(children: [child]),
  ],
);
