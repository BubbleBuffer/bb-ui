// Cards of any height in rows that follow the room there is.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'width_rows.dart';

/// Lays cards out in rows by its own width, not the window's: one below the
/// other where two of [minCardWidth] don't fit, else in rows of two, and of
/// three where they fit.
///
/// Every row is filled, a card at one of the [wide] indexes has a row to
/// itself, and the order never changes. The cards of a row are equally high; a
/// card may lay itself out by its room (`LayoutBuilder`).
///
/// A card keeps its state (typed text, focus, scroll position) when the width
/// changes and it moves to another row. Give the cards keys when they can be
/// added, removed or put in another order.
///
/// For cards as high as what is in them. `TileGrid` is for many tiles of one
/// height. Every card is built, and it needs a bounded width.
class CardRows extends StatelessWidget {
  const CardRows({
    super.key,
    required this.children,
    this.wide = const {},
    this.minCardWidth = Widths.card,
    this.gap = Space.lg,
  });

  /// The cards, in reading order.
  final List<Widget> children;

  /// Which children have a row to themselves, by index.
  final Set<int> wide;

  /// The least width of a card that shares its row.
  final double minCardWidth;

  /// Between two cards, beside and below each other.
  final double gap;

  @override
  Widget build(BuildContext context) => WidthRows(
    plan: _CardPlan(
      [for (var i = 0; i < children.length; i++) wide.contains(i)],
      minCardWidth,
      gap,
    ),
    gap: gap,
    runGap: gap,
    level: true,
    children: children,
  );
}

const _pair = 2, _most = 3;

class _CardPlan extends RowPlan {
  const _CardPlan(this.wide, this.least, this.gap);
  final List<bool> wide;
  final double least, gap;

  @override
  int columns(double width) =>
      ((width + gap) / (least + gap)).floor().clamp(1, _most);

  // The cards between two wide ones fill rows of two; an odd one makes the
  // last a row of three, or stands alone where three don't fit.
  @override
  List<List<int>> rows(int columns) {
    final rows = <List<int>>[];
    var run = <int>[];
    void fill() {
      var at = 0;
      while (at < run.length) {
        final left = run.length - at;
        final take = left <= columns ? left : math.min(columns, _pair);
        rows.add(run.sublist(at, at + take));
        at += take;
      }
      run = [];
    }

    for (final (i, full) in wide.indexed) {
      if (!full) {
        run.add(i);
        continue;
      }
      fill();
      rows.add([i]);
    }
    fill();
    return rows;
  }

  @override
  bool operator ==(Object other) =>
      other is _CardPlan &&
      listEquals(other.wide, wide) &&
      other.least == least &&
      other.gap == gap;

  @override
  int get hashCode => Object.hash(Object.hashAll(wide), least, gap);
}
