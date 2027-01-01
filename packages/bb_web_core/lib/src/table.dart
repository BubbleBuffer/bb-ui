// Table as a CSS grid that a screen reader hears as a table, as Flutter's
// semantics say it: each row takes the table's columns as its own.
import 'foundation.dart';
import 'framework.dart';
import 'node.dart';
import 'painting.dart';
import 'ui.dart';
import 'widgets.dart';

sealed class TableColumnWidth {
  const TableColumnWidth();
}

/// As wide as the widest cell.
class IntrinsicColumnWidth extends TableColumnWidth {
  const IntrinsicColumnWidth();
}

/// A share of the room the other columns leave.
class FlexColumnWidth extends TableColumnWidth {
  const FlexColumnWidth([this.value = 1]);
  final double value;
}

class FixedColumnWidth extends TableColumnWidth {
  const FixedColumnWidth(this.value);
  final double value;
}

/// A fraction of the table's width.
class FractionColumnWidth extends TableColumnWidth {
  const FractionColumnWidth(this.value);
  final double value;
}

enum TableCellVerticalAlignment {
  top,
  middle,
  bottom,
  baseline,
  fill,
  intrinsicHeight,
}

class TableRow {
  const TableRow({this.key, this.decoration, this.children = const []});
  final LocalKey? key;
  final Decoration? decoration;
  final List<Widget> children;
}

class Table extends StatelessWidget {
  const Table({
    super.key,
    this.children = const [],
    this.columnWidths,
    this.defaultColumnWidth = const FlexColumnWidth(),
    this.defaultVerticalAlignment = TableCellVerticalAlignment.top,
  });
  final List<TableRow> children;
  final Map<int, TableColumnWidth>? columnWidths;
  final TableColumnWidth defaultColumnWidth;
  final TableCellVerticalAlignment defaultVerticalAlignment;

  @override
  Widget build(BuildContext context) {
    final columns = children.isEmpty ? 0 : children.first.children.length;
    var shares = false;
    final tracks = [
      for (var i = 0; i < columns; i++)
        switch (columnWidths?[i] ?? defaultColumnWidth) {
          IntrinsicColumnWidth() => 'auto',
          FlexColumnWidth(:final value) => () {
            shares = true;
            return 'minmax(0,${cssNum(value)}fr)';
          }(),
          FixedColumnWidth(:final value) => px(value),
          FractionColumnWidth(:final value) => '${cssNum(value * 100)}%',
        },
    ];
    final align = switch (defaultVerticalAlignment) {
      TableCellVerticalAlignment.top => 'start',
      TableCellVerticalAlignment.middle => 'center',
      TableCellVerticalAlignment.bottom => 'end',
      TableCellVerticalAlignment.baseline => 'baseline',
      TableCellVerticalAlignment.fill ||
      TableCellVerticalAlignment.intrinsicHeight => 'stretch',
    };
    return Dom(
      fill: shares,
      attrs: const {'role': 'table'},
      css: {'display': 'grid', 'grid-template-columns': tracks.join(' ')},
      children: [
        for (final row in children)
          Dom(
            key: row.key,
            attrs: const {'role': 'row'},
            css: {
              'display': 'grid',
              'grid-template-columns': 'subgrid',
              'grid-column': '1 / -1',
              'align-items': align,
              if (row.decoration != null) ...{
                'position': 'relative',
                'isolation': 'isolate',
              },
            },
            children: [
              // Painted under the cells and taking no room, as in Flutter.
              if (row.decoration case final decoration?)
                Dom(
                  attrs: const {'aria-hidden': 'true', 'data-tight': ''},
                  css: const {
                    'position': 'absolute',
                    'inset': '0',
                    'z-index': '-1',
                    'pointer-events': 'none',
                  },
                  children: [DecoratedBox(decoration: decoration)],
                ),
              for (final cell in row.children)
                Dom(attrs: const {'role': 'cell'}, children: [cell]),
            ],
          ),
      ],
    );
  }
}

/// As wide as its widest part: a column that stretches is that already.
class IntrinsicWidth extends StatelessWidget {
  const IntrinsicWidth({super.key, this.child});
  final Widget? child;
  @override
  Widget build(BuildContext context) =>
      Dom(passes: false, attrs: const {'data-tight': ''}, children: [?child]);
}
