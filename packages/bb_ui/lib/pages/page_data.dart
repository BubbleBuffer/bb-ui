// What the page templates are filled with: plain data, the same in any app.

import 'package:flutter/widgets.dart';

/// A place a page links to.
@immutable
class PageLink {
  const PageLink(this.label, this.uri);
  final String label;
  final Uri uri;
}

/// A picture in a page's text.
@immutable
class PagePicture {
  const PagePicture(this.image, {this.dark, required this.size});
  final ImageProvider image;

  /// The picture for a dark page, if there is another one.
  final ImageProvider? dark;

  /// Its measures, for its shape: the page keeps its place until it is there.
  final Size size;
}

/// One project, as its Markdown file says it: the fields of its front matter,
/// its text, and the [demo] a host may put beside them.
@immutable
class ProjectInfo {
  const ProjectInfo({
    required this.title,
    required this.tagline,
    required this.uri,
    this.stage,
    this.icon,
    this.tint,
    this.wide = false,
    this.body = '',
    this.pictures = const {},
    this.links = const [],
    this.demo,
  });

  final String title, tagline;

  /// The project's own page.
  final Uri uri;

  /// How far it is, such as "Work in progress".
  final String? stage;

  /// Its app icon, a full square.
  final ImageProvider? icon;

  /// The colour mixed into its card; null for a plain one.
  final Color? tint;

  /// Whether its card takes a whole row.
  final bool wide;

  /// The text of its own page, in Markdown.
  final String body;

  /// The pictures [body] names, by the name it has for them.
  final Map<String, PagePicture> pictures;

  /// Where else it is found, such as its source or the app itself.
  final List<PageLink> links;

  /// Something of the project to try, on its card and its page.
  final WidgetBuilder? demo;
}

/// One post, as its Markdown file says it: the fields of its front matter, its
/// text and the pictures it names.
@immutable
class PostInfo {
  const PostInfo({
    required this.uri,
    required this.title,
    required this.date,
    required this.summary,
    this.body = '',
    this.tint,
    this.pictures = const {},
    this.cover,
    this.coverAlt,
  });

  /// The post's own page.
  final Uri uri;
  final String title;
  final DateTime date;
  final String summary;

  /// The text of its page, in Markdown.
  final String body;

  /// The colour mixed into its opening panel; null for a plain one.
  final Color? tint;

  /// The pictures [body] names, by the name it has for them.
  final Map<String, PagePicture> pictures;

  /// The picture at the end of its opening panel, if it has one.
  final PagePicture? cover;

  /// What [cover] shows, for a screen reader.
  final String? coverAlt;
}

/// One page of a wiki, as its Markdown says it: its title, its place, its text
/// and the pictures it names.
@immutable
class WikiInfo {
  const WikiInfo({
    required this.url,
    required this.title,
    this.text = '',
    this.pictures = const {},
  });

  /// The page's own address.
  final Uri url;
  final String title;

  /// The text of its page, in Markdown.
  final String text;

  /// The pictures [text] names, by the name it has for them.
  final Map<String, PagePicture> pictures;
}

/// A node of a wiki's list of pages: a page, or a folder of pages.
@immutable
class WikiEntry {
  const WikiEntry({
    required this.title,
    this.menu,
    this.url,
    this.children = const [],
  });

  final String title;

  /// A short name for the page list, when [title] is too long for it.
  final String? menu;

  /// Where the page leads; null for a folder that is only a heading.
  final Uri? url;
  final List<WikiEntry> children;
}
