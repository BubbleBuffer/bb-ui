// The page that lists all posts.

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/text_link.dart';
import '../foundation/pressable.dart';
import '../layout/layout.dart';
import '../layout/packed_columns.dart';
import '../tokens.dart';
import 'page_data.dart';
import 'page_frame.dart';
import 'page_parts.dart';

/// How many posts come after the newest as cards in rows.
const _nextCount = 6;

/// The room a post with a picture takes, against one without.
const _covered = 3;

/// All [posts]: [title] and [summary], the newest post across the page, the
/// next few as cards in two columns, and the older ones by year.
///
/// Links send an [OpenLinkIntent]; the app answers it. It needs what a
/// `PostPage` needs.
class PostsPage extends StatelessWidget {
  const PostsPage({
    super.key,
    required this.posts,
    required this.site,
    this.links = const [],
    this.title = 'Writing',
    this.summary,
    this.controller,
  });

  /// The posts, in any order; the page sorts them by date, newest first.
  final List<PostInfo> posts;

  /// The name of the site, and where it leads.
  final PageLink site;

  /// The links beside the [site]'s name.
  final List<PageLink> links;
  final String title;
  final String? summary;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => PageFrame(
    title: title,
    site: site,
    links: links,
    controller: controller,
    builder: (context, compact) {
      final ink = context.colors.textPrimary;
      final sorted = [...posts]
        ..sort((a, b) {
          final byDate = b.date.compareTo(a.date);
          return byDate != 0 ? byDate : a.title.compareTo(b.title);
        });
      final newest = sorted.firstOrNull;
      final next = sorted.skip(1).take(_nextCount).toList();
      final older = sorted.skip(1 + _nextCount);
      final years = <int, List<PostInfo>>{};
      for (final post in older) {
        (years[post.date.year] ??= []).add(post);
      }
      return [
        Gap(compact ? Space.xl : Space.xxl),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Layout.textWidth),
            child: Semantics(
              header: true,
              headingLevel: 1,
              child: Text(
                title,
                style: PageType.title.style(ink, compact: compact),
              ),
            ),
          ),
        ),
        if (newest != null && summary != null) ...[
          Gap(compact ? Space.lg - Space.hair : Space.xl - Space.xxs),
          Text(summary!, style: PageType.body.style(ink, compact: compact)),
        ],
        Gap(compact ? Space.xl : Space.xxl + Space.sm),
        if (newest == null)
          Text(
            'Nothing here yet.',
            style: PageType.body.style(ink, compact: compact),
          )
        else ...[
          _PostCard(
            newest,
            key: ValueKey(newest.uri),
            compact: compact,
            lead: true,
          ),
          if (next.isNotEmpty) ...[
            Gap(pageApart(compact)),
            PackedColumns(
              gap: compact ? Space.md : Space.lg,
              minCardWidth: PageSizes.card,
              children: [
                for (final post in next)
                  (
                    child: _PostCard(
                      post,
                      key: ValueKey(post.uri),
                      compact: compact,
                      lead: false,
                    ),
                    weight: post.cover == null ? 1 : _covered,
                  ),
              ],
            ),
          ],
          for (final MapEntry(key: year, value: inYear) in years.entries)
            Padding(
              padding: EdgeInsets.only(top: pageApart(compact)),
              child: PageHeadingRows(
                heading: Semantics(
                  header: true,
                  headingLevel: sectionLevel,
                  child: Text(
                    '$year',
                    style: PageType.heading.style(ink, compact: compact),
                  ),
                ),
                content: _YearPosts(inYear, compact: compact),
              ),
            ),
        ],
      ];
    },
  );
}

/// Older posts of one year, each a row of its title and its day.
class _YearPosts extends StatelessWidget {
  const _YearPosts(this.posts, {required this.compact});
  final List<PostInfo> posts;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    final titleStyle = PageType.name.style(ink, compact: compact);
    final noteStyle = PageType.note.style(ink, compact: compact);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, post) in posts.indexed) ...[
          if (i > 0) Gap(compact ? Space.sm : Space.md),
          if (compact)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextLink(post.title, uri: post.uri, style: titleStyle),
                const Gap(Space.xxs),
                Text(pageDate(post.date, year: false), style: noteStyle),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextLink(post.title, uri: post.uri, style: titleStyle),
                ),
                const Gap(Space.md),
                Text(pageDate(post.date, year: false), style: noteStyle),
              ],
            ),
        ],
      ],
    );
  }
}

/// A post as a card: the whole card a link to it, its title the label.
class _PostCard extends StatelessWidget {
  const _PostCard(
    this.post, {
    super.key,
    required this.compact,
    required this.lead,
  });
  final PostInfo post;
  final bool compact;

  /// Whether it is the newest post across the page.
  final bool lead;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = c.textPrimary;
    final title = Semantics(
      container: true,
      header: true,
      headingLevel: sectionLevel,
      child: Text(
        post.title,
        style: PageType.name
            .style(ink, compact: compact)
            .copyWith(
              decoration: TextDecoration.underline,
              decorationColor: c.accent,
              decorationThickness: Stroke.bold,
            ),
      ),
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Text(
            pageDate(post.date),
            style: PageType.note.style(ink, compact: compact),
          ),
        ),
        const Gap(Space.xs),
        Align(alignment: Alignment.centerLeft, child: title),
        Gap(compact ? Space.lg - Space.hair : Space.xl - Space.xxs),
        ExcludeSemantics(
          child: Text(
            post.summary,
            style: (lead ? PageType.body : PageType.card).style(
              ink,
              compact: compact,
            ),
          ),
        ),
      ],
    );
    final cover = post.cover;
    final content = lead
        ? PageCover(
            words: words,
            cover: cover,
            alt: post.coverAlt ?? '',
            semanticCover: false,
            window: PageSizes.coverWindow,
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (cover != null) ...[
                ExcludeSemantics(
                  child: PageImage(
                    cover,
                    post.coverAlt ?? '',
                    window: PageSizes.coverWindow,
                  ),
                ),
                const Gap(Space.xl),
              ],
              words,
            ],
          );
    return Pressable(
      intent: OpenLinkIntent(post.uri),
      control: _PostCard,
      label: post.title,
      linkUrl: post.uri,
      borderRadius: context.shape.panel,
      background: pagePanelColor(context, tint: post.tint),
      border: Border.all(color: c.edge, width: Stroke.regular),
      padding: EdgeInsets.all(
        lead
            ? (compact ? Space.lg + Space.hair : Space.xxl)
            : (compact ? Space.lg + Space.hair : Space.xl - Space.hair),
      ),
      builder: (context, state) => content,
    );
  }
}
