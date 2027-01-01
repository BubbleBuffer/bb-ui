// Parts the pages of a site share: the surface of a panel, the first words
// beside a side panel, and pictures in rows.

import 'dart:ui' show SemanticsRole;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/text_link.dart';
import '../chat/transcript/markdown.dart';
import '../foundation/pressable.dart';
import '../layout/layout.dart';
import '../layout/width_rows.dart';
import '../tokens.dart';
import 'page_data.dart';
import 'page_frame.dart';
import 'page_text.dart';

/// How much of the tint shows in a panel's surface.
const _tintLight = .5, _tintDark = .15;

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// The date of a post or another page: "28 December 2026", or "28 December"
/// without the year.
String pageDate(DateTime date, {bool year = true}) =>
    '${date.day} ${_months[date.month - 1]}${year ? ' ${date.year}' : ''}';

/// The colour of a panel or a card in [tint].
Color pagePanelColor(BuildContext context, {Color? tint}) {
  final c = context.colors;
  return tint == null
      ? c.bgPrimary
      : Color.lerp(c.bgPrimary, tint, c.dark ? _tintDark : _tintLight)!;
}

/// The surface of a panel or a card in [tint], with its border and corners.
BoxDecoration pagePanel(BuildContext context, {Color? tint}) {
  final c = context.colors;
  return BlockDecoration(
    color: pagePanelColor(context, tint: tint),
    borderRadius: context.shape.panel,
    border: Border.all(color: c.edge, width: Stroke.regular),
  );
}

/// [words] with [cover] beside them from the expanded room, below them
/// otherwise.
class PageCover extends StatelessWidget {
  const PageCover({
    super.key,
    required this.words,
    required this.cover,
    required this.alt,
    this.semanticCover = true,
    this.window,
  });
  final Widget words;
  final PagePicture? cover;
  final String alt;

  /// Whether a screen reader says what the cover shows.
  final bool semanticCover;

  /// The shape of the cover's window; the picture's own shape when null.
  final double? window;

  @override
  Widget build(BuildContext context) {
    final cover = this.cover;
    if (cover == null) return words;
    final image = PageImage(cover, alt, window: window);
    final shown = semanticCover ? image : ExcludeSemantics(child: image);
    final beside = context.sizeClass.atLeast(SizeClass.expanded);
    return beside
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: words),
              const Gap(Space.xxl),
              Expanded(child: shown),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [words, const Gap(Space.xl), shown],
          );
  }
}

/// The first words of a page, at lead size, and a [side] panel beside them or
/// below them, as wide as the project page's facts.
class PageOpening extends StatelessWidget {
  const PageOpening(this.text, this.side, {super.key, required this.compact});
  final String? text;

  /// Builds the side panel; told whether it stands beside the words.
  final Widget Function(bool beside)? side;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    final beside =
        text != null && context.sizeClass.atLeast(SizeClass.expanded);
    final panel = side?.call(beside);
    // One Flex both ways, so that a link keeps the focus.
    return Padding(
      padding: EdgeInsets.only(top: compact ? Space.xl : Space.xxl + Space.sm),
      child: Flex(
        direction: beside ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: beside
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.stretch,
        mainAxisSize: beside ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (text case final text?)
            Expanded(
              flex: beside ? 1 : 0,
              child: LeanMarkdownRenderer(
                body: PageType.lead.style(ink, compact: compact),
              ).build(context, text, onLinkTap: pageLinkTap(context)),
            ),
          if (panel case final panel?)
            Padding(
              padding: beside
                  ? const EdgeInsets.only(left: Space.xxl)
                  : EdgeInsets.only(top: text == null ? 0 : Space.xl),
              child: SizedBox(
                width: beside ? PageSizes.facts : null,
                child: panel,
              ),
            ),
        ],
      ),
    );
  }
}

/// Pictures in rows of one height, as many in a row as stay large enough.
class PageGallery extends StatelessWidget {
  const PageGallery(this.all, this.pictures, {super.key});
  final List<({String src, String alt})> all;
  final Map<String, PagePicture> pictures;

  @override
  Widget build(BuildContext context) {
    final found = [
      for (final (:src, :alt) in all)
        if (pictures[src] case final picture?) (picture, alt),
    ];
    final plan = _PicturePlan([
      for (final (picture, _) in found) picture.size.aspectRatio,
    ]);
    return WidthRows(
      plan: plan,
      gap: Space.lg,
      runGap: Space.lg,
      level: false,
      children: [for (final (picture, alt) in found) PageImage(picture, alt)],
    );
  }
}

/// Pictures share a row while it stays [PageSizes.pictureRow] high.
@immutable
class _PicturePlan extends RowPlan {
  const _PicturePlan(this.shapes);

  /// The width of each picture as a share of its height.
  final List<double> shapes;

  /// Shares are whole numbers.
  static const _fine = 1000;

  @override
  List<List<int>> rows(double room) {
    final rows = <List<int>>[];
    var width = 0.0;
    for (final (i, shape) in shapes.indexed) {
      final gaps = rows.isEmpty ? 0 : rows.last.length * Space.lg;
      if (rows.isNotEmpty &&
          (room - gaps) / (width + shape) >= PageSizes.pictureRow) {
        rows.last.add(i);
        width += shape;
      } else {
        rows.add([i]);
        width = shape;
      }
    }
    return rows;
  }

  @override
  int share(int child) => (shapes[child] * _fine).round();

  @override
  bool operator ==(Object other) =>
      other is _PicturePlan && listEquals(other.shapes, shapes);

  @override
  int get hashCode => Object.hashAll(shapes);
}

/// A picture with a border and the panel's corners, at the shape of its
/// measures; a tall one alone stays within the window.
///
/// With [window], it fills the width in a window of that shape instead,
/// cropped to show its top.
class PageImage extends StatelessWidget {
  const PageImage(this.picture, this.alt, {super.key, this.window});
  final PagePicture picture;
  final String alt;

  /// The shape of the window to fill, or null for the picture's own shape.
  final double? window;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final corners = context.shape.panel;
    final window = this.window;
    if (window != null) {
      return Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: AspectRatio(
          aspectRatio: window,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BlockDecoration(
              borderRadius: corners,
              border: Border.all(color: c.edge, width: Stroke.regular),
            ),
            child: BlockClip(
              borderRadius: corners,
              child: PageShot(picture, alt, alignment: Alignment.topCenter),
            ),
          ),
        ),
      );
    }
    final shape = picture.size.aspectRatio;
    return Align(
      alignment: Alignment.topCenter,
      heightFactor: 1,
      child: ConstrainedBox(
        // A tall one alone in its row stays within the window.
        constraints: BoxConstraints(
          maxWidth: shape < 1 ? PageSizes.picture * shape : double.infinity,
        ),
        child: AspectRatio(
          aspectRatio: shape,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BlockDecoration(
              borderRadius: corners,
              border: Border.all(color: c.edge, width: Stroke.regular),
            ),
            child: BlockClip(
              borderRadius: corners,
              child: PageShot(picture, alt),
            ),
          ),
        ),
      ),
    );
  }
}

/// The picture of a [PageImage] itself, the dark one on a dark page, filling
/// the box it is given.
class PageShot extends StatelessWidget {
  const PageShot(
    this.picture,
    this.alt, {
    super.key,
    this.alignment = Alignment.center,
  });
  final PagePicture picture;
  final String alt;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Image(
    image: context.colors.dark ? picture.dark ?? picture.image : picture.image,
    fit: BoxFit.cover,
    alignment: alignment,
    semanticLabel: alt,
  );
}

/// A heading a page's contents list links to, with its place on the page.
class PageHeading {
  PageHeading(this.label, {this.level = sectionHeadingLevel, String? id})
    : id = id ?? pageSlug(label);

  /// The name of the heading as a part of the page.
  final String id;

  final String label;
  final int level;
  final GlobalKey key = GlobalKey();
  final FocusNode focus = FocusNode(debugLabel: 'page heading');
  void dispose() => focus.dispose();
}

const _contentsLabel = 'On this page';

/// The "On this page" list of a page's [headings], as [PostPage] and
/// [WikiPage] show it. With [landmark] it is a navigation of its own.
class PageContents extends StatelessWidget {
  const PageContents(
    this.headings, {
    super.key,
    required this.compact,
    this.landmark = false,
  });
  final List<PageHeading> headings;
  final bool compact;
  final bool landmark;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    final quiet = context.colors.textSecondary;
    final body = PageType.body.style(ink, compact: compact);
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _contentsLabel,
          style: PageType.note.style(
            ink,
            compact: compact,
            weight: Weight.strong,
          ),
        ),
        const Gap(Space.xxs),
        ScrollSpy(
          headings,
          builder: (heading, current, go) => TextLink.action(
            heading.label,
            intent: Run(go),
            style: body.copyWith(color: current ? ink : quiet),
            quiet: true,
            selected: current,
          ),
        ),
      ],
    );
    if (!landmark) return list;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.navigation,
      label: _contentsLabel,
      child: list,
    );
  }
}

/// The links to the [parts] of a page, one below the other, the one to the part
/// being read told that it is current: the last whose top has passed [line]
/// below the top of what scrolls it, or the last of all once that is at its
/// end. [builder] draws each, and is handed what scrolls to its part and gives
/// that the focus.
///
/// The web compiler has a form of its own for it, so [builder] may change only
/// how a link looks by whether it is current.
class ScrollSpy extends StatefulWidget {
  const ScrollSpy(
    this.parts, {
    super.key,
    this.line = Space.xxl,
    required this.builder,
  });
  final List<PageHeading> parts;
  final double line;
  final Widget Function(PageHeading part, bool current, VoidCallback go)
  builder;

  @override
  State<ScrollSpy> createState() => _ScrollSpyState();
}

class _ScrollSpyState extends State<ScrollSpy> {
  int? _active;
  ScrollPosition? _position;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _attach());
  }

  @override
  void didUpdateWidget(ScrollSpy oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _attach());
  }

  @override
  void dispose() {
    _position?.removeListener(_measure);
    super.dispose();
  }

  void _attach() {
    if (!mounted) return;
    final parts = widget.parts;
    if (parts.isEmpty) return;
    BuildContext? context;
    for (final heading in parts) {
      context = heading.key.currentContext;
      if (context != null) break;
    }
    if (context == null) return;
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _position) {
      _position?.removeListener(_measure);
      _position = position;
      _position?.addListener(_measure);
    }
    _measure();
  }

  void _measure() {
    if (!mounted) return;
    final parts = widget.parts;
    if (parts.isEmpty) return;
    BuildContext? context;
    for (final heading in parts) {
      context = heading.key.currentContext;
      if (context != null) break;
    }
    if (context == null) return;
    final scrollable = Scrollable.maybeOf(context);
    final viewport = scrollable?.context.findRenderObject();
    if (scrollable == null || viewport is! RenderBox) return;
    final line = viewport.localToGlobal(Offset.zero).dy + widget.line;
    var active = 0;
    for (final (index, heading) in parts.indexed) {
      final box = heading.key.currentContext?.findRenderObject();
      if (box is! RenderBox) continue;
      if (box.localToGlobal(Offset.zero).dy <= line) active = index;
    }
    final position = scrollable.position;
    if (position.pixels >= position.maxScrollExtent - 1) {
      active = parts.length - 1;
    }
    if (active != _active) setState(() => _active = active);
  }

  void _go(PageHeading heading) {
    final target = heading.key.currentContext;
    if (target == null) return;
    final scroll = Scrollable.ensureVisible(
      target,
      duration: Motion.of(context).standard,
      curve: Motion.ease,
    );
    heading.focus.requestFocus();
    // A touch tap focuses the button it lands on; give the heading the focus
    // once the scroll has settled.
    scroll.then((_) {
      if (heading.key.currentContext != null) heading.focus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (index, part) in widget.parts.indexed)
        widget.builder(part, index == (_active ?? 0), () => _go(part)),
    ],
  );
}

/// A neighbour of a page: its label and its title, the whole card a link.
class PageEndCard extends StatelessWidget {
  const PageEndCard(this.label, this.link, {super.key, required this.compact});
  final String label;
  final PageLink link;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = c.textPrimary;
    return Pressable(
      intent: OpenLinkIntent(link.uri),
      control: PageEndCard,
      label: link.label,
      linkUrl: link.uri,
      borderRadius: context.shape.panel,
      background: c.bgPrimary,
      border: Border.all(color: c.edge, width: Stroke.regular),
      padding: EdgeInsets.all(
        compact ? Space.lg + Space.hair : Space.xl - Space.hair,
      ),
      builder: (context, state) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: PageType.note.style(
              ink,
              compact: compact,
              weight: Weight.strong,
            ),
          ),
          const Gap(Space.xs),
          Text(
            link.label,
            style: PageType.name
                .style(ink, compact: compact)
                .copyWith(
                  decoration: TextDecoration.underline,
                  decorationColor: c.accent,
                  decorationThickness: Stroke.bold,
                ),
          ),
        ],
      ),
    );
  }
}

/// A Markdown pipe table, drawn with the kit's table and type, its cells
/// carrying inline Markdown.
class PageTableBlock extends StatelessWidget {
  const PageTableBlock(
    this.table, {
    super.key,
    required this.compact,
    this.onLinkTap,
  });
  final PageTable table;
  final bool compact;
  final ValueChanged<String>? onLinkTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = c.textPrimary;
    final body = PageType.body.style(ink, compact: compact);
    final strong = PageType.body.style(
      ink,
      compact: compact,
      weight: Weight.strong,
    );
    TextAlign align(PageColumnAlign a) => switch (a) {
      PageColumnAlign.center => TextAlign.center,
      PageColumnAlign.end => TextAlign.end,
      PageColumnAlign.start => TextAlign.start,
    };
    Widget cell(String text, TextStyle style, PageColumnAlign a) => Padding(
      padding: const EdgeInsets.all(Space.sm),
      child: MarkdownText(
        text,
        style: style,
        onLinkTap: onLinkTap,
        textAlign: align(a),
      ),
    );
    return Table(
      // Each cell is as tall as its row, which changes nothing to see. Flutter's
      // table places a shorter cell's Semantics node a row's height too low.
      defaultVerticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
      columnWidths: {
        for (var i = 0; i < table.header.length; i++)
          i: const FlexColumnWidth(),
      },
      children: [
        TableRow(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: c.border, width: Stroke.regular),
            ),
          ),
          children: [
            for (var i = 0; i < table.header.length; i++)
              cell(
                table.header[i],
                strong,
                i < table.align.length ? table.align[i] : PageColumnAlign.start,
              ),
          ],
        ),
        for (final (r, row) in table.rows.indexed)
          TableRow(
            decoration: r == table.rows.length - 1
                ? null
                : BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: c.borderSubtle,
                        width: Stroke.hair,
                      ),
                    ),
                  ),
            children: [
              for (var i = 0; i < table.header.length; i++)
                cell(
                  i < row.length ? row[i] : '',
                  body,
                  i < table.align.length
                      ? table.align[i]
                      : PageColumnAlign.start,
                ),
            ],
          ),
      ],
    );
  }
}
