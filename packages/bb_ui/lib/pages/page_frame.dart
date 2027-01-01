// What the pages of a site have in common: the ground, the measures and the
// header, and a section of text.

import 'dart:ui' show SemanticsRole;

import 'package:flutter/semantics.dart' show SemanticsTag;
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/text_link.dart';
import '../chat/transcript/markdown.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'page_data.dart';
import 'page_theme.dart';
import 'page_text.dart';

/// The level of a section's heading; the page's title is level 1.
const sectionLevel = sectionHeadingLevel;

/// The share of a section its heading takes, beside the text.
const _headingShare = 37, _textShare = 63;

/// A page of a site: [SiteHeader] and below it what [builder] returns, in one
/// column that scrolls and follows the room it gets.
class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.title,
    required this.site,
    this.links = const [],
    this.controller,
    this.width = PageSizes.content,
    this.fill = false,
    required this.builder,
  });

  /// What the page is called: the name of its main landmark, which tells
  /// one page from another where two are on screen.
  final String title;
  final PageLink site;
  final List<PageLink> links;
  final ScrollController? controller;

  /// The widest content beside the page's side padding.
  final double width;

  /// Whether the content fills the window's height instead of scrolling as
  /// one column, for a page whose middle scrolls between side columns.
  final bool fill;

  /// The content; `compact` where the page is as narrow as a phone.
  final List<Widget> Function(BuildContext context, bool compact) builder;

  @override
  Widget build(BuildContext context) =>
      PageTheme(child: AdaptiveLayout(builder: _page));

  Widget _page(BuildContext context, SizeClass sizeClass) {
    final compact = sizeClass.isCompact;
    final side = compact ? Space.lg : Space.xl;
    if (fill) return _filled(context, compact, side);
    return ColoredBox(
      color: context.colors.desk,
      child: SingleChildScrollView(
        controller: controller,
        child: SelectableRegion(
          selectionControls: emptyTextSelectionControls,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width + side * 2),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  side,
                  compact ? Space.xl - Space.xxs : Space.xxl + Space.sm,
                  side,
                  compact ? Space.xxxl : Space.xxxl + Space.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SiteHeader(site: site, links: links),
                    Semantics(
                      container: true,
                      explicitChildNodes: true,
                      role: SemanticsRole.main,
                      label: title,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: builder(context, compact),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _filled(BuildContext context, bool compact, double side) => ColoredBox(
    color: context.colors.desk,
    child: SelectableRegion(
      selectionControls: emptyTextSelectionControls,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width + side * 2),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              side,
              compact ? Space.xl - Space.xxs : Space.xxl + Space.sm,
              side,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SiteHeader(site: site, links: links),
                Expanded(
                  child: Semantics(
                    container: true,
                    explicitChildNodes: true,
                    role: SemanticsRole.main,
                    label: title,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: builder(context, compact),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Between two parts of a page.
double pageApart(bool compact) =>
    compact ? Space.xxl + Space.sm : Space.xxxl + Space.sm;

/// Sends the links of a Markdown text on; null where nothing answers them, so
/// that a link of a web page is followed as it is.
ValueChanged<String>? pageLinkTap(BuildContext context) =>
    Actions.handler(context, OpenLinkIntent(Uri())) == null
    ? null
    : (link) {
        final uri = Uri.tryParse(link);
        if (uri != null) Actions.maybeInvoke(context, OpenLinkIntent(uri));
      };

/// Scrolls to the part of the page below [context] that has the
/// [Semantics.identifier] [id], for a link such as `#projects`. Whether there
/// is one.
bool showPagePart(BuildContext context, String id) {
  Element? found;
  void look(Element one) {
    if (found != null) return;
    if (one.widget case Semantics(:final properties)
        when properties.identifier == id) {
      found = one;
    } else {
      one.visitChildren(look);
    }
  }

  context.visitChildElements(look);
  if (found == null) return false;
  Scrollable.ensureVisible(
    found!,
    duration: Motion.of(context).standard,
    curve: Motion.ease,
  );
  return true;
}

/// The site's name at the start of a page and [links] at the end, or below it
/// where they do not fit.
class SiteHeader extends StatelessWidget {
  const SiteHeader({super.key, required this.site, this.links = const []});
  final PageLink site;
  final List<PageLink> links;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      tagForChildren: const SemanticsTag('header'),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Space.xxl,
        runSpacing: Space.md,
        children: [
          TextLink(
            site.label,
            uri: site.uri,
            quiet: true,
            style: PageType.name.style(ink, compact: false),
          ),
          if (links.isNotEmpty)
            Semantics(
              container: true,
              explicitChildNodes: true,
              role: SemanticsRole.navigation,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.sm),
                child: Wrap(
                  spacing: Space.xl + Space.xxs,
                  children: [
                    for (final link in links)
                      TextLink(
                        link.label,
                        uri: link.uri,
                        quiet: true,
                        style: PageType.body.style(
                          ink,
                          compact: context.sizeClass.isCompact,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A piece of a page's text, its [heading] beside it where there is room.
class PageSection extends StatelessWidget {
  const PageSection(
    this.heading,
    this.markdown, {
    super.key,
    required this.compact,
    this.headingKey,
    this.headingFocus,
    this.headingId,
    this.level = sectionLevel,
    this.stacked = false,
    this.onLinkTap,
    this.top = true,
    this.child,
  });
  final String? heading;
  final String markdown;
  final bool compact;

  /// The heading's place on the page, for a link that scrolls to it.
  final Key? headingKey;

  /// What takes the focus when a link scrolls to the heading.
  final FocusNode? headingFocus;

  /// The name of the heading as a part of the page, for [showPagePart] and a
  /// link such as `#resizing`.
  final String? headingId;

  /// The level of [heading], a section or a heading below one.
  final int level;

  /// Whether the heading stands above its [markdown] even on a wide page.
  final bool stacked;

  /// Sends a link of [markdown] on; the page's own by default.
  final ValueChanged<String>? onLinkTap;

  /// Whether the section leaves a gap above it.
  final bool top;

  /// Content in place of [markdown], such as a table.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    final text =
        child ??
        LeanMarkdownRenderer(body: PageType.body.style(ink, compact: compact))
            .build(
              context,
              markdown,
              onLinkTap: onLinkTap ?? pageLinkTap(context),
            );
    Widget? title;
    if (heading case final heading?) {
      final words = Semantics(
        identifier: headingId,
        header: true,
        headingLevel: level,
        child: Text(
          heading,
          style:
              (level == sectionLevel ? PageType.heading : PageType.subheading)
                  .style(ink, compact: compact),
        ),
      );
      title = headingKey == null && headingFocus == null
          ? words
          : Focus(
              key: headingKey,
              focusNode: headingFocus,
              canRequestFocus: true,
              skipTraversal: true,
              child: words,
            );
    }
    if (title == null) {
      return Padding(
        padding: EdgeInsets.only(top: top ? pageApart(compact) : 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Layout.textWidth),
            child: text,
          ),
        ),
      );
    }
    if (level != sectionLevel || stacked) {
      return Padding(
        padding: EdgeInsets.only(top: top ? pageApart(compact) : 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            title,
            Gap(compact ? Space.lg - Space.hair : Space.xl - Space.xxs),
            text,
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.only(top: top ? pageApart(compact) : 0),
      child: PageHeadingRows(heading: title, content: text),
    );
  }
}

/// A [heading] beside its [content] from the expanded room, above it
/// otherwise, as a section of a page puts them.
class PageHeadingRows extends StatelessWidget {
  const PageHeadingRows({
    super.key,
    required this.heading,
    required this.content,
  });
  final Widget heading;
  final Widget content;

  @override
  Widget build(BuildContext context) {
    final beside = context.sizeClass.atLeast(SizeClass.expanded);
    // One Flex both ways, so that a link in the text keeps the focus.
    return Flex(
      direction: beside ? Axis.horizontal : Axis.vertical,
      crossAxisAlignment: beside
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.stretch,
      mainAxisSize: beside ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Expanded(flex: beside ? _headingShare : 0, child: heading),
        Expanded(
          flex: beside ? _textShare : 0,
          child: Padding(
            padding: beside
                ? const EdgeInsets.only(left: Space.xl + Space.xxs)
                : const EdgeInsets.only(top: Space.lg - Space.hair),
            child: content,
          ),
        ),
      ],
    );
  }
}
