// The card a project has on a home page.

import 'package:flutter/semantics.dart' show SemanticsTag;
import 'package:flutter/widgets.dart';

import '../buttons/text_link.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'page_data.dart';
import 'page_parts.dart';

/// The page's title is level 1, and on a project's own page its name is that.
const _nameLevel = 2, _titleLevel = 1;

/// [project] as a card: icon, name, stage and tagline, and its demo below them
/// or, on a wide card with the room for it, beside them. The name is the link
/// to the project's page.
class ProjectCard extends StatefulWidget {
  const ProjectCard(this.project, {super.key, this.leads = false})
    : opens = false;

  /// The card [project]'s own page opens with: its name is the page's title and
  /// no link, and it takes the page's width.
  const ProjectCard.opens(this.project, {super.key})
    : leads = false,
      opens = true;

  final ProjectInfo project;

  /// Whether this is the card the page opens with: its name is larger.
  final bool leads;
  final bool opens;

  /// The level of a heading inside the demo of the card around [context]: one
  /// below the name of the card.
  static int levelIn(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CardHeadingLevel>()?.level ??
      _nameLevel + 1;

  @override
  State<ProjectCard> createState() => _ProjectCardState();
}

class _ProjectCardState extends State<ProjectCard> {
  // They keep their state and focus when the demo goes from beside the text to
  // below it.
  final _text = GlobalKey(), _demo = GlobalKey();

  @override
  Widget build(BuildContext context) => CardHeadingLevel(
    level: (widget.opens ? _titleLevel : _nameLevel) + 1,
    child: AdaptiveLayout(
      builder: (context, sizeClass) {
        final compact = context.windowSizeClass.isCompact;
        final project = widget.project;
        final wide = project.wide || widget.opens;
        final beside = wide && sizeClass.atLeast(SizeClass.medium);
        final demo = switch (project.demo) {
          final build? => KeyedSubtree(
            key: _demo,
            // Its own Builder, so that the web can run the demo by itself.
            child: Builder(builder: build),
          ),
          null => null,
        };
        final about = _About(
          project,
          key: _text,
          compact: compact,
          leads: widget.leads,
          opens: widget.opens,
        );
        final pad = compact
            ? Space.lg + Space.hair
            : wide
            ? Space.xxl
            : Space.xl - Space.hair;
        return Semantics(
          container: true,
          explicitChildNodes: true,
          tagForChildren: const SemanticsTag('article'),
          child: DecoratedBox(
            decoration: pagePanel(context, tint: project.tint),
            // What a demo moves past the edge goes behind it.
            child: Padding(
              padding: const EdgeInsets.all(Stroke.regular),
              child: BlockClip(
                borderRadius:
                    context.shape.panel - BorderRadius.circular(Stroke.regular),
                child: Padding(
                  padding: EdgeInsets.all(pad - Stroke.regular),
                  child: demo == null
                      ? about
                      // One Flex both ways, so that the demo stays where it is.
                      : Flex(
                          direction: beside ? Axis.horizontal : Axis.vertical,
                          crossAxisAlignment: beside
                              ? CrossAxisAlignment.center
                              : CrossAxisAlignment.stretch,
                          // Beside a taller card the demo keeps to the middle of
                          // the room below the text.
                          mainAxisAlignment: beside
                              ? MainAxisAlignment.start
                              : MainAxisAlignment.spaceBetween,
                          mainAxisSize: beside
                              ? MainAxisSize.max
                              : MainAxisSize.min,
                          children: [
                            // The space between is shared, so that both
                            // halves are as wide.
                            Expanded(
                              flex: beside ? 1 : 0,
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: beside ? Space.xxl / 2 : 0,
                                ),
                                child: about,
                              ),
                            ),
                            Expanded(
                              flex: beside ? 1 : 0,
                              child: Padding(
                                padding: beside
                                    ? const EdgeInsets.only(left: Space.xxl / 2)
                                    : const EdgeInsets.only(
                                        top: Space.xl - Space.xxs,
                                      ),
                                child: demo,
                              ),
                            ),
                            const SizedBox.shrink(),
                          ],
                        ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// The level of a heading in a card's demo, for [ProjectCard.levelIn].
class CardHeadingLevel extends InheritedWidget {
  const CardHeadingLevel({
    super.key,
    required this.level,
    required super.child,
  });
  final int level;

  @override
  bool updateShouldNotify(CardHeadingLevel old) => old.level != level;
}

class _About extends StatelessWidget {
  const _About(
    this.project, {
    super.key,
    required this.compact,
    required this.leads,
    required this.opens,
  });
  final ProjectInfo project;
  final bool compact, leads, opens;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    final wide = project.wide || opens;
    final icon = project.icon;
    // Its own page has the stage among the facts.
    final stage = opens ? null : project.stage;
    final name = opens
        ? PageType.title
        : leads
        ? PageType.leadName
        : PageType.name;
    final style = name.style(ink, compact: compact);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              ProjectIcon(
                icon,
                size: wide && !compact ? PageSizes.wideIcon : PageSizes.icon,
                color: project.tint,
              ),
              Gap(wide && !compact ? Space.xl - Space.xxs : Space.lg),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    header: true,
                    headingLevel: opens ? _titleLevel : _nameLevel,
                    child: opens
                        ? Text(project.title, style: style)
                        : TextLink(
                            project.title,
                            uri: project.uri,
                            quiet: true,
                            style: style,
                          ),
                  ),
                  if (stage != null)
                    Text(
                      stage,
                      style: PageType.note.style(ink, compact: compact),
                    ),
                ],
              ),
            ),
          ],
        ),
        Gap(wide && !compact ? Space.xl - Space.xxs : Space.lg - Space.hair),
        Text(
          project.tagline,
          style: (wide ? PageType.wide : PageType.card).style(
            ink,
            compact: compact,
          ),
        ),
      ],
    );
  }
}

/// A project's icon as a tile with cut corners. The name beside it says what
/// it is, so a screen reader skips it.
class ProjectIcon extends StatelessWidget {
  const ProjectIcon(this.image, {super.key, required this.size, this.color});
  final ImageProvider image;
  final double size;

  /// The colour behind an [image] that has none of its own.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final corners = Radii.uneven(size * PageSizes.iconCorner);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BlockDecoration(
        borderRadius: corners,
        border: Border.all(color: context.colors.edge, width: Stroke.regular),
      ),
      child: BlockClip(
        borderRadius: corners,
        child: ColoredBox(
          color: color ?? context.colors.bgPrimary,
          child: Image(
            image: image,
            width: size,
            height: size,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
  }
}
