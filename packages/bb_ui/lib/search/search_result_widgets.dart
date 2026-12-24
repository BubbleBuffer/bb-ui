// The search result widgets: marked text, one result row, a group header and
// the grouped list with its keyboard selection mark. They draw neutral
// [SearchResult]s and report taps by result id.

import 'package:flutter/widgets.dart';

import '../icons/icons.dart';
import '../foundation/pressable.dart';
import '../foundation/local_intent.dart';
import '../lists/list_cursor.dart';
import '../tokens.dart';
import 'search_result.dart';
import '../layout/layout.dart';

/// [text] with the [highlights] ranges marked. Without ranges it is a plain
/// [Text], so the text stays as given.
class HighlightedText extends StatelessWidget {
  const HighlightedText(
    this.text, {
    super.key,
    required this.style,
    this.highlights = const [],
    this.maxLines = 1,
  });
  final String text;
  final TextStyle style;
  final List<TextRange> highlights;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final mark = context.colors.textSelection;
    if (highlights.isEmpty) {
      return Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    final spans = <InlineSpan>[];
    var at = 0;
    for (final range in highlights) {
      if (range.start > at) {
        spans.add(TextSpan(text: text.substring(at, range.start)));
      }
      spans.add(
        TextSpan(
          text: text.substring(range.start, range.end),
          style: TextStyle(backgroundColor: mark),
        ),
      );
      at = range.end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    return Text.rich(
      TextSpan(style: style, children: spans),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// One search result: its icon, title, optional secondary line and snippet.
/// The result's [SearchResult.rowKey] keys the row.
class SearchResultRow extends StatelessWidget {
  const SearchResultRow({
    super.key,
    required this.result,
    required this.intent,
    this.showTypeLabel = false,
  });
  final SearchResult result;

  /// What a tap on the row does.
  final Intent intent;

  /// Whether to draw [SearchResult.typeLabel] at the end of the row.
  final bool showTypeLabel;

  /// The row's height at density [m].
  static double extent(Metrics m) => m.tallRow;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final m = context.metrics;
    final touch = context.touch;
    final base = ts(
      ty.item,
      result.titleTone == SearchTitleTone.normal
          ? c.textPrimary
          : c.textSecondary,
      weight: Weight.strong,
    );
    final titleStyle = result.titleTone == SearchTitleTone.standIn
        ? base.copyWith(color: c.textTertiary, fontStyle: FontStyle.italic)
        : base;
    final typeLabel = result.typeLabel;
    return Pressable(
      key: result.rowKey,
      intent: intent,
      control: SearchResultRow,
      controlKey: result.rowKey,
      touchTarget: false,
      label: result.title,
      icon: result.icon,
      // By touch, rows run edge to edge.
      radius: touch ? 0 : Radii.md,
      padding: EdgeInsets.symmetric(horizontal: m.insetX),
      builder: (context, state) => Opacity(
        opacity: state.enabled ? 1 : Alpha.muted,
        child: Row(
          children: [
            result.leading ??
                Icon20(
                  result.icon ?? Ico.page,
                  size: m.icon,
                  color: c.iconSecondary,
                ),
            Gap(m.iconGap),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HighlightedText(
                    result.title,
                    maxLines: result.titleMaxLines,
                    style: titleStyle,
                    highlights: result.titleHighlights,
                  ),
                  if (result.secondary.isNotEmpty)
                    Text(
                      result.secondary,
                      key: result.secondaryKey,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(
                        ty.uiSmall,
                        c.textTertiary,
                        weight: Weight.regular,
                      ),
                    ),
                  if (result.snippet.isNotEmpty)
                    HighlightedText(
                      result.snippet,
                      key: result.snippetKey,
                      style: ts(
                        ty.uiSmall,
                        c.textSecondary,
                        weight: Weight.regular,
                      ),
                      highlights: result.snippetHighlights,
                    ),
                ],
              ),
            ),
            if (showTypeLabel && typeLabel != null) ...[
              Gap(m.iconGap),
              Text(
                typeLabel.toUpperCase(),
                maxLines: 1,
                style: ts(
                  ty.uiSmall,
                  c.textTertiary,
                  weight: Weight.strong,
                  mono: true,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The small group label above a run of results, in the mono face group
/// labels use.
class SearchGroupHeader extends StatelessWidget {
  const SearchGroupHeader(this.section, {super.key});
  final SearchResultSection section;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        context.touch ? Layout.gutter : Space.md,
        Space.md,
        Space.md,
        Space.xxs,
      ),
      child: Text(
        section.label.toUpperCase(),
        style: ts(
          ty.uiSmall,
          c.textTertiary,
          weight: Weight.strong,
          mono: true,
        ),
      ),
    );
  }
}

/// The grouped results: a header per section, then its rows. [active] is the
/// keyboard selection, an index into the flattened results (pointer only).
class SearchResultsList extends StatelessWidget {
  const SearchResultsList({
    super.key,
    required this.sections,
    required this.onPick,
    this.active,
    this.showActive,
    this.reveal,
    this.padding = EdgeInsets.zero,
  });
  final List<SearchResultSection> sections;
  final ValueChanged<SearchResult> onPick;

  /// Whether to mark the [active] row. By default only with a pointer,
  /// where arrow keys move it; a keyboard-driven panel sets it.
  final bool? showActive;
  final int? active;

  /// Scrolls the list to a row, for a host that moves [active] by keyboard.
  final ListReveal? reveal;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mark = showActive ?? !context.touch;
    // Headers have no index; rows carry their position in the flat order.
    final items =
        <({SearchResultSection? header, SearchResult? result, int index})>[];
    var index = 0;
    for (final section in sections) {
      items.add((header: section, result: null, index: -1));
      for (final result in section.results) {
        items.add((header: null, result: result, index: index++));
      }
    }
    return LocalActions(
      child: ListView.builder(
        controller: reveal?.scroll,
        padding: padding,
        itemCount: items.length,
        itemBuilder: (context, i) {
          final item = items[i];
          final result = item.result;
          if (result == null) {
            final header = item.header!;
            return SearchGroupHeader(
              header,
              key: ValueKey('search-group-${header.id}'),
            );
          }
          Widget row = ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: SearchResultRow.extent(context.metrics),
            ),
            child: SearchResultRow(
              result: result,
              intent: LocalIntent(() => onPick(result)),
            ),
          );
          if (reveal case final reveal?) {
            row = RevealRow(reveal: reveal, index: item.index, child: row);
          }
          if (!mark) return row;
          return DecoratedBox(
            decoration: BlockDecoration(
              color: item.index == active ? c.bgHover : null,
              borderRadius: context.shape.ctl,
            ),
            child: row,
          );
        },
      ),
    );
  }
}
