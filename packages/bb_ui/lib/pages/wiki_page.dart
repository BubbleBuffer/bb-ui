// A wiki page beside the wiki's list of pages and, where there is room, its
// own contents.

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../layout/card_rows.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'page_data.dart';
import 'page_frame.dart';
import 'page_parts.dart';
import 'page_text.dart';
import 'wiki_parts.dart';

/// The extension of a Markdown document, left off a link to one.
const _markdown = '.md';

/// One page of a wiki, beside the wiki's [entries] and, where there is room,
/// the headings of this page.
///
/// The left column is the list under [name], with the current page selected
/// and its branch open. Where the right column does not fit it gives way
/// first, then the left column, whose list opens from a button above the
/// title. Links between documents lead to their pages; others go on as
/// [OpenLinkIntent]s. At the end are links to the pages either side.
class WikiPage extends StatefulWidget {
  const WikiPage({
    super.key,
    required this.page,
    required this.entries,
    required this.name,
    required this.site,
    this.links = const [],
    this.controller,
  });

  final WikiInfo page;
  final List<WikiEntry> entries;

  /// The wiki's name, above its list of pages.
  final String name;

  /// The name of the site, and where it leads.
  final PageLink site;

  /// The links beside the [site]'s name.
  final List<PageLink> links;
  final ScrollController? controller;

  @override
  State<WikiPage> createState() => _WikiPageState();
}

class _WikiPageState extends State<WikiPage> {
  late List<PageTextSection> _sections;
  List<PageHeading> _headings = const [];
  final ValueNotifier<Set<String>> _open = ValueNotifier(const {});
  bool _panelOpen = false;

  @override
  void initState() {
    super.initState();
    _read();
    _open.value = _branchTo(widget.page.url);
  }

  @override
  void didUpdateWidget(WikiPage old) {
    super.didUpdateWidget(old);
    if (old.page.text != widget.page.text) {
      _forget();
      _read();
    }
    if (old.page.url != widget.page.url || old.entries != widget.entries) {
      final open = _branchTo(widget.page.url);
      if (open.isNotEmpty) _open.value = {..._open.value, ...open};
    }
  }

  void _read() {
    _sections = pageSections(widget.page.text);
    _headings = [
      for (final section in _sections)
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
    _open.dispose();
    super.dispose();
  }

  /// The paths of the folders above the page at [url].
  Set<String> _branchTo(Uri url) {
    final keys = <String>{};
    bool walk(List<WikiEntry> entries, String prefix) {
      var found = false;
      for (var i = 0; i < entries.length; i++) {
        final entry = entries[i];
        final key = prefix.isEmpty ? '$i' : '$prefix.$i';
        if (entry.url != null && _samePage(entry.url!, url)) found = true;
        if (entry.children.isNotEmpty && walk(entry.children, key)) {
          keys.add(key);
          found = true;
        }
      }
      return found;
    }

    walk(widget.entries, '');
    return keys;
  }

  /// The pages the list links to, in order.
  List<WikiEntry> _pages() {
    final pages = <WikiEntry>[];
    void walk(List<WikiEntry> entries) {
      for (final entry in entries) {
        if (entry.url != null) pages.add(entry);
        walk(entry.children);
      }
    }

    walk(widget.entries);
    return pages;
  }

  static String _path(Uri uri) {
    var path = uri.path;
    while (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    return path;
  }

  static bool _samePage(Uri a, Uri b) => _path(a) == _path(b);

  static String? _lastSegment(String path) {
    final parts = path.split('/').where((part) => part.isNotEmpty);
    return parts.isEmpty ? null : parts.last;
  }

  static String _withoutMarkdown(String name) =>
      name.toLowerCase().endsWith(_markdown)
      ? name.substring(0, name.length - _markdown.length)
      : name;

  /// Where a link in the page's text leads: another page's address, with the
  /// link's fragment, or the link itself when it leaves the site; null for a
  /// document the wiki does not have.
  Uri? _resolve(String link) {
    final uri = Uri.tryParse(link.trim());
    if (uri == null) return null;
    if (uri.hasScheme || uri.hasAuthority) return uri;
    final pages = _pages();
    Uri? pageAt(String path) {
      for (final page in pages) {
        if (_path(page.url!) == path) return page.url;
      }
      return null;
    }

    if (uri.path.isEmpty) {
      final current = pageAt(_path(widget.page.url));
      if (current == null) return null;
      return uri.hasFragment
          ? current.replace(fragment: uri.fragment)
          : current;
    }
    final base = widget.page.url;
    final candidate = uri.path.startsWith('/')
        ? Uri(path: uri.path)
        : base.resolveUri(Uri(path: uri.path));
    final path = _path(candidate);
    final exact = pageAt(path);
    if (exact != null) return _withFragment(exact, uri);
    final without = _path(Uri(path: _withoutMarkdown(path)));
    final named = pageAt(without);
    if (named != null) return _withFragment(named, uri);
    final name = _lastSegment(without)?.toLowerCase();
    if (name == null) return null;
    for (final page in pages) {
      final last = _lastSegment(_path(page.url!));
      if (last != null && _withoutMarkdown(last).toLowerCase() == name) {
        return _withFragment(page.url!, uri);
      }
    }
    return null;
  }

  static Uri _withFragment(Uri uri, Uri link) =>
      link.hasFragment ? uri.replace(fragment: link.fragment) : uri;

  /// Passes a link of the page's text on when the wiki knows where it leads.
  ValueChanged<String> _linkTap(BuildContext context) => (link) {
    final target = _resolve(link);
    if (target != null) Actions.maybeInvoke(context, OpenLinkIntent(target));
  };

  void _toggle(String key) {
    final open = Set<String>.of(_open.value);
    if (!open.remove(key)) open.add(key);
    _open.value = open;
  }

  void _select(WikiEntry entry) {
    final url = entry.url;
    if (url == null) return;
    if (_panelOpen) {
      _panelOpen = false;
      Navigator.of(context).maybePop();
    }
    Actions.maybeInvoke(context, OpenLinkIntent(url));
  }

  Widget _list(BuildContext context) => ValueListenableBuilder<Set<String>>(
    valueListenable: _open,
    builder: (context, open, _) => WikiPageList(
      entries: widget.entries,
      name: widget.name,
      open: open,
      selected: (entry) =>
          entry.url != null && _samePage(entry.url!, widget.page.url),
      onSelect: _select,
      onToggle: _toggle,
    ),
  );

  Widget _middle(BuildContext context, bool compact, Widget? opener) {
    final page = widget.page;
    final ink = context.colors.textPrimary;
    final children = <Widget>[];
    if (opener != null) children.add(opener);
    children.add(
      Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          page.title,
          style: PageType.title.style(ink, compact: compact),
        ),
      ),
    );
    final gap = compact ? Space.lg - Space.hair : Space.xl - Space.xxs;
    var started = false;
    var heading = 0;
    void start() {
      if (!started) {
        children.add(Gap(gap));
        started = true;
      }
    }

    final tap = _linkTap(context);
    for (final section in _sections) {
      final current = section.heading == null ? null : _headings[heading++];
      if (section.parts.isEmpty) {
        final top = started;
        start();
        children.add(
          PageSection(
            section.heading,
            '',
            compact: compact,
            level: section.level,
            stacked: true,
            top: top,
            headingKey: current?.key,
            headingFocus: current?.focus,
            headingId: section.id,
          ),
        );
        continue;
      }
      for (final (i, part) in section.parts.indexed) {
        final first = i == 0;
        final top = started;
        start();
        final title = first ? section.heading : null;
        final key = first ? current?.key : null;
        final focus = first ? current?.focus : null;
        final id = first ? section.id : null;
        switch (part) {
          case PageWords(:final text):
            children.add(
              PageSection(
                title,
                text,
                compact: compact,
                level: section.level,
                stacked: true,
                top: top,
                headingKey: key,
                headingFocus: focus,
                headingId: id,
                onLinkTap: tap,
              ),
            );
          case PagePictures(:final all):
            final gallery = PageGallery(all, page.pictures);
            children.add(
              title == null
                  ? Padding(
                      padding: EdgeInsets.only(
                        top: top ? pageApart(compact) : 0,
                      ),
                      child: gallery,
                    )
                  : PageSection(
                      title,
                      '',
                      compact: compact,
                      level: section.level,
                      stacked: true,
                      top: top,
                      headingKey: key,
                      headingFocus: focus,
                      headingId: id,
                      child: gallery,
                    ),
            );
          case PageTable table:
            children.add(
              PageSection(
                title,
                '',
                compact: compact,
                level: section.level,
                stacked: true,
                top: top,
                headingKey: key,
                headingFocus: focus,
                headingId: id,
                onLinkTap: tap,
                child: PageTableBlock(table, compact: compact, onLinkTap: tap),
              ),
            );
        }
      }
    }

    final pages = _pages();
    final at = pages.indexWhere(
      (entry) => entry.url != null && _samePage(entry.url!, page.url),
    );
    final previous = at > 0 ? pages[at - 1] : null;
    final next = at >= 0 && at + 1 < pages.length ? pages[at + 1] : null;
    if (previous != null || next != null) {
      children.add(
        Padding(
          padding: EdgeInsets.only(top: pageApart(compact)),
          child: CardRows(
            gap: compact ? Space.md : Space.lg,
            minCardWidth: PageSizes.card,
            children: [
              if (previous != null)
                PageEndCard(
                  'Previous',
                  PageLink(previous.title, previous.url!),
                  compact: compact,
                ),
              if (next != null)
                PageEndCard(
                  'Next',
                  PageLink(next.title, next.url!),
                  compact: compact,
                ),
            ],
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Layout.textWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasContents = _headings.length >= 2;
    final three = PageSizes.facts * 2 + Space.xxl * 2 + Layout.textWidth;
    return PageFrame(
      title: widget.page.title,
      site: widget.site,
      links: widget.links,
      controller: widget.controller,
      width: three,
      fill: true,
      builder: (context, compact) => [
        Gap(compact ? Space.xl : Space.xxl),
        Expanded(
          child: WikiColumns(
            name: widget.name,
            compact: compact,
            controller: widget.controller,
            pages: _list,
            page: (context, opener) => _middle(context, compact, opener),
            contents: hasContents
                ? PageContents(_headings, compact: compact, landmark: true)
                : null,
            onPanel: (open) => _panelOpen = open,
            resolve: _resolve,
          ),
        ),
      ],
    );
  }
}
