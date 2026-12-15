// The catalog page: a top bar of switches, a sidebar of sections and one
// scrolling page with every section in order.

import 'dart:math' as math;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import 'catalog_model.dart';
import 'catalog_state.dart';
import 'catalog_tokens.dart';
import 'registry.dart';

class CatalogPage extends StatelessWidget {
  const CatalogPage({super.key, required this.controller});

  final CatalogController controller;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ColoredBox(
      color: c.bgPrimary,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= Chrome.sidebarMinWindow;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TopBar(
                  controller: controller,
                  menuHeight: constraints.maxHeight * Chrome.menuSheetShare,
                  showMenu: !wide,
                ),
                const HLine(),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (wide) ...[
                        SizedBox(
                          width: Chrome.sidebar,
                          child: Sidebar(controller: controller),
                        ),
                        const VLine(height: double.infinity),
                      ],
                      Expanded(child: _ContentFrame(controller: controller)),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The switches, applied to everything at once.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.controller,
    required this.menuHeight,
    required this.showMenu,
  });

  final CatalogController controller;
  final double menuHeight;
  final bool showMenu;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.lg,
            vertical: Space.sm,
          ),
          child: Row(
            spacing: Space.lg,
            children: [
              if (showMenu)
                IconBtn(
                  Ico.sidebar,
                  size: ControlSize.lg,
                  semanticLabel: 'Sections',
                  intent: RunIntent(
                    (ctx) => showSheet<void>(
                      ctx,
                      (_) => _MenuSheet(
                        controller: controller,
                        height: menuHeight,
                      ),
                    ),
                  ),
                ),
              Text('bb_ui', style: tsDisplay(context.type.h3, c.textPrimary)),
              Segmented<bool>(
                value: controller.dark,
                options: const [
                  SegmentOption(value: false, label: 'Light', icon: Ico.sun),
                  SegmentOption(value: true, label: 'Dark', icon: Ico.moon),
                ],
                intent: SetDarkIntent.new,
              ),
              Segmented<ThemeProfile>(
                value: controller.profile,
                options: [
                  for (final (name, profile) in CatalogController.profiles)
                    SegmentOption(value: profile, label: name),
                ],
                intent: SetProfileIntent.new,
              ),
              Segmented<bool>(
                value: controller.touch,
                options: const [
                  SegmentOption(
                    value: false,
                    label: 'Pointer',
                    icon: Ico.pointer,
                  ),
                  SegmentOption(
                    value: true,
                    label: 'Touch',
                    icon: Ico.smartphone,
                  ),
                ],
                intent: SetTouchIntent.new,
              ),
              Segmented<bool>(
                value: controller.phone,
                options: const [
                  SegmentOption(value: false, label: 'Full', icon: Ico.monitor),
                  SegmentOption(
                    value: true,
                    label: 'Phone',
                    icon: Ico.smartphone,
                  ),
                ],
                intent: SetPhoneIntent.new,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The sidebar as a sheet, on a window too narrow for it.
class _MenuSheet extends StatelessWidget {
  const _MenuSheet({required this.controller, required this.height});

  final CatalogController controller;
  final double height;

  @override
  Widget build(BuildContext context) => Actions(
    actions: {
      GoIntent: CallbackAction<GoIntent>(
        onInvoke: (intent) {
          Navigator.of(context).pop();
          controller.go(intent.link);
          return null;
        },
      ),
    },
    child: SheetSurface(
      children: [
        SizedBox(
          height: height,
          child: Sidebar(controller: controller),
        ),
      ],
    ),
  );
}

/// The search and the list of sections, components and scenes.
class Sidebar extends StatelessWidget {
  const Sidebar({super.key, required this.controller});

  final CatalogController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final query = controller.query;
      final found = [
        for (final section in sections)
          if (section.find(query).isNotEmpty) (section, section.find(query)),
      ];
      final sceneList = [
        for (final scene in scenes)
          if (scene.title.toLowerCase().contains(query) || query.isEmpty) scene,
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(Space.md),
            child: SearchField(
              controller: controller.search,
              focusNode: controller.searchFocus,
              placeholder: 'Find a component',
              onChanged: (_) {},
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                Space.sm,
                0,
                Space.sm,
                Space.lg,
              ),
              children: [
                for (final (section, entries) in found) ...[
                  TreeRow(
                    label: section.title,
                    selected: controller.inView == section.id,
                    intent: (_) => GoIntent(section.link),
                  ),
                  if (query.isNotEmpty)
                    for (final entry in entries)
                      TreeRow(
                        label: entry.name,
                        depth: 1,
                        intent: (_) => GoIntent(entry.link),
                      ),
                ],
                if (sceneList.isNotEmpty) ...[
                  const Gap(Space.md),
                  const SectionLabel('Scenes'),
                  for (final scene in sceneList)
                    TreeRow(
                      label: scene.title,
                      selected: controller.inView == 'scene/${scene.id}',
                      intent: (_) => GoIntent(scene.link),
                    ),
                ],
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// The area right of the sidebar: full width, or a phone's width. Routes the
/// examples open stay inside it, in their own navigator, at that size.
class _ContentFrame extends StatelessWidget {
  const _ContentFrame({required this.controller});

  final CatalogController controller;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ColoredBox(
      color: c.desk,
      child: LayoutBuilder(
        builder: (context, constraints) => ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final width = controller.phone
                ? math.min(constraints.maxWidth, Chrome.phone)
                : constraints.maxWidth;
            return Center(
              child: SizedBox(
                width: width,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.bgPrimary,
                    border: controller.phone
                        ? Border.symmetric(
                            vertical: BorderSide(color: c.border),
                          )
                        : null,
                  ),
                  child: MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(size: Size(width, constraints.maxHeight)),
                    child: SizeClassScope(
                      sizeClass: SizeClass.forWidth(width),
                      child: _Pages(controller: controller),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Pages extends StatefulWidget {
  const _Pages({required this.controller});

  final CatalogController controller;

  @override
  State<_Pages> createState() => _PagesState();
}

class _PagesState extends State<_Pages> {
  @override
  Widget build(BuildContext context) => Navigator(
    onGenerateRoute: (settings) => PageRouteBuilder<void>(
      settings: settings,
      pageBuilder: (context, animation, secondary) =>
          _Content(controller: widget.controller),
    ),
  );
}

/// Every section in order on one scrolling page, or a scene whole.
class _Content extends StatefulWidget {
  const _Content({required this.controller});

  final CatalogController controller;

  @override
  State<_Content> createState() => _ContentState();
}

class _ContentState extends State<_Content> {
  int _handled = 0;

  CatalogController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.addListener(_check);
    // A link in the address bar scrolls once the page has been laid out.
    _handled = _c.scrollRequests - 1;
    _check();
  }

  @override
  void dispose() {
    _c.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (_handled == _c.scrollRequests) return;
    _handled = _c.scrollRequests;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToLink());
  }

  Future<void> _scrollToLink() async {
    if (!mounted) return;
    final link = _c.link;
    if (_c.scene != null) return _c.scrolled();
    final ctx = _c.keyFor(link)?.currentContext;
    if (ctx != null) {
      await Scrollable.ensureVisible(
        ctx,
        duration: Chrome.scroll,
        curve: Motion.ease,
      );
    } else if (_c.scroll.hasClients) {
      await _c.scroll.animateTo(0, duration: Chrome.scroll, curve: Motion.ease);
    }
    _c.scrolled();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _c,
    builder: (context, _) {
      final scene = _c.scene;
      if (scene != null) return scene.builder(context);
      return _Catalog(controller: _c);
    },
  );
}

class _Catalog extends StatelessWidget {
  const _Catalog({required this.controller});

  final CatalogController controller;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final query = controller.query;
    final found = [
      for (final section in sections)
        if (section.find(query).isNotEmpty) (section, section.find(query)),
    ];
    final pad = context.adaptive(
      compact: Space.lg,
      medium: Space.xl,
      expanded: Space.xxl,
    );
    return KeyedSubtree(
      key: controller.viewportKey,
      child: SingleChildScrollView(
        controller: controller.scroll,
        padding: EdgeInsets.all(pad),
        child: Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Chrome.contentMax),
            child: found.isEmpty
                ? const EmptyState(
                    icon: Ico.search,
                    title: 'No component matches',
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Space.xxxl,
                    children: [
                      for (final (section, entries) in found)
                        Column(
                          key: controller.sectionKeys[section.id],
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: Space.xxl,
                          children: [
                            Text(
                              section.title,
                              style: tsDisplay(context.type.h1, c.textPrimary),
                            ),
                            for (final entry in entries)
                              _EntryView(
                                key: controller.entryKeys[entry.name],
                                entry: entry,
                                query: query,
                              ),
                          ],
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _EntryView extends StatelessWidget {
  const _EntryView({super.key, required this.entry, required this.query});

  final CatalogEntry entry;
  final String query;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Space.xxs,
          children: [
            Text(
              entry.name,
              style: ts(
                context.type.title,
                c.textPrimary,
                weight: Weight.strong,
              ),
            ),
            if (entry.also.isNotEmpty)
              Text(
                entry.also.join('  '),
                style: ts(context.type.caption, c.textTertiary, mono: true),
              ),
          ],
        ),
        entry.builder(context, query),
        const HLine(),
      ],
    );
  }
}
