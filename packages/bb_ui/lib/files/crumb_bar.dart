// The way to a folder: one row of crumbs. The last is where the person is;
// the earlier ones are quiet buttons and fold into an ellipsis menu when the
// row runs out of room.

import 'package:flutter/widgets.dart';

import '../actions.dart' show Run;
import '../buttons/buttons.dart';
import '../icons/icons.dart';
import '../menus/menu.dart';
import '../tokens.dart';

/// One place on the way to a folder: its [label] and what opening it does.
class Crumb {
  /// Creates a crumb.
  const Crumb({required this.label, required this.intent});

  /// The text shown in the crumb bar.
  final String label;

  /// What a press does.
  final Intent intent;
}

/// The folder's path in one row: the last crumb is the current place and is
/// plain text; the earlier ones are quiet buttons with a chevron between.
///
/// When they do not fit, the first crumbs fold into a single `…` button
/// without a visible label that opens a menu of them; the current one always
/// shows and ellipsises last.
class CrumbBar extends StatelessWidget {
  /// Creates a crumb bar for [crumbs], where the last crumb is current.
  const CrumbBar({super.key, required this.crumbs});

  /// The path, from the first place to the current one.
  final List<Crumb> crumbs;

  @override
  Widget build(BuildContext context) {
    if (crumbs.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    final ty = context.type;
    final currentStyle = ts(ty.ui, c.textPrimary);
    final quietStyle = ts(ty.ui, c.textSecondary, weight: Weight.strong);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final m = context.metrics;
    final sepWidth = IconSize.xs.px + 2 * Space.xxs;
    double textWidth(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final earlier = crumbs.sublist(0, crumbs.length - 1);
    final current = crumbs.last;
    final widths = [
      for (final crumb in earlier)
        textWidth(crumb.label, quietStyle) + 2 * Space.sm,
    ];
    final foldWidth = textWidth('…', quietStyle) + 2 * Space.sm;
    final currentWidth = textWidth(current.label, currentStyle);

    Widget separator() => Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.xxs),
      child: Icon20(Ico.chevronRight, size: IconSize.xs, color: c.iconTertiary),
    );

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Breadcrumbs',
      child: Padding(
        padding: const EdgeInsets.only(left: Space.xxs, right: Space.md),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final room = constraints.maxWidth;
            final total = earlier.length;
            final n = total;
            double cost(int keep, {required bool fullCurrent}) {
              final folded = n - keep;
              var used = folded > 0 ? foldWidth : 0.0;
              final gaps = keep + (folded > 0 ? 1 : 0);
              used += gaps * sepWidth;
              for (var i = n - keep; i < n; i++) {
                used += widths[i];
              }
              if (fullCurrent) used += currentWidth + Space.sm;
              return used;
            }

            var keep = -1;
            for (var k = 0; k <= n; k++) {
              if (cost(k, fullCurrent: true) <= room) keep = k;
            }
            if (keep < 0) keep = 0;
            final folded = earlier.sublist(0, n - keep);
            final kept = earlier.sublist(n - keep);
            final row = <Widget>[];
            if (folded.isNotEmpty) {
              row
                ..add(
                  SizedBox(
                    width: foldWidth,
                    child: Builder(
                      builder: (anchorContext) => Button.quiet(
                        label: '…',
                        color: c.textSecondary,
                        intent: Run.open(() {
                          showPopover<void>(
                            anchorContext,
                            globalRectOf(anchorContext),
                            (_) => MenuList(
                              children: [
                                for (final crumb in folded)
                                  MenuItem(
                                    label: crumb.label,
                                    intent: crumb.intent,
                                    closesMenu: true,
                                  ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                )
                ..add(separator());
            }
            for (var i = 0; i < kept.length; i++) {
              final crumb = kept[i];
              final width = widths[n - keep + i];
              row
                ..add(
                  SizedBox(
                    width: width,
                    child: Button.quiet(
                      label: crumb.label,
                      color: c.textSecondary,
                      intent: crumb.intent,
                    ),
                  ),
                )
                ..add(separator());
            }
            row.add(
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: Space.sm),
                  child: Text(
                    current.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: currentStyle,
                  ),
                ),
              ),
            );
            return ConstrainedBox(
              constraints: BoxConstraints(minHeight: m.row.height),
              child: Row(children: row),
            );
          },
        ),
      ),
    );
  }
}
