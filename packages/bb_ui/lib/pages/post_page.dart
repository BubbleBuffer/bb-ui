// A post's own page.

import 'package:flutter/semantics.dart' show SemanticsTag;
import 'package:flutter/widgets.dart';

import '../buttons/text_link.dart';
import '../layout/card_rows.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'page_data.dart';
import 'page_frame.dart';
import 'page_parts.dart';
import 'page_text.dart';

/// The headings it takes for a page to list them.
const _contentsFrom = 3;

/// [post]'s own page: its opening panel, its first words beside a contents
/// list, and its text and pictures from top to bottom, then links to its
/// neighbours and to all posts.
///
/// It needs what a `ProjectHome` needs, and sends its links the same way.
class PostPage extends StatefulWidget {
  const PostPage({
    super.key,
    required this.post,
    required this.site,
    this.links = const [],
    this.all,
    this.newer,
    this.older,
    this.controller,
  });

  final PostInfo post;

  /// The name of the site, and where it leads.
  final PageLink site;

  /// The links beside the [site]'s name.
  final List<PageLink> links;

  /// A link at the end of the page, to where the post is one of many.
  final PageLink? all;

  /// The posts either side of this one, as cards at the end.
  final PageLink? newer, older;
  final ScrollController? controller;

  @override
  State<PostPage> createState() => _PostPageState();
}

class _PostPageState extends State<PostPage> {
  late List<PageTextSection> _sections;
  String? _opening;
  List<PageHeading> _headings = const [];

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(PostPage old) {
    super.didUpdateWidget(old);
    if (old.post.body != widget.post.body) {
      _forget();
      _read();
    }
  }

  void _read() {
    final sections = pageSections(widget.post.body);
    final first = sections.firstOrNull;
    final opening = first?.heading == null ? first?.parts.firstOrNull : null;
    if (opening is PageWords) {
      first!.parts.removeAt(0);
      _opening = opening.text;
    } else {
      _opening = null;
    }
    _sections = sections;
    _headings = [
      for (final section in sections)
        if (section.heading != null)
          PageHeading(section.heading!, level: section.level, id: section.id),
    ];
  }

  void _forget() {
    for (final heading in _headings) {
      heading.dispose();
    }
  }

  @override
  void dispose() {
    _forget();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    title: widget.post.title,
    site: widget.site,
    links: widget.links,
    controller: widget.controller,
    builder: (context, compact) {
      final post = widget.post;
      final ink = context.colors.textPrimary;
      final contents = _headings.length < _contentsFrom
          ? null
          : PageContents(_headings, compact: compact);
      var heading = 0;
      final sections = <Widget>[];
      for (final section in _sections) {
        final current = section.heading == null ? null : _headings[heading];
        if (section.heading != null) heading++;
        for (final (i, part) in section.parts.indexed) {
          final key = i == 0 ? current?.key : null;
          final focus = i == 0 ? current?.focus : null;
          switch (part) {
            case PageWords(:final text):
              sections.add(
                PageSection(
                  i == 0 ? section.heading : null,
                  text,
                  compact: compact,
                  level: section.level,
                  headingKey: i == 0 ? key : null,
                  headingFocus: i == 0 ? focus : null,
                  headingId: i == 0 ? section.id : null,
                ),
              );
            case PagePictures(:final all):
              sections.add(
                Padding(
                  padding: EdgeInsets.only(top: pageApart(compact)),
                  child: PageGallery(all, post.pictures),
                ),
              );
            case PageTable table:
              sections.add(
                PageSection(
                  i == 0 ? section.heading : null,
                  '',
                  compact: compact,
                  level: section.level,
                  headingKey: i == 0 ? key : null,
                  headingFocus: i == 0 ? focus : null,
                  headingId: i == 0 ? section.id : null,
                  child: PageTableBlock(table, compact: compact),
                ),
              );
          }
        }
      }
      return [
        Gap(compact ? Space.xl : Space.xxl),
        _PostOpening(post, compact: compact),
        if (_opening != null || contents != null)
          PageOpening(
            _opening,
            contents == null ? null : (_) => contents,
            compact: compact,
          ),
        ...sections,
        if (widget.newer != null || widget.older != null)
          Padding(
            padding: EdgeInsets.only(top: pageApart(compact)),
            child: CardRows(
              gap: compact ? Space.md : Space.lg,
              minCardWidth: PageSizes.card,
              children: [
                if (widget.newer case final link?)
                  PageEndCard('Newer', link, compact: compact),
                if (widget.older case final link?)
                  PageEndCard('Older', link, compact: compact),
              ],
            ),
          ),
        if (widget.all case final all?)
          Padding(
            padding: EdgeInsets.only(top: pageApart(compact)),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextLink(
                all.label,
                uri: all.uri,
                style: PageType.name.style(ink, compact: compact),
              ),
            ),
          ),
      ];
    },
  );
}

/// The opening panel of a post: its date, title and summary in its colour,
/// with its cover beside them or below.
class _PostOpening extends StatelessWidget {
  const _PostOpening(this.post, {required this.compact});
  final PostInfo post;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          pageDate(post.date),
          style: PageType.note.style(ink, compact: compact),
        ),
        const Gap(Space.xs),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Layout.textWidth),
            child: Semantics(
              header: true,
              headingLevel: 1,
              child: Text(
                post.title,
                style: PageType.title.style(ink, compact: compact),
              ),
            ),
          ),
        ),
        Gap(compact ? Space.lg - Space.hair : Space.xl - Space.xxs),
        Text(post.summary, style: PageType.body.style(ink, compact: compact)),
      ],
    );
    final content = PageCover(
      words: words,
      cover: post.cover,
      alt: post.coverAlt ?? '',
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      tagForChildren: const SemanticsTag('article'),
      child: DecoratedBox(
        decoration: pagePanel(context, tint: post.tint),
        child: Padding(
          padding: EdgeInsets.all(compact ? Space.lg + Space.hair : Space.xxl),
          child: content,
        ),
      ),
    );
  }
}
