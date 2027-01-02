// The parts of a note's blocks that a page builds otherwise than an app: a list,
// a fold, code, a table, columns, an image and a line of the contents.

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../code/code_rows.dart';
import '../code/code_scope.dart';
import '../code/code_text.dart';
import '../foundation/pressable.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'note_data.dart';
import 'note_text.dart';

/// The box of a block's line: its wash, and the room inside it.
class NoteRow extends StatelessWidget {
  const NoteRow({
    super.key,
    this.fill,
    this.padded = true,
    required this.child,
  });
  final Color? fill;

  /// Whether the line has room above and below, as a line of words has.
  final bool padded;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final pad = !padded
        ? 0.0
        : context.touch
        ? NoteSizes.touchPad
        : NoteSizes.pad;
    final fill = this.fill;
    final line = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: fill == null ? Layout.blockPaddingX : Space.md,
        vertical: pad,
      ),
      child: child,
    );
    if (fill == null) return line;
    // The fill keeps to the column, as a callout's box does, and its words
    // stand inside it.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Layout.blockPaddingX),
      child: DecoratedBox(
        decoration: BlockDecoration(
          color: fill,
          borderRadius: context.shape.ctl,
        ),
        child: line,
      ),
    );
  }
}

/// One item of a [NoteList].
class NoteListItem {
  const NoteListItem({
    required this.marker,
    required this.body,
    this.check,
    this.fill,
    this.below,
  });
  final Widget marker;
  final Widget body;

  /// What the marker says to a screen reader, where it is a check box. A bullet
  /// or a number says nothing: the list says them itself.
  final ({String label, bool checked})? check;
  final Color? fill;

  /// The blocks below the item.
  final Widget? below;

  /// Between the marker's column and the words: a check box fills more of its
  /// column than a bullet does.
  double get gap => check == null ? Space.hair : NoteSizes.checkboxSpace;
}

/// Bulleted items, numbered items or to-dos that follow each other.
class NoteList extends StatelessWidget {
  const NoteList({
    super.key,
    required this.items,
    this.ordered = false,
    required this.start,
  });
  final List<NoteListItem> items;
  final bool ordered;

  /// The number of the first item.
  final int start;

  @override
  Widget build(BuildContext context) => Semantics(
    role: SemanticsRole.list,
    explicitChildNodes: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in items)
          Semantics(
            role: SemanticsRole.listItem,
            container: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: Layout.blockRowGap / 2,
                  ),
                  child: NoteRow(
                    fill: item.fill,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        item.check != null
                            ? item.marker
                            : ExcludeSemantics(child: item.marker),
                        Gap(item.gap),
                        Expanded(child: item.body),
                      ],
                    ),
                  ),
                ),
                ?item.below,
              ],
            ),
          ),
      ],
    ),
  );
}

/// A line that folds the blocks below it away. It starts as [open] says and
/// asks [onToggle] for the other; a page's `details` does that by itself.
class NoteToggle extends StatelessWidget {
  const NoteToggle({
    super.key,
    required this.head,
    required this.line,
    required this.open,
    required this.onToggle,
    this.fill,
    this.below,
  });
  final Widget head;

  /// The height of the head's first line, which the mark stands beside.
  final double line;
  final bool open;
  final VoidCallback onToggle;
  final Color? fill;
  final Widget? below;

  static const _quarter = .25;

  /// A mark that points to the words; a quarter turn more points below them.
  Widget mark(BuildContext context) => Icon20(
    Ico.chevronRight,
    size: IconSize.sm,
    color: context.colors.iconPrimary,
  );

  /// The head behind its mark.
  Widget row(Widget mark) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: NoteSizes.marker,
        height: line,
        child: Center(child: mark),
      ),
      const Gap(Space.xxs),
      Expanded(child: head),
    ],
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: Layout.blockRowGap / 2),
        child: NoteRow(
          fill: fill,
          child: Pressable(
            intent: Run(onToggle),
            control: NoteToggle,
            expanded: open,
            radius: Radii.sm,
            builder: (context, state) => row(
              AnimatedRotation(
                turns: open ? _quarter : 0,
                duration: Motion.of(context).fast,
                curve: Motion.ease,
                child: mark(context),
              ),
            ),
          ),
        ),
      ),
      TweenAnimationBuilder<double>(
        tween: Tween(end: open ? 1 : 0),
        duration: Motion.of(context).fast,
        curve: Motion.ease,
        // Closed, what is below is not built: nothing there is read or focused.
        builder: (context, shown, child) => shown == 0
            ? const SizedBox.shrink()
            : ClipRect(
                // Open, what reaches past the edge, as a wash does, is whole.
                clipBehavior: shown < 1 ? Clip.hardEdge : Clip.none,
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: shown,
                  child: child,
                ),
              ),
        child: below,
      ),
    ],
  );
}

/// A code block's text: its spaces kept and its long lines scrolled sideways,
/// coloured where a [CodeLanguages] above knows the language.
class NoteCode extends StatelessWidget {
  const NoteCode(this.text, {super.key, this.language});
  final String text;
  final String? language;

  /// The [words] as they are drawn.
  Widget drawn(BuildContext context, String words) {
    final found = CodeLanguages.find(context, language);
    // A page keeps code at the size it has in an app, smaller than the page's
    // words, so that a long line of code still fits the sheet.
    final style = ts(
      context.colors.page ? TypeScale.pointer.code : context.type.code,
      context.colors.textPrimary,
      mono: true,
    );
    return found == null
        ? Text(words, style: style, softWrap: false)
        : CodeText(words, language: found, style: style);
  }

  @override
  Widget build(BuildContext context) =>
      _Sideways(child: drawn(context, CodeRows.spaced(text)));
}

/// What may be wider than its room: it scrolls sideways, and fades out at an
/// edge that cuts it off.
class _Sideways extends StatefulWidget {
  const _Sideways({required this.child});
  final Widget child;

  @override
  State<_Sideways> createState() => _SidewaysState();
}

class _SidewaysState extends State<_Sideways> {
  /// How long the fade at either edge is: none where nothing is cut off.
  var _left = 0.0, _right = 0.0;

  static const _half = .5;

  bool _heard(ScrollMetrics at) {
    // Columns that share a room can add up to a hair over it, which is no cut.
    double fade(double cut) =>
        cut > precisionErrorTolerance ? math.min(cut, NoteSizes.cutFade) : 0;
    final left = fade(at.extentBefore);
    final right = fade(at.extentAfter);
    if (left != _left || right != _right) {
      setState(() {
        _left = left;
        _right = right;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    final none = ink.withValues(alpha: 0);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _heard(n.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => _heard(n.metrics),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) {
            final left = math.min(_left / bounds.width, _half);
            final right = math.min(_right / bounds.width, _half);
            return LinearGradient(
              colors: [
                if (left > 0) none else ink,
                ink,
                ink,
                if (right > 0) none else ink,
              ],
              stops: [0, left, 1 - right, 1],
            ).createShader(bounds);
          },
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// A table of styled cells, each column as wide as its words ask for, up to
/// [NoteSizes.tableColumnMost]. The columns share what room is to spare; where
/// there is too little, they wrap down to their longest words, and past that
/// the table scrolls sideways.
class NoteTableView extends StatelessWidget {
  const NoteTableView(this.table, {super.key, this.onLinkTap});
  final NoteTable table;
  final ValueChanged<String>? onLinkTap;

  /// The words of the cell in column [column], of the head or not.
  Widget words(
    BuildContext context,
    NoteCell cell,
    int column, {
    required bool head,
  }) {
    final style = ts(context.type.body, context.colors.textPrimary);
    final align = column < table.align.length
        ? table.align[column]
        : NoteAlign.start;
    return NoteText(
      cell,
      style: head ? style.withWeight(Weight.strong) : style,
      onLinkTap: onLinkTap,
      align: switch (align) {
        NoteAlign.start => TextAlign.start,
        NoteAlign.center => TextAlign.center,
        NoteAlign.end => TextAlign.end,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final columns = table.columns;
    if (columns == 0) return const SizedBox.shrink();
    final line = BorderSide(color: colors.borderSubtle, width: Stroke.hair);
    TableRow row(List<NoteCell> cells, int at, {bool head = false}) => TableRow(
      decoration: head ? BoxDecoration(color: colors.bgSecondary) : null,
      children: [
        for (var i = 0; i < columns; i++)
          // Says itself that it is a cell: a table that has to say it for a
          // cell wider than what is left of it puts it twice as far right.
          TableCell(
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  left: i > 0 ? line : BorderSide.none,
                  top: at > 0 ? line : BorderSide.none,
                ),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: Space.md,
                vertical: Space.xs,
              ),
              child: words(
                context,
                i < cells.length ? cells[i] : const [],
                i,
                head: head,
              ),
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) => _Sideways(
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: Container(
            decoration: BlockDecoration(
              borderRadius: Radii.uneven(Radii.sm),
              border: Border.all(color: colors.border, width: Stroke.hair),
            ),
            // The least width it is given is the room the columns share.
            child: LayoutBuilder(
              // Cut as the outline is, just inside it, or the head's fill
              // would stand past a cut corner.
              builder: (context, room) => BlockClip(
                borderRadius: Radii.uneven(Radii.sm - Stroke.hair / 2),
                child: Table(
                  // A cell is as high as its row, for the line beside it.
                  defaultVerticalAlignment:
                      TableCellVerticalAlignment.intrinsicHeight,
                  columnWidths: {
                    for (var i = 0; i < columns; i++)
                      i: _ReadingColumn(
                        i,
                        room.minWidth,
                        headed: table.head.isNotEmpty,
                      ),
                  },
                  children: [
                    if (table.head.isNotEmpty) row(table.head, 0, head: true),
                    for (final (i, cells) in table.rows.indexed)
                      row(cells, i + (table.head.isEmpty ? 0 : 1)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How wide each column of a table is in [room]. [rows] are the table's, the
/// head's first where [headed], each cell by the width it takes on one line;
/// [words] is each column's longest word. Where every cell fits on one line,
/// each does. Else no column is narrower than its longest word, nor than its
/// head while all of those fit, and the room left goes first to keeping as
/// many rows as it can on one line, then to what still wraps.
List<double> noteColumnWidths(
  List<List<double>> rows,
  List<double> words,
  double room, {
  required bool headed,
}) {
  const cap = NoteSizes.tableColumnMost;
  double sum(List<double> widths) => widths.fold(0, (a, b) => a + b);
  final columns = [for (var i = 0; i < words.length; i++) i];
  final whole = [
    for (final i in columns)
      rows.fold(0.0, (wide, row) => math.max(wide, row[i])),
  ];
  final wholeSum = sum(whole);
  if (room >= wholeSum) {
    return [for (final wide in whole) wide * room / wholeSum];
  }
  final least = [for (final word in words) math.min(word, cap)];
  if (room <= sum(least)) return least;
  final most = [for (final wide in whole) math.min(wide, cap)];
  final mostSum = sum(most);
  if (room >= mostSum) {
    // Only what is wider than a column may be wraps, and takes the rest.
    final over = wholeSum - mostSum;
    return [
      for (final i in columns)
        most[i] + (whole[i] - most[i]) * (room - mostSum) / over,
    ];
  }
  final heads = [
    for (final i in columns)
      headed && rows.first[i] <= cap
          ? math.max(least[i], rows.first[i])
          : least[i],
  ];
  final got = sum(heads) <= room ? heads : [...least];
  var spare = room - sum(got);
  // The row that costs least to keep on one line, as long as one can be paid.
  final wrapping = [
    for (final row in rows)
      if (columns.every((i) => row[i] <= cap)) row,
  ];
  double cost(List<double> row) =>
      columns.fold(0, (all, i) => all + math.max(0, row[i] - got[i]));
  while (wrapping.isNotEmpty) {
    var next = wrapping.first, least = cost(next);
    for (final row in wrapping.skip(1)) {
      final c = cost(row);
      if (c < least) (next, least) = (row, c);
    }
    if (least > spare) break;
    wrapping.remove(next);
    spare -= least;
    for (final i in columns) {
      got[i] = math.max(got[i], next[i]);
    }
  }
  final more = mostSum - sum(got);
  return [for (final i in columns) got[i] + (most[i] - got[i]) * spare / more];
}

/// One column of a table that shares [room] as [noteColumnWidths] says.
class _ReadingColumn extends TableColumnWidth {
  const _ReadingColumn(this.column, this.room, {required this.headed});
  final int column;
  final double room;

  /// Whether a column's first cell is its head.
  final bool headed;

  @override
  double minIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      _width(cells);

  @override
  double maxIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      _width(cells);

  // A column's share hangs on all the others, so each measures the table.
  double _width(Iterable<RenderBox> cells) {
    if (cells.isEmpty) return 0;
    final table = cells.first.parent! as RenderTable;
    final rows = [
      for (var y = 0; y < table.rows; y++) List.filled(table.columns, 0.0),
    ];
    final words = List.filled(table.columns, 0.0);
    for (var i = 0; i < table.columns; i++) {
      for (final (y, cell) in table.column(i).indexed) {
        // A little over: words in exactly their own width can still wrap.
        words[i] = math.max(
          words[i],
          cell.getMinIntrinsicWidth(double.infinity) + NoteSizes.tableSlack,
        );
        rows[y][i] =
            cell.getMaxIntrinsicWidth(double.infinity) + NoteSizes.tableSlack;
      }
    }
    return noteColumnWidths(rows, words, room, headed: headed)[column];
  }
}

/// Columns side by side where each has room, one below another elsewhere.
class NoteColumns extends StatelessWidget {
  const NoteColumns(this.columns, {super.key});
  final List<Widget> columns;

  /// The least width at which they stand side by side.
  double get least =>
      columns.length * NoteSizes.column +
      (columns.length - 1) * NoteSizes.columnGap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => constraints.maxWidth < least
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: columns,
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: NoteSizes.columnGap,
            children: [for (final column in columns) Expanded(child: column)],
          ),
  );
}

/// An image in the middle of the column, [width] percent of it wide and with
/// its own proportions.
class NoteImage extends StatelessWidget {
  const NoteImage(
    this.url, {
    super.key,
    this.image,
    this.width,
    required this.label,
    this.caption,
  });
  final String url;

  /// What draws it in an app, where that is not the address as it is.
  final ImageProvider? image;
  final int? width;

  /// What a screen reader says of it.
  final String label;

  /// What stands under it, from its left edge and no wider than it.
  final Widget? caption;

  static const _whole = 100;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final column = constraints.maxWidth;
      final wanted = column * (width ?? _whole) / _whole;
      return Align(
        child: SizedBox(
          width: math.min(column, math.max(NoteSizes.imageLeast, wanted)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              BlockClip(
                borderRadius: Radii.uneven(Radii.lg),
                child: Image(
                  image: image ?? NetworkImage(url),
                  fit: BoxFit.fitWidth,
                  semanticLabel: label,
                  errorBuilder: (context, error, stack) => Text(
                    label,
                    style: ts(
                      context.type.ui,
                      context.colors.textTertiary,
                      weight: Weight.regular,
                    ),
                  ),
                ),
              ),
              ?caption,
            ],
          ),
        ),
      );
    },
  );
}

/// The small picture of the app a note comes from, beside the app's name.
class NoteMark extends StatelessWidget {
  const NoteMark(this.url, {super.key, this.image});
  final String url;

  /// What draws it in an app, where that is not the address as it is.
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) => Image(
    image: image ?? NetworkImage(url),
    width: IconSize.sm.px,
    height: IconSize.sm.px,
    // The name beside it says what it is.
    excludeFromSemantics: true,
    errorBuilder: (context, error, stack) => const SizedBox.shrink(),
  );
}

/// A line of the table of contents that leads to the heading [id].
class NoteTocLink extends StatelessWidget {
  const NoteTocLink(this.id, {super.key, required this.child});
  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
