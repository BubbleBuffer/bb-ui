// Rows on the web: one box that wraps, each child's width worked out for the
// rows of the plan, so that a child stays the same element in any row.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import 'width_rows.dart';

Widget webWidthRows(BuildContext context, WidthRows widget) => LayoutBuilder(
  builder: (context, box) {
    final plan = widget.plan;
    final widths = List<String>.filled(widget.children.length, '100%');
    for (final row in plan.rows(box.maxWidth)) {
      if (row.length < 2) continue;
      final shares = row.fold(0, (sum, i) => sum + plan.share(i));
      for (final i in row) {
        // A hair less, so that rounding never breaks the row early.
        widths[i] =
            'calc((100% - var(--rows-gap) * ${row.length - 1}) * ${cssNum(plan.share(i) / shares)} - .02px)';
      }
    }
    return Dom(
      css: {
        'flex-direction': 'row',
        'flex-wrap': 'wrap',
        'align-items': widget.level ? 'stretch' : 'flex-start',
        // By name, so that a wider window's gap also reaches the widths, which
        // are worked out once for all windows.
        '--rows-gap': px(widget.gap),
        'column-gap': 'var(--rows-gap)',
        'row-gap': px(widget.runGap),
      },
      children: [
        for (final (i, child) in widget.children.indexed)
          Dom(
            css: {'width': widths[i]},
            attrs: const {'data-tight': ''},
            children: [child],
          ),
      ],
    );
  },
);
