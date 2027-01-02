// A note's blocks, as the app shows them, to be read.

import 'dart:ui' show SemanticsRole;

import 'package:flutter/semantics.dart' show SemanticsTag;
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../chat/shared/row_parts.dart' show formatBytes;
import '../choices/stacks_checkbox.dart';
import '../foundation/pressable.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'note_data.dart';
import 'note_parts.dart';
import 'note_text.dart';

/// A note's blocks, one below another.
///
/// A link is sent to [onLinkTap], or else as an [OpenLinkIntent]; on a web page
/// it is a link to its address. Toggles start closed. Check boxes only show.
class NoteBlocks extends StatefulWidget {
  const NoteBlocks(this.blocks, {super.key, this.onLinkTap, this.imageOf});
  final List<NoteBlock> blocks;
  final ValueChanged<String>? onLinkTap;

  /// What draws the image at an address, where an app has its own way.
  final ImageProvider Function(String url)? imageOf;

  @override
  State<NoteBlocks> createState() => _NoteBlocksState();
}

/// A heading, for the table of contents: where it is, and the toggles that
/// have to open to show it.
class _Heading {
  const _Heading(this.path, this.id, this.level, this.text, this.folds);
  final String path, id, text;
  final int level;
  final List<String> folds;
}

/// The number a second heading of the same words takes.
const _second = 2;

/// How far in the marks of lists come round again: a disc, a ring and a square;
/// a number, a letter and a roman figure.
const _marks = 3, _letterMarks = 1, _romanMarks = 2;

const _latin = 26;

const _romans = [
  (1000, 'm'),
  (900, 'cm'),
  (500, 'd'),
  (400, 'cd'),
  (100, 'c'),
  (90, 'xc'),
  (50, 'l'),
  (40, 'xl'),
  (10, 'x'),
  (9, 'ix'),
  (5, 'v'),
  (4, 'iv'),
  (1, 'i'),
];

/// The highest number written in roman figures.
const _lastRoman = 3999;

/// The number [n] as a list [depth] levels in writes it.
String _numeral(int n, int depth) {
  var written = '$n';
  if (n > 0 && depth % _marks == _letterMarks) {
    final letters = <int>[];
    for (var rest = n; rest > 0; rest = (rest - 1) ~/ _latin) {
      final code = 'a'.codeUnitAt(0) + (rest - 1) % _latin;
      letters.insert(0, code);
    }
    written = String.fromCharCodes(letters);
  } else if (n > 0 && n <= _lastRoman && depth % _marks == _romanMarks) {
    var rest = n;
    written = '';
    for (final (value, figure) in _romans) {
      while (rest >= value) {
        written += figure;
        rest -= value;
      }
    }
  }
  return '$written.';
}

String _plain(List<NoteSpan> spans) => [for (final s in spans) s.text].join();

String _join(String path, int index) =>
    path.isEmpty ? '$index' : '$path.$index';

/// What stands in a column of [NoteBlockKind.columns].
List<NoteBlock> _column(NoteBlock block) =>
    block.kind == NoteBlockKind.column ? block.children : [block];

/// The headings of [blocks] by where they are, each with an address of its own.
Map<String, _Heading> _headings(List<NoteBlock> blocks) {
  final found = <String, _Heading>{};
  final taken = <String>{};
  void look(List<NoteBlock> blocks, String path, List<String> folds) {
    for (final (i, block) in blocks.indexed) {
      final at = _join(path, i);
      final text = _plain(block.spans);
      if (block.kind.headingLevel case final level? when text.isNotEmpty) {
        final words = text
            .toLowerCase()
            .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
            .where((word) => word.isNotEmpty)
            .join('-');
        var id = words.isEmpty ? 'section' : words;
        for (var n = _second; !taken.add(id); n++) {
          id = '$words-$n';
        }
        found[at] = _Heading(at, id, level, text, folds);
      }
      if (block.kind == NoteBlockKind.columns) {
        for (final (j, column) in block.children.indexed) {
          look(_column(column), _join(at, j), folds);
        }
      } else {
        look(block.children, at, block.kind.folds ? [...folds, at] : folds);
      }
    }
  }

  look(blocks, '', const []);
  return found;
}

class _NoteBlocksState extends State<NoteBlocks> {
  /// The open toggles, by where they are.
  final _open = <String>{};
  final _keys = <String, GlobalKey>{};
  late var _found = _headings(widget.blocks);

  @override
  void didUpdateWidget(NoteBlocks old) {
    super.didUpdateWidget(old);
    if (identical(old.blocks, widget.blocks)) return;
    _found = _headings(widget.blocks);
  }

  /// Opens what the heading is folded into, and scrolls to it.
  Future<void> _show(_Heading heading) async {
    final motion = Motion.of(context);
    final closed = heading.folds.where((at) => !_open.contains(at)).toList();
    if (closed.isNotEmpty) {
      setState(() => _open.addAll(closed));
      await Future<void>.delayed(motion.standard);
    }
    final at = _keys[heading.path]?.currentContext;
    if (at == null || !at.mounted) return;
    await Scrollable.ensureVisible(
      at,
      duration: motion.standard,
      curve: Motion.ease,
    );
  }

  @override
  Widget build(BuildContext context) => _stack(_blocks(widget.blocks, '', 0));

  Widget _stack(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: children,
  );

  /// The blocks at [path], [depth] levels in. Items of a list that follow each
  /// other are one list.
  List<Widget> _blocks(List<NoteBlock> blocks, String path, int depth) {
    final made = <Widget>[];
    for (var i = 0; i < blocks.length;) {
      final kind = blocks[i].kind;
      final before = i > 0 ? blocks[i - 1].kind : null;
      // What follows columns would read as part of the one above it.
      final parted = before == NoteBlockKind.columns;
      Widget block;
      if (kind
          case NoteBlockKind.bulleted ||
              NoteBlockKind.numbered ||
              NoteBlockKind.todo) {
        var end = i + 1;
        while (end < blocks.length &&
            blocks[end].kind == kind &&
            blocks[end].start == null) {
          end++;
        }
        block = _list(blocks.sublist(i, end), i, path, depth);
        i = end;
      } else {
        block = _block(blocks[i], _join(path, i), depth);
        if (_roomBelow(blocks[i])) {
          // Two in a row share the room between them.
          final after = i > 0 && _roomBelow(blocks[i - 1]);
          block = Padding(
            padding: EdgeInsets.only(
              top: _boxed(kind) && !after ? NoteSizes.boxSpace : 0,
              bottom: NoteSizes.boxSpace,
            ),
            child: block,
          );
        }
        i++;
      }
      if (parted) {
        block = Padding(
          padding: const EdgeInsets.only(top: NoteSizes.boxSpace),
          child: block,
        );
      }
      made.add(block);
    }
    return made;
  }

  /// Whether a block of [kind] is a thing of its own rather than a line of
  /// words, which has more room around it.
  static bool _boxed(NoteBlockKind kind) => switch (kind) {
    NoteBlockKind.table ||
    NoteBlockKind.database ||
    NoteBlockKind.code ||
    NoteBlockKind.callout ||
    NoteBlockKind.quote ||
    NoteBlockKind.image ||
    NoteBlockKind.file ||
    NoteBlockKind.bookmark ||
    NoteBlockKind.page => true,
    _ => false,
  };

  /// Such a thing has that room above and below it. Columns have it below.
  static bool _roomBelow(NoteBlock block) =>
      _boxed(block.kind) || block.kind == NoteBlockKind.columns;

  Widget _below(List<NoteBlock> blocks, String path, int depth) => Padding(
    padding: const EdgeInsets.only(left: Layout.indent),
    child: _stack(_blocks(blocks, path, depth + 1)),
  );

  TextStyle get _body => ts(context.type.body, context.colors.textPrimary);

  TextStyle _headingStyle(int level) {
    final type = context.type;
    final role = [type.h1, type.h2, type.h3][level - 1];
    return tsDisplay(role, context.colors.textPrimary);
  }

  /// [style] in the colour a block was given for its words.
  TextStyle _inked(TextStyle style, NoteBlock block) {
    final color = block.color;
    return color == null || color.fill
        ? style
        : style.copyWith(color: context.colors.contentText(color.color));
  }

  /// The wash a block was given.
  Color? _fill(NoteBlock block) {
    final color = block.color;
    return color == null || !color.fill
        ? null
        : context.colors.contentFill(color.color);
  }

  static double _line(TextStyle style) => style.fontSize! * style.height!;

  NoteText _words(List<NoteSpan> spans, TextStyle style) =>
      NoteText(spans, style: style, onLinkTap: widget.onLinkTap);

  Widget _list(List<NoteBlock> items, int first, String path, int depth) {
    final kind = items.first.kind;
    final start = items.first.start ?? 1;
    return NoteList(
      ordered: kind == NoteBlockKind.numbered,
      start: start,
      items: [
        for (final (n, item) in items.indexed)
          () {
            var style = _inked(_body, item);
            if (kind == NoteBlockKind.todo && item.checked) {
              final quiet = context.colors.textTertiary;
              style = style.copyWith(
                color: quiet,
                decoration: TextDecoration.lineThrough,
                decorationColor: quiet,
              );
            }
            return NoteListItem(
              marker: _marker(item, start + n, depth, _line(style)),
              check: kind == NoteBlockKind.todo
                  ? (label: _plain(item.spans), checked: item.checked)
                  : null,
              fill: _fill(item),
              body: _words(item.spans, style),
              below: item.children.isEmpty
                  ? null
                  : _below(item.children, _join(path, first + n), depth),
            );
          }(),
      ],
    );
  }

  Widget _marker(NoteBlock item, int number, int depth, double line) {
    if (item.kind == NoteBlockKind.numbered) {
      return Container(
        constraints: const BoxConstraints(minWidth: NoteSizes.marker),
        height: line,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: Space.hair),
        child: Text(_numeral(number, depth), style: _inked(_body, item)),
      );
    }
    return SizedBox(
      width: NoteSizes.marker,
      height: line,
      child: Center(
        child: item.kind == NoteBlockKind.todo
            ? StacksCheckbox(
                checked: item.checked,
                size: NoteSizes.checkbox,
                intent: null,
                semanticLabel: _plain(item.spans),
              )
            : _bullet(depth),
      ),
    );
  }

  Widget _bullet(int depth) {
    final ink = context.colors.accent;
    // The round ones say their corners: a page draws them as a screen does.
    return switch (depth % _marks) {
      0 => Container(
        width: NoteSizes.disc,
        height: NoteSizes.disc,
        decoration: BoxDecoration(
          color: ink,
          borderRadius: BorderRadius.circular(NoteSizes.disc / 2),
        ),
      ),
      1 => Container(
        width: NoteSizes.ring + NoteSizes.ringStroke,
        height: NoteSizes.ring + NoteSizes.ringStroke,
        decoration: BoxDecoration(
          border: Border.all(color: ink, width: NoteSizes.ringStroke),
          borderRadius: BorderRadius.circular(
            (NoteSizes.ring + NoteSizes.ringStroke) / 2,
          ),
        ),
      ),
      _ => Container(
        width: NoteSizes.square,
        height: NoteSizes.square,
        color: ink,
      ),
    };
  }

  /// A block's line with the room around it, [above] for a heading.
  Widget _spaced(
    Widget child, {
    Color? fill,
    bool padded = true,
    double above = 0,
  }) => Padding(
    padding: EdgeInsets.only(
      top: above + Layout.blockRowGap / 2,
      bottom: Layout.blockRowGap / 2,
    ),
    child: NoteRow(fill: fill, padded: padded, child: child),
  );

  double _above(int? level) => level == null
      ? 0
      : (context.touch
            ? NoteSizes.touchHeadingSpace
            : NoteSizes.headingSpace)[level - 1];

  Widget _headingWords(NoteBlock block, String path, int level) {
    final heading = _found[path];
    return Semantics(
      key: heading == null
          ? null
          : _keys.putIfAbsent(heading.path, GlobalKey.new),
      header: true,
      // The note's title is the first level.
      headingLevel: level + 1,
      identifier: heading?.id,
      child: _words(block.spans, _inked(_headingStyle(level), block)),
    );
  }

  Widget _block(NoteBlock block, String path, int depth) {
    final level = block.kind.headingLevel;
    if (block.kind.folds) return _toggle(block, path, depth, level);
    if (block.kind == NoteBlockKind.columns) {
      return NoteColumns([
        for (final (j, column) in block.children.indexed)
          _stack(_blocks(_column(column), _join(path, j), 0)),
      ]);
    }
    if (block.kind == NoteBlockKind.column) {
      return _stack(_blocks(block.children, path, depth));
    }
    final line = switch (block.kind) {
      NoteBlockKind.heading1 ||
      NoteBlockKind.heading2 ||
      NoteBlockKind.heading3 => _spaced(
        _headingWords(block, path, level!),
        fill: _fill(block),
        above: _above(level),
      ),
      NoteBlockKind.quote => _spaced(_quote(block), fill: _fill(block)),
      NoteBlockKind.callout => _spaced(_callout(block)),
      NoteBlockKind.divider => _spaced(_divider(), padded: false),
      NoteBlockKind.code => _spaced(_code(block)),
      NoteBlockKind.image => _spaced(_image(block)),
      NoteBlockKind.file => _spaced(_captioned(block, _file(block))),
      NoteBlockKind.bookmark => _spaced(_captioned(block, _bookmark(block))),
      NoteBlockKind.page => _spaced(_page(block), padded: false),
      NoteBlockKind.table || NoteBlockKind.database => _spaced(_table(block)),
      NoteBlockKind.toc => _spaced(_contents(), padded: false),
      _ => _spaced(
        NoteText(
          block.spans,
          style: _inked(_body, block),
          onLinkTap: widget.onLinkTap,
          paragraph: true,
        ),
        fill: _fill(block),
      ),
    };
    if (block.children.isEmpty) return line;
    return _stack([line, _below(block.children, path, depth)]);
  }

  Widget _toggle(NoteBlock block, String path, int depth, int? level) {
    final style = level == null ? _body : _headingStyle(level);
    final toggle = NoteToggle(
      head: level == null
          ? _words(block.spans, _inked(style, block))
          : _headingWords(block, path, level),
      line: _line(style),
      fill: _fill(block),
      open: _open.contains(path),
      onToggle: () => setState(
        () => _open.contains(path) ? _open.remove(path) : _open.add(path),
      ),
      below: block.children.isEmpty
          ? null
          : _below(block.children, path, depth),
    );
    return level == null
        ? toggle
        : Padding(
            padding: EdgeInsets.only(top: _above(level)),
            child: toggle,
          );
  }

  Widget _quote(NoteBlock block) => Semantics(
    tagForChildren: const SemanticsTag('blockquote'),
    child: Container(
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: context.colors.textPrimary,
            width: NoteSizes.quoteBar,
          ),
        ),
      ),
      padding: const EdgeInsets.only(left: Space.lg),
      child: _words(block.spans, _inked(_body, block)),
    ),
  );

  Widget _callout(NoteBlock block) {
    final colors = context.colors;
    final color = block.color?.color;
    final side = context.touch ? Space.md : Space.lg;
    return Container(
      decoration: BlockDecoration(
        color: color == null ? colors.bgPrimary : colors.contentCallout(color),
        border: color == null
            ? Border.all(color: colors.border, width: Stroke.hair)
            : null,
        borderRadius: context.shape.panel,
      ),
      padding: EdgeInsets.fromLTRB(Space.md, side, Space.lg, side),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: NoteSizes.calloutIcon,
            height: _line(_body),
            child: Center(
              child: Text(block.icon ?? '💡', style: emojiStyle(_body)),
            ),
          ),
          const Gap(Space.sm),
          Expanded(child: _words(block.spans, _body)),
        ],
      ),
    );
  }

  Widget _divider() => SizedBox(
    height: NoteSizes.divider,
    child: Center(
      child: Container(height: Stroke.hair, color: context.colors.divider),
    ),
  );

  Widget _code(NoteBlock block) {
    final colors = context.colors;
    return Container(
      decoration: BlockDecoration(
        color: colors.bgSecondary,
        borderRadius: Radii.uneven(Radii.sm),
      ),
      padding: const EdgeInsets.fromLTRB(
        Space.md,
        Space.xs,
        Space.md,
        Space.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: NoteSizes.codeLabel,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                block.language ?? 'Plain text',
                style: ts(
                  context.type.uiSmall,
                  colors.textSecondary,
                  weight: Weight.regular,
                ),
              ),
            ),
          ),
          const Gap(Space.hair),
          NoteCode(block.text, language: block.language),
        ],
      ),
    );
  }

  /// A file or a bookmark, with its caption close under it; a file's caption
  /// starts where its name does.
  Widget _captioned(NoteBlock block, Widget child) {
    if (block.spans.isEmpty) return child;
    final file = block.kind == NoteBlockKind.file;
    return _figure(
      _stack([
        child,
        file
            ? Padding(
                padding: EdgeInsets.only(left: IconSize.md.px + Space.xs),
                child: _caption(block, 0),
              )
            : _caption(block, Space.xs),
      ]),
    );
  }

  Widget _figure(Widget child) => Semantics(
    tagForChildren: const SemanticsTag('figure'),
    child: Container(child: child),
  );

  Widget _caption(NoteBlock block, double above) => Semantics(
    tagForChildren: const SemanticsTag('figcaption'),
    child: Padding(
      padding: EdgeInsets.only(top: above),
      child: _words(
        block.spans,
        ts(
          context.type.ui,
          context.colors.textSecondary,
          weight: Weight.regular,
        ),
      ),
    ),
  );

  /// A press on [child] follows [url].
  Widget _link(String? url, Widget child) {
    final uri = url == null ? null : Uri.tryParse(url);
    if (uri == null) return child;
    final onLinkTap = widget.onLinkTap;
    return Pressable(
      intent: onLinkTap == null
          ? OpenLinkIntent(uri)
          : Run(() => onLinkTap(url!)),
      control: NoteBlocks,
      linkUrl: uri,
      radius: Radii.sm,
      touchTarget: false,
      builder: (context, state) => child,
    );
  }

  Widget _missing(String words) => Text(
    words,
    style: ts(
      context.type.ui,
      context.colors.textTertiary,
      weight: Weight.regular,
    ),
  );

  Widget _image(NoteBlock block) {
    final url = block.url;
    if (url == null) {
      return _captioned(block, _missing('Image not available'));
    }
    final words = _plain(block.spans);
    final picture = NoteImage(
      url,
      image: widget.imageOf?.call(url),
      width: block.width,
      label: words.isEmpty ? 'Image' : words,
      caption: block.spans.isEmpty ? null : _caption(block, Space.xs),
    );
    return block.spans.isEmpty ? picture : _figure(picture);
  }

  /// [style] as the words of a link in a line have it, for what leads to the
  /// address of [block].
  TextStyle _linked(TextStyle style, NoteBlock block) => block.url == null
      ? style
      : noteSpanStyle(style, NoteSpan('', url: block.url), context.colors);

  Widget _file(NoteBlock block) {
    final colors = context.colors;
    final there = block.url != null;
    final quiet = ts(
      context.type.uiSmall,
      colors.textTertiary,
      weight: Weight.regular,
    );
    return _link(
      block.url,
      Row(
        children: [
          Icon20(
            Ico.page,
            size: IconSize.md,
            color: there ? colors.iconSecondary : colors.textTertiary,
            mono: !there,
          ),
          const Gap(Space.xs),
          Flexible(
            child: Text(
              block.name.isEmpty ? 'File' : block.name,
              style: there
                  ? _linked(ts(context.type.body, colors.textPrimary), block)
                  : ts(context.type.body, colors.textTertiary),
            ),
          ),
          if (block.size case final size?) ...[
            const Gap(Space.xs),
            Text(formatBytes(size), style: quiet),
          ],
          if (!there) ...[
            const Gap(Space.xs),
            Text('not available', style: quiet),
          ],
        ],
      ),
    );
  }

  Widget _bookmark(NoteBlock block) {
    final colors = context.colors;
    final url = block.url ?? '';
    final host = Uri.tryParse(url)?.host ?? '';
    final title = block.title.isNotEmpty
        ? block.title
        : host.isEmpty
        ? url
        : host.replaceFirst(RegExp(r'^www\.'), '');
    return _link(
      block.url,
      Container(
        constraints: const BoxConstraints(minHeight: NoteSizes.bookmark),
        decoration: BlockDecoration(
          border: Border.all(color: colors.border, width: Stroke.hair),
          borderRadius: Radii.uneven(Radii.lg),
        ),
        padding: const EdgeInsets.fromLTRB(
          Space.lg,
          Space.md,
          Space.lg,
          Space.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(context.type.ui, colors.textPrimary),
            ),
            const Gap(Space.xs),
            Row(
              children: [
                Icon20(
                  Ico.bookmark,
                  size: IconSize.xs,
                  color: colors.iconSecondary,
                ),
                const Gap(Space.xs),
                Flexible(
                  child: Text(
                    url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _linked(
                      ts(
                        context.type.uiSmall,
                        colors.textPrimary,
                        weight: Weight.regular,
                      ),
                      block,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// A link to another note; one that is not shared is its title alone.
  Widget _page(NoteBlock block) {
    final colors = context.colors;
    // One that leads nowhere is as quiet as a file that is not there.
    final style = block.url == null
        ? ts(context.type.body, colors.textTertiary)
        : ts(
            context.type.title,
            colors.textPrimary,
            weight: Weight.strong,
          ).copyWith(
            decoration: TextDecoration.underline,
            decorationColor: colors.divider,
          );
    final icon = block.icon;
    return _link(
      block.url,
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: NoteSizes.pageRow),
        child: Row(
          children: [
            SizedBox(
              width: NoteSizes.pageIcon,
              height: NoteSizes.pageIcon,
              child: Center(
                child: icon == null
                    ? Icon20(
                        Ico.page,
                        color: block.url == null
                            ? colors.textTertiary
                            : colors.iconSecondary,
                        mono: block.url == null,
                      )
                    // An emoji has its own colours, which can only be faded.
                    : Opacity(
                        opacity: block.url == null ? Alpha.muted : 1,
                        child: Text(icon, style: emojiStyle(_body)),
                      ),
              ),
            ),
            const Gap(Space.xs),
            Flexible(
              child: Text(
                block.title.isEmpty ? 'Untitled' : block.title,
                style: style,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _table(NoteBlock block) {
    final table = block.table ?? const NoteTable();
    final view = NoteTableView(table, onLinkTap: widget.onLinkTap);
    final total = table.total;
    final more = total != null && total > table.rows.length;
    if (block.title.isEmpty && !more) return view;
    final colors = context.colors;
    return _stack([
      if (block.title.isNotEmpty) ...[
        Text(
          block.title,
          style: ts(context.type.ui, colors.textPrimary, weight: Weight.strong),
        ),
        const Gap(Space.xs),
      ],
      view,
      if (more) ...[
        const Gap(Space.xs),
        Text(
          'Showing ${table.rows.length} of $total rows',
          style: ts(
            context.type.uiSmall,
            colors.textTertiary,
            weight: Weight.regular,
          ),
        ),
      ],
    ]);
  }

  Widget _contents() {
    final headings = _found.values.toList();
    if (headings.isEmpty) return const SizedBox.shrink();
    final top = headings.fold(
      headings.first.level,
      (level, h) => h.level < level ? h.level : level,
    );
    final colors = context.colors;
    final style =
        ts(
          context.type.ui,
          colors.textSecondary,
          weight: Weight.regular,
        ).copyWith(
          decoration: TextDecoration.underline,
          decorationColor: colors.divider,
        );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.navigation,
      label: 'Contents',
      child: _stack([
        for (final heading in headings)
          NoteTocLink(
            heading.id,
            child: Pressable(
              intent: Run(() => _show(heading)),
              control: NoteBlocks,
              link: true,
              radius: Radii.sm,
              builder: (context, state) => Container(
                constraints: const BoxConstraints(minHeight: NoteSizes.tocRow),
                alignment: Alignment.centerLeft,
                padding: EdgeInsets.only(
                  left: Layout.indent * (heading.level - top),
                ),
                child: Text(heading.text, style: style),
              ),
            ),
          ),
      ]),
    );
  }
}
