// SlidingMark on the web: the mark is held to the chosen option by CSS anchor
// positioning, and a CSS transition slides it to the next one, overshooting as
// the spring does. Nothing is measured by script.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import 'sliding_mark.dart';

/// About the path of the kit's spring.
const _spring = 'cubic-bezier(.34,1.4,.64,1)';

/// One name for every mark: an anchor is looked for below the mark's own
/// containing box, and a written page and its script agree on it.
const _name = '--bb-mark';

Widget webSlidingMark(BuildContext context, SlidingMark mark) => _WebMark(mark);

class _WebMark extends StatelessWidget {
  const _WebMark(this.mark);
  final SlidingMark mark;

  @override
  Widget build(BuildContext context) {
    final at = mark.index;
    final keys = <Key>[
      for (var i = 0; i < mark.count; i++)
        StyledKey(i, i == at ? const {'anchor-name': _name} : const {}),
    ];
    return Dom(
      // A mark inside an option keeps to its own options.
      css: const {
        'position': 'relative',
        'isolation': 'isolate',
        'anchor-scope': _name,
      },
      attrs: const {'data-tight': ''},
      children: [
        if (at >= 0 && mark.count > 0)
          Dom(
            key: const ValueKey('mark'),
            attrs: const {
              'aria-hidden': 'true',
              'data-tight': '',
              'data-mark': '',
            },
            css: {
              'position': 'absolute',
              'position-anchor': _name,
              ..._placed(mark.place ?? (option) => option),
              'z-index': '-1',
              'pointer-events': 'none',
              'transition': [
                for (final side in ['left', 'top', 'width', 'height'])
                  '$side 250ms $_spring',
              ].join(','),
            },
            children: [
              SizedBox.expand(child: DecoratedBox(decoration: mark.decoration)),
            ],
          ),
        KeyedSubtree(
          key: const ValueKey('options'),
          child: mark.builder(context, keys),
        ),
      ],
    );
  }
}

/// Where [place] puts the mark, as CSS of the anchor's sides and size: read
/// from two boxes, which settles any place that is linear in the option's size.
Css _placed(Rect Function(Rect option) place) {
  const small = 1000.0, large = 2000.0;
  final a = place(const Rect.fromLTWH(0, 0, small, small));
  final b = place(const Rect.fromLTWH(0, 0, large, large));
  String of(double first, double second, String size, [String? side]) {
    final share = (second - first) / (large - small);
    final fixed = first - share * small;
    return 'calc(${[if (side != null) 'anchor($side)', 'anchor-size($size) * ${cssNum(share)}', '${cssNum(fixed)}px'].join(' + ')})';
  }

  return {
    'left': of(a.left, b.left, 'width', 'left'),
    'top': of(a.top, b.top, 'height', 'top'),
    'width': of(a.width, b.width, 'width'),
    'height': of(a.height, b.height, 'height'),
  };
}
