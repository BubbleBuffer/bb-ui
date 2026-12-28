// A grid of tiles that has no holes, whatever its width.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// Lays [children] out in columns of equal width, as many as fit
/// [minTileWidth] and two on a phone.
///
/// The child at [wide] takes two columns. Where only one is left in its row,
/// the next child moves up into that place, and a wide child with no other
/// after it takes one column: the only empty places are after the last tile.
///
/// For tiles of one height. `CardRows` is for cards as high as what is in them.
///
/// Every child is built, so it is for dozens of tiles in a page that scrolls,
/// not for thousands. It needs a bounded width.
class TileGrid extends StatelessWidget {
  const TileGrid({
    super.key,
    required this.children,
    this.wide,
    this.minTileWidth = Widths.tile,
    this.rowHeight = Heights.tile,
    this.gap = Space.lg,
  });

  /// The tiles, in reading order. Each fills its place in the grid.
  final List<Widget> children;

  /// Which child is twice as wide; null for none.
  final int? wide;
  final double minTileWidth, rowHeight, gap;

  /// The grid never gets narrower tiles than this to have two columns.
  static const _narrowest = 120.0;

  /// The columns on a phone, and of the wide child.
  static const _pair = 2;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth;
      final fits = ((width + gap) / (minTileWidth + gap)).floor();
      final two = width >= _pair * _narrowest + gap;
      final columns = math.max(fits, two ? _pair : 1);
      final cell = (width - gap * (columns - 1)) / columns;
      final places = _place(columns);
      final rows = places.isEmpty ? 0 : places.last.row + 1;
      return SizedBox(
        width: width,
        height: math.max(0, rows * (rowHeight + gap) - gap),
        child: Stack(
          children: [
            for (final (:child, :row, :column, :span) in places)
              Positioned(
                key: ValueKey(children[child].key ?? child),
                left: column * (cell + gap),
                top: row * (rowHeight + gap),
                width: span * (cell + gap) - gap,
                height: rowHeight,
                child: children[child],
              ),
          ],
        ),
      );
    },
  );

  /// Where every child goes, in the order it is seen.
  List<({int child, int row, int column, int span})> _place(int columns) {
    final order = [for (var i = 0; i < children.length; i++) i];
    final at = wide;
    var span = math.min(_pair, columns);
    if (at != null && at >= 0 && at < order.length && span == _pair) {
      if (at % columns == columns - 1) {
        if (at + 1 < order.length) {
          order[at] = at + 1;
          order[at + 1] = at;
        } else {
          span = 1;
        }
      }
    }
    var cell = 0;
    return [
      for (final child in order)
        (() {
          final wideHere = child == at ? span : 1;
          final place = (
            child: child,
            row: cell ~/ columns,
            column: cell % columns,
            span: wideHere,
          );
          cell += wideHere;
          return place;
        })(),
    ];
  }
}
