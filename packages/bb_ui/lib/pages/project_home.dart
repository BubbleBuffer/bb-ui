// The home page of a person or a team with projects.

import 'package:flutter/widgets.dart';

import '../chat/transcript/markdown.dart';
import '../layout/card_rows.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'companion_room.dart';
import 'page_data.dart';
import 'page_frame.dart';
import 'page_text.dart';
import 'project_card.dart';

/// A home page: the site's name and [links], [title] with [tagline], a card
/// for each of [projects], and the [body] in Markdown, each of its headings
/// beside its text.
///
/// The cards lay themselves out: a wide project has a row to itself, the
/// others fill rows of two and three without a gap, and on a phone every card
/// has a row. The page scrolls by itself and follows the room it gets.
///
/// Needs a `BbThemeScope` above it for the Markdown, and an [Overlay] for
/// selecting text.
///
/// Links send an [OpenLinkIntent]; the app answers it. The cards are marked
/// [projectsId] for a link that leads to them.
class ProjectHome extends StatefulWidget {
  const ProjectHome({
    super.key,
    required this.site,
    required this.title,
    required this.projects,
    this.links = const [],
    this.tagline,
    this.body = '',
    this.closing,
    this.companion,
    this.controller,
  });

  /// The Semantics identifier of the cards.
  static const projectsId = 'projects';

  /// The Semantics identifier of the title and of the tagline, the words a
  /// companion keeps clear of.
  static const wordsId = pageWordsId;

  /// How far [place] is free to the left, up to the [words] beside it.
  static double roomBeside(Rect place, Iterable<Rect> words) =>
      roomBesideWords(place, words);

  /// The name of the site, and where it leads.
  final PageLink site;

  /// The links beside the [site]'s name.
  final List<PageLink> links;
  final String title;
  final String? tagline;
  final List<ProjectInfo> projects;

  /// The text below the cards.
  final String body;

  /// A last line, across the page.
  final String? closing;

  /// Something that sits on the edge of the first card, near its right end,
  /// such as a mascot.
  final PageCompanion? companion;
  final ScrollController? controller;

  @override
  State<ProjectHome> createState() => _ProjectHomeState();
}

/// Builds what keeps a page company, at the [size] it is to have. [room] says
/// how far the page is free to the left of a place on the screen, up to the
/// words beside it.
typedef PageCompanion = Widget Function(
  BuildContext context,
  double size,
  double Function(Rect place) room,
);

class _ProjectHomeState extends State<ProjectHome> {
  final _title = GlobalKey(), _tagline = GlobalKey();

  double _room(Rect place) => ProjectHome.roomBeside(place, [
    for (final words in [_title, _tagline])
      if (words.currentContext?.findRenderObject() case final RenderBox box
          when box.hasSize)
        box.localToGlobal(Offset.zero) & box.size,
  ]);

  @override
  Widget build(BuildContext context) => PageFrame(
    title: widget.title,
    site: widget.site,
    links: widget.links,
    controller: widget.controller,
    builder: (context, compact) {
      final ProjectHome(
        :title,
        :tagline,
        :projects,
        :body,
        :closing,
        :companion,
      ) = widget;
      final ink = context.colors.textPrimary;
      return [
        const Gap(Space.xxl + Space.xxs),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: PageSizes.title),
            child: Semantics(
              header: true,
              headingLevel: 1,
              child: Semantics(
                identifier: ProjectHome.wordsId,
                child: Text(
                  title,
                  key: _title,
                  style: PageType.title.style(ink, compact: compact),
                ),
              ),
            ),
          ),
        ),
        if (tagline case final line?) ...[
          const Gap(Space.md),
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              // On a phone the companion sits beside it.
              constraints: BoxConstraints(
                maxWidth: compact && companion != null
                    ? PageSizes.besideCompanion
                    : double.infinity,
              ),
              child: Semantics(
                identifier: ProjectHome.wordsId,
                child: Text(
                  line,
                  key: _tagline,
                  style: PageType.lead.style(ink, compact: compact),
                ),
              ),
            ),
          ),
        ],
        Gap(compact ? Space.xl : Space.xxxl + Space.xxs),
        _Cards(projects, companion: companion, room: _room, compact: compact),
        for (final section in pageSections(body))
          for (final (i, part) in section.parts.indexed)
            if (part case PageWords(:final text))
              PageSection(
                i == 0 ? section.heading : null,
                text,
                compact: compact,
                headingId: i == 0 ? section.id : null,
              ),
        if (closing case final line?) ...[
          Gap(pageApart(compact)),
          MarkdownText(
            line,
            style: PageType.body.style(ink, compact: compact),
            onLinkTap: pageLinkTap(context),
            paragraph: true,
          ),
        ],
      ];
    },
  );
}

class _Cards extends StatelessWidget {
  const _Cards(
    this.projects, {
    this.companion,
    required this.room,
    required this.compact,
  });
  final List<ProjectInfo> projects;
  final PageCompanion? companion;
  final double Function(Rect place) room;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? PageSizes.smallCompanion : PageSizes.companion;
    final cards = Semantics(
      container: true,
      explicitChildNodes: true,
      identifier: ProjectHome.projectsId,
      child: CardRows(
        gap: compact ? Space.md : Space.lg,
        minCardWidth: PageSizes.card,
        wide: {
          for (final (i, project) in projects.indexed)
            if (project.wide) i,
        },
        children: [
          for (final (i, project) in projects.indexed)
            // Its demo moves without a repaint of the page around it.
            RepaintBoundary(child: ProjectCard(project, leads: i == 0)),
        ],
      ),
    );
    if (companion == null) return cards;
    return Overhang(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          cards,
          Positioned(
            top: -size * (1 - PageSizes.companionSits),
            right: size * PageSizes.companionInset,
            width: size,
            height: size,
            child: companion!(context, size, room),
          ),
        ],
      ),
    );
  }
}
