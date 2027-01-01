// A project's own page.

import 'package:flutter/widgets.dart';

import '../buttons/text_link.dart';
import '../chat/transcript/markdown.dart';
import '../layout/card_rows.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'page_data.dart';
import 'page_frame.dart';
import 'page_parts.dart';
import 'page_text.dart';
import 'project_card.dart';

/// A section with no more text than this can be a card.
const _cardText = 320;

/// [project]'s own page: its card with the demo to try, and its text, pictures
/// and links below it.
///
/// The page lays the text out by itself. The first piece of text stands beside
/// the project's stage and links. Pictures with nothing between them share a
/// row where there is room. Short sections after each other become cards in
/// rows; a long one keeps to a width that reads well.
///
/// It needs what a `ProjectHome` needs, and sends its links the same way.
class ProjectPage extends StatelessWidget {
  const ProjectPage({
    super.key,
    required this.project,
    required this.site,
    this.links = const [],
    this.back,
    this.controller,
  });

  final ProjectInfo project;

  /// The name of the site, and where it leads.
  final PageLink site;

  /// The links beside the [site]'s name.
  final List<PageLink> links;

  /// A link at the end of the page, to where the project is one of many.
  final PageLink? back;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => PageFrame(
    title: project.title,
    site: site,
    links: links,
    controller: controller,
    builder: (context, compact) {
      final sections = pageSections(project.body);
      final first = sections.firstOrNull;
      final opening = first?.heading == null ? first?.parts.firstOrNull : null;
      if (opening is PageWords) first!.parts.removeAt(0);
      final hasFacts = project.stage != null || project.links.isNotEmpty;
      final ink = context.colors.textPrimary;
      return [
        Gap(compact ? Space.xl : Space.xxl),
        ProjectCard.opens(project),
        if (opening is PageWords || hasFacts)
          PageOpening(
            opening is PageWords ? opening.text : null,
            hasFacts
                ? (beside) => _Facts(project, column: beside, compact: compact)
                : null,
            compact: compact,
          ),
        for (final run in _runs(sections))
          if (run.length > 1)
            Padding(
              padding: EdgeInsets.only(top: pageApart(compact)),
              child: CardRows(
                gap: compact ? Space.md : Space.lg,
                minCardWidth: PageSizes.card,
                children: [
                  for (final section in run)
                    _SectionCard(section, project.pictures, compact: compact),
                ],
              ),
            )
          else
            for (final (i, part) in run.single.parts.indexed)
              switch (part) {
                PageWords(:final text) => PageSection(
                  i == 0 ? run.single.heading : null,
                  text,
                  compact: compact,
                  level: run.single.level,
                  headingId: i == 0 ? run.single.id : null,
                ),
                PagePictures(:final all) => Padding(
                  padding: EdgeInsets.only(top: pageApart(compact)),
                  child: PageGallery(all, project.pictures),
                ),
                PageTable table => PageSection(
                  i == 0 ? run.single.heading : null,
                  '',
                  compact: compact,
                  level: run.single.level,
                  headingId: i == 0 ? run.single.id : null,
                  child: PageTableBlock(
                    table,
                    compact: compact,
                    onLinkTap: pageLinkTap(context),
                  ),
                ),
              },
        if (back case final back?)
          Padding(
            padding: EdgeInsets.only(top: pageApart(compact)),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextLink(
                back.label,
                uri: back.uri,
                style: PageType.name.style(ink, compact: compact),
              ),
            ),
          ),
      ];
    },
  );
}

/// The [sections] in runs: short ones after each other together, every other
/// one alone.
List<List<PageTextSection>> _runs(List<PageTextSection> sections) {
  final runs = <List<PageTextSection>>[];
  var open = false;
  for (final section in sections) {
    if (section.parts.isEmpty) continue;
    final short = _isShort(section);
    if (short && open) {
      runs.last.add(section);
    } else {
      runs.add([section]);
    }
    open = short;
  }
  return runs;
}

bool _isShort(PageTextSection section) {
  var pictures = 0, letters = 0;
  for (final part in section.parts) {
    switch (part) {
      case PagePictures(:final all):
        pictures += all.length;
      case PageWords(:final text):
        // Code and tables want width.
        if (text.contains(RegExp(r'^\s*(```|~~~|\||#)', multiLine: true))) {
          return false;
        }
        letters += text.length;
      case PageTable():
        return false;
    }
  }
  return section.heading != null && pictures <= 1 && letters <= _cardText;
}

class _Facts extends StatelessWidget {
  const _Facts(this.project, {required this.column, required this.compact});
  final ProjectInfo project;
  final bool column, compact;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    final body = PageType.body.style(ink, compact: compact);
    Widget fact(String name, List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          name,
          style: PageType.note.style(
            ink,
            compact: compact,
            weight: Weight.strong,
          ),
        ),
        const Gap(Space.xxs),
        ...children,
      ],
    );
    return Flex(
      direction: column ? Axis.vertical : Axis.horizontal,
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: column ? Space.lg : Space.xxl,
      children: [
        if (project.stage case final stage?)
          Flexible(
            flex: column ? 0 : 1,
            child: fact('Status', [Text(stage, style: body)]),
          ),
        if (project.links.isNotEmpty)
          Flexible(
            flex: column ? 0 : 1,
            child: fact('Links', [
              for (final link in project.links)
                TextLink(link.label, uri: link.uri, style: body),
            ]),
          ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard(this.section, this.pictures, {required this.compact});
  final PageTextSection section;
  final Map<String, PagePicture> pictures;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BlockDecoration(
        color: c.bgPrimary,
        borderRadius: context.shape.panel,
        border: Border.all(color: c.edge, width: Stroke.regular),
      ),
      child: Padding(
        padding: EdgeInsets.all(
          compact ? Space.lg + Space.hair : Space.xl - Space.hair,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              identifier: section.id,
              header: true,
              headingLevel: section.level,
              child: Text(
                section.heading!,
                style:
                    (section.level == sectionLevel
                            ? PageType.name
                            : PageType.subheading)
                        .style(c.textPrimary, compact: compact),
              ),
            ),
            for (final part in section.parts) ...[
              const Gap(Space.md),
              switch (part) {
                PageWords(:final text) => LeanMarkdownRenderer(
                  body: PageType.card.style(c.textPrimary, compact: compact),
                ).build(context, text, onLinkTap: pageLinkTap(context)),
                PagePictures(:final all) => PageGallery(all, pictures),
                PageTable table => PageTableBlock(
                  table,
                  compact: compact,
                  onLinkTap: pageLinkTap(context),
                ),
              },
            ],
          ],
        ),
      ),
    );
  }
}
