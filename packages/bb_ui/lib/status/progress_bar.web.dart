// ProgressBar on the web: the same track and fill. The sliding segment of an
// indeterminate bar is run by CSS.
import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'progress_bar.dart';

/// The share of the track the segment covers, as the kit's own.
const _share = 0.35;

Widget webProgressBar(BuildContext context, ProgressBar progress) {
  final c = context.colors;
  final value = progress.value;
  final moving = value == null && !MediaQuery.disableAnimationsOf(context);
  final fill = Align(
    alignment: Alignment.centerLeft,
    child: FractionallySizedBox(
      widthFactor: value ?? _share,
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BlockDecoration(
          color: progress.color ?? c.accent,
          borderRadius: progress.borderRadius,
        ),
      ),
    ),
  );
  // A bar of progress to a reader; the drawing under it says nothing.
  return Merge(
    attrs: {
      'role': 'progressbar',
      'aria-label': ?progress.semanticLabel,
      if (value != null) 'aria-valuenow': '${(value * 100).round()}',
    },
    child: BlockClip(
      borderRadius: progress.borderRadius,
      child: ExcludeSemantics(
        child: SizedBox(
          height: progress.height,
          child: ColoredBox(
            color: progress.trackColor ?? c.bgPressed,
            child: moving
                ? Dom(
                    // As wide as the segment, to move by its own width: in
                    // from beyond the left edge, out beyond the right.
                    attrs: const {'data-tight': '', 'data-slide': ''},
                    css: {
                      'width': '${cssNum(_share * 100)}%',
                      'height': '100%',
                      '--slide': '${(Motion.spin * 2).inMilliseconds}ms',
                      '--slide-from': '-100%',
                      '--slide-to': '${cssNum(100 / _share)}%',
                    },
                    children: [
                      SizedBox.expand(
                        child: DecoratedBox(
                          decoration: BlockDecoration(
                            color: progress.color ?? c.accent,
                            borderRadius: progress.borderRadius,
                          ),
                        ),
                      ),
                    ],
                  )
                : fill,
          ),
        ),
      ),
    ),
  );
}
