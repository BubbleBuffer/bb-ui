// The wiki page's parts that a browser does in its own way: its list of pages
// and the columns around it.

import 'dart:ui' show SemanticsRole;

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../dialogs/panel.dart';
import '../layout/layout.dart';
import '../lists/tree_row.dart';
import '../tokens.dart';
import 'page_data.dart';
import 'page_theme.dart';

/// The deepest nesting of the wiki's list of pages.
const _maxDepth = 2;

const _leftKey = ValueKey('wiki-left');
const _middleKey = ValueKey('wiki-middle');
const _rightKey = ValueKey('wiki-right');

/// The wiki's [entries] as a tree of links, the folders in [open] expanded.
class WikiPageList extends StatelessWidget {
  const WikiPageList({
    super.key,
    required this.entries,
    required this.name,
    required this.open,
    required this.selected,
    required this.onSelect,
    required this.onToggle,
  });
  final List<WikiEntry> entries;
  final String name;

  /// The expanded folders, each by the places of it and its folders, such as
  /// `2.0`.
  final Set<String> open;
  final bool Function(WikiEntry entry) selected;
  final ValueChanged<WikiEntry> onSelect;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    void add(List<WikiEntry> entries, String prefix, int depth) {
      for (var i = 0; i < entries.length; i++) {
        final entry = entries[i];
        final key = prefix.isEmpty ? '$i' : '$prefix.$i';
        final children = entry.children.isNotEmpty;
        final expanded = open.contains(key);
        rows.add(
          TreeRow(
            key: ValueKey('wiki-row-$prefix-$i'),
            label: entry.menu ?? entry.title,
            maxLines: entry.menu == null ? 2 : 1,
            depth: depth > _maxDepth ? _maxDepth : depth,
            expanded: children ? expanded : null,
            onToggleExpanded: children ? () => onToggle(key) : null,
            selected: selected(entry),
            linkUrl: entry.url,
            intent: (press) => entry.url != null
                ? Run(() => onSelect(entry), id: 'wiki-page-${entry.url}')
                : Run(() => onToggle(key), id: 'wiki-folder-$key'),
          ),
        );
        if (children && expanded) add(entry.children, key, depth + 1);
      }
    }

    add(entries, '', 0);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.navigation,
      label: name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: rows,
      ),
    );
  }
}

/// The wiki's list of pages under its [name], a page and its [contents], side
/// by side, each scrolling by itself. Where [contents] has no room it gives way
/// first, then the list, which then opens in a panel from a button.
class WikiColumns extends StatelessWidget {
  const WikiColumns({
    super.key,
    required this.name,
    required this.compact,
    required this.pages,
    required this.page,
    required this.contents,
    required this.onPanel,
    required this.resolve,
    this.controller,
  });
  final String name;
  final bool compact;

  /// The list of pages.
  final WidgetBuilder pages;

  /// The page; [opener] opens the list where it does not stand beside.
  final Widget Function(BuildContext context, Widget? opener) page;
  final Widget? contents;

  /// Told when the panel with the list opens and closes.
  final ValueChanged<bool> onPanel;

  /// Where a link in the page's text leads, or null for nowhere.
  final Uri? Function(String link) resolve;
  final ScrollController? controller;

  Future<void> _openPanel(BuildContext context) async {
    onPanel(true);
    await showPanel<void>(
      context,
      title: name,
      builder: (context) => PageTheme(child: Builder(builder: pages)),
    );
    onPanel(false);
  }

  @override
  Widget build(BuildContext context) {
    final two = PageSizes.facts + Space.xxl + Layout.textWidth;
    final three = PageSizes.facts * 2 + Space.xxl * 2 + Layout.textWidth;
    final ink = context.colors.textPrimary;
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.maxWidth;
        final showLeft = room >= two;
        final showRight = room >= three;
        final bottom = EdgeInsets.only(
          bottom: compact ? Space.xxxl : Space.xxxl + Space.xl,
        );
        final opener = showLeft
            ? null
            : Padding(
                padding: EdgeInsets.only(bottom: compact ? Space.lg : Space.xl),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Button.secondary(
                    label: 'Pages',
                    intent: Run.open(
                      () => _openPanel(context),
                      id: 'wiki-pages',
                    ),
                  ),
                ),
              );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showLeft)
              SizedBox(
                key: _leftKey,
                width: PageSizes.facts,
                child: SingleChildScrollView(
                  padding: bottom,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        style: PageType.name.style(ink, compact: compact),
                      ),
                      Gap(compact ? Space.sm : Space.md),
                      Builder(builder: pages),
                    ],
                  ),
                ),
              ),
            if (showLeft) const Gap(Space.xxl),
            Expanded(
              key: _middleKey,
              child: SingleChildScrollView(
                controller: controller,
                padding: bottom,
                child: page(context, opener),
              ),
            ),
            if (showRight) const Gap(Space.xxl),
            if (showRight)
              SizedBox(
                key: _rightKey,
                width: PageSizes.facts,
                child: contents == null
                    ? null
                    : SingleChildScrollView(padding: bottom, child: contents),
              ),
          ],
        );
      },
    );
  }
}
