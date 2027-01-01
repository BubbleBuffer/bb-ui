// That the cards of a home page keep their state, and its links are links.

import 'dart:convert';

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat/theme/bb_theme.dart';
import 'package:bb_ui/pages.dart';
import 'package:bb_ui/pages/page_parts.dart';
import 'package:bb_ui/pages/page_text.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _pixel = MemoryImage(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
    'WjR9awAAAABJRU5ErkJggg==',
  ),
);

void main() {
  testWidgets('a table cell is read where it is drawn', (tester) async {
    final handle = tester.ensureSemantics();
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MediaQuery.fromView(
        view: tester.view,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: BbThemeScope(
            brightness: Brightness.light,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 240,
                child: PageTableBlock(
                  PageTable(
                    header: const ['Cat', 'Note'],
                    align: const [],
                    rows: const [
                      ['Mia', 'asleep'],
                      ['Tom', 'a note long enough to take several lines here'],
                    ],
                  ),
                  compact: false,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // The short cell of a tall row, in the semantics tree's own coordinates.
    final node = tester.getSemantics(find.text('Tom', findRichText: true));
    var rect = node.rect;
    for (var n = node; n.parent != null; n = n.parent!) {
      if (n.transform != null) {
        rect = MatrixUtils.transformRect(n.transform!, rect);
      }
    }
    final drawn = tester.getTopLeft(find.text('Tom', findRichText: true));
    expect(rect.topLeft, drawn);
    handle.dispose();
  });

  testWidgets('a text link sends its address and says it is a link', (
    tester,
  ) async {
    final opened = <Uri>[];
    final uri = Uri.parse('projects/one/');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: AppTheme.profile(
          profile: ThemeProfile.standard,
          dark: false,
          child: Actions(
            actions: {
              OpenLinkIntent: CallbackAction<OpenLinkIntent>(
                onInvoke: (intent) => opened.add(intent.uri),
              ),
            },
            child: Center(
              child: TextLink('One', uri: uri, style: const TextStyle()),
            ),
          ),
        ),
      ),
    );
    final node = tester.getSemantics(find.text('One'));
    expect(node, isSemantics(label: 'One', isLink: true));
    expect(node.getSemanticsData().linkUrl, uri);
    await tester.tap(find.text('One'));
    expect(opened, [uri]);
  });

  testWidgets('a page draws its outlines in ink and its buttons larger', (
    tester,
  ) async {
    late AppColors page;
    Widget button() => Button.secondary(label: 'Go', intent: Run(() {}));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: AppTheme.profile(
          profile: ThemeProfile.standard,
          dark: true,
          child: Column(
            children: [
              button(),
              PageTheme(
                child: Builder(
                  builder: (context) {
                    page = context.colors;
                    return button();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final app = AppColors.darkTheme;
    expect((page.edge, page.focus), (app.textPrimary, app.textPrimary));
    expect(app.edge, isNot(app.textPrimary));
    expect(page.withAccent(app.focus).edge, page.edge);
    final buttons = find.byType(Button);
    expect(tester.getSize(buttons.first).height, ControlSize.lg.height);
    expect(tester.getSize(buttons.last).height, ControlSize.standard.height);
  });

  testWidgets('a home page puts its cards in rows where there is room, and '
      'their demos keep their state when that changes', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    ProjectInfo project(String name, {bool wide = false}) => ProjectInfo(
      title: name,
      tagline: 'What $name is',
      uri: Uri.parse('projects/$name/'),
      wide: wide,
      icon: wide ? _pixel : null,
      demo: (_) => _Counter(name),
    );
    tester.view.physicalSize = const Size(1200, 900);
    await tester.pumpWidget(
      MediaQuery.fromView(
        view: tester.view,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: BbThemeScope(
            brightness: Brightness.light,
            child: _overlay(
              ProjectHome(
                site: PageLink('Site', Uri.parse('/')),
                title: 'Projects',
                body: '## About\n\nText.',
                companion: (_, _, _) => const _Counter('Cat'),
                projects: [
                  project('One', wide: true),
                  project('Two'),
                  project('Three'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    Future<List<Rect>> cards(double width) async {
      tester.view.physicalSize = Size(width, 900);
      await tester.pump();
      return [
        for (final e in find.byType(ProjectCard).evaluate())
          tester.getRect(find.byWidget(e.widget)),
      ];
    }

    final [first, left, right] = await cards(1200);
    expect(find.byType(ProjectIcon), findsOne);
    expect(first.width, right.right - left.left);
    expect((right.top, right.height), (left.top, left.height));
    // It hangs over the edge of the cards.
    expect(tester.getCenter(find.text('Cat 0')).dy, lessThan(first.top));
    for (final name in ['Cat', 'One', 'Two']) {
      await tester.tap(find.text('$name 0'));
    }
    final phone = await cards(390);
    for (final counted in ['Cat 1', 'One 1', 'Two 1', 'Three 0']) {
      expect(find.text(counted), findsOne);
    }
    expect(phone[1].top, greaterThan(phone[0].bottom));
    expect(phone[2].top, greaterThan(phone[1].bottom));
    expect(phone[2].width, phone[0].width);
    await cards(1200);
    expect(find.text('One 1'), findsOne);
    expect(find.text('Two 1'), findsOne);
  });

  testWidgets(
    'a project page lays its text out by the room, and keeps the demo '
    'and the focus',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.view.physicalSize = const Size(1200, 900);
      final long = 'Long words. ' * 40;
      await tester.pumpWidget(
        MediaQuery.fromView(
          view: tester.view,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: BbThemeScope(
              brightness: Brightness.light,
              child: _overlay(
                ProjectPage(
                  site: PageLink('Site', Uri.parse('/')),
                  back: PageLink('All', Uri.parse('/#projects')),
                  project: ProjectInfo(
                    title: 'One',
                    tagline: 'What it is',
                    uri: Uri.parse('projects/one/'),
                    stage: 'Beta',
                    links: [
                      PageLink('Source', Uri.parse('https://example.com')),
                    ],
                    demo: (_) => const _Counter('Demo'),
                    body:
                        'Opening.\n\n![Wide](wide.png)\n![Tall](tall.png)\n\n'
                        '## Left\n\nShort.\n\n## Right\n\nShort too.\n\n'
                        '## Alone\n\n$long',
                    pictures: {
                      'wide.png': PagePicture(
                        _pixel,
                        size: const Size(1600, 1000),
                      ),
                      'tall.png': PagePicture(
                        _pixel,
                        size: const Size(500, 1000),
                      ),
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      Rect at(String text) => tester.getRect(find.text(text));
      Rect picture(String alt) => tester.getRect(
        find.byWidgetPredicate((w) => w is Image && w.semanticLabel == alt),
      );
      await tester.tap(find.text('Demo 0'));
      await tester.pump();
      Focus.of(tester.element(find.text('Source'))).requestFocus();
      await tester.pump();
      final focus = FocusManager.instance.primaryFocus;
      expect(at('Status').left, greaterThan(at('One').right));
      expect(picture('Tall').height, closeTo(picture('Wide').height, 1));
      expect(picture('Tall').left, greaterThan(picture('Wide').right));
      expect(at('Right').top, at('Left').top);

      tester.view.physicalSize = const Size(390, 900);
      await tester.pump();
      expect(at('Links').left, lessThan(200));
      expect(picture('Tall').top, greaterThan(picture('Wide').bottom));
      expect(at('Right').top, greaterThan(at('Left').bottom));
      expect(find.text('Demo 1'), findsOne);
      expect(FocusManager.instance.primaryFocus, focus);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a post lists its headings only from three, and a link scrolls to one '
    'and moves the focus there',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.view.physicalSize = const Size(1200, 900);
      Widget page(String body) => MediaQuery.fromView(
        key: UniqueKey(),
        view: tester.view,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: BbThemeScope(
            brightness: Brightness.light,
            child: _overlay(
              PostPage(
                site: PageLink('Site', Uri.parse('/')),
                post: PostInfo(
                  uri: Uri.parse('posts/one/'),
                  title: 'Post',
                  date: DateTime(2026, 12, 28),
                  summary: 'A summary.',
                  body: body,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(
        page('Opening.\n\n## One\n\nWords.\n\n## Two\n\nMore.'),
      );
      expect(find.text('On this page'), findsNothing);
      expect(find.widgetWithText(TextLink, 'One'), findsNothing);
      expect(find.widgetWithText(TextLink, 'Two'), findsNothing);

      final long = 'Words that fill a section. ' * 20;
      await tester.pumpWidget(
        page(
          'Opening.\n\n## One\n\n$long\n\n## Two\n\n$long\n\n'
          '## Three\n\n$long',
        ),
      );
      expect(find.text('On this page'), findsOne);
      expect(find.widgetWithText(TextLink, 'One'), findsOne);
      expect(find.widgetWithText(TextLink, 'Two'), findsOne);
      expect(find.widgetWithText(TextLink, 'Three'), findsOne);
      final heading = find.text('Three').last;
      expect(tester.getRect(heading).top, greaterThan(900));
      await tester.tap(find.widgetWithText(TextLink, 'Three'));
      await tester.pumpAndSettle();
      final rect = tester.getRect(heading);
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(900));
      expect(Focus.of(tester.element(heading)).hasFocus, isTrue);
      // The part being read is the current one of the list.
      bool current(String label) => tester
          .widget<TextLink>(find.widgetWithText(TextLink, label))
          .selected;
      expect([current('One'), current('Three')], [false, true]);
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pump();
      expect([current('One'), current('Three')], [true, false]);
    },
  );

  testWidgets('a post shows newer, older and all links only when given', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1200, 900);
    final opened = <Uri>[];
    Widget page({PageLink? newer, PageLink? older, PageLink? all}) =>
        MediaQuery.fromView(
          key: UniqueKey(),
          view: tester.view,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: BbThemeScope(
              brightness: Brightness.light,
              child: _overlay(
                Actions(
                  actions: {
                    OpenLinkIntent: CallbackAction<OpenLinkIntent>(
                      onInvoke: (intent) {
                        opened.add(intent.uri);
                        return null;
                      },
                    ),
                  },
                  child: PostPage(
                    site: PageLink('Site', Uri.parse('/')),
                    post: PostInfo(
                      uri: Uri.parse('posts/one/'),
                      title: 'Post',
                      date: DateTime(2026, 12, 28),
                      summary: 'A summary.',
                      body: 'Opening.\n\n## One\n\nWords.',
                    ),
                    newer: newer,
                    older: older,
                    all: all,
                  ),
                ),
              ),
            ),
          ),
        );

    await tester.pumpWidget(page());
    expect(find.text('Newer'), findsNothing);
    expect(find.text('Older'), findsNothing);
    expect(find.text('All posts'), findsNothing);

    final newer = PageLink('A later post', Uri.parse('posts/later/'));
    final older = PageLink('An earlier post', Uri.parse('posts/earlier/'));
    final all = PageLink('All posts', Uri.parse('posts/'));
    await tester.pumpWidget(page(newer: newer, older: older, all: all));
    expect(find.text('Newer'), findsOne);
    expect(find.text('Older'), findsOne);
    expect(find.text('A later post'), findsOne);
    expect(find.text('An earlier post'), findsOne);
    expect(find.text('All posts'), findsOne);
    await tester.tap(find.text('Newer'));
    await tester.pump();
    await tester.tap(find.text('An earlier post'));
    await tester.pump();
    await tester.tap(find.text('All posts'));
    await tester.pump();
    expect(opened, [newer.uri, older.uri, all.uri]);
  });

  testWidgets('a posts page puts the newest first, then six cards, and the '
      'rest under their years', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1200, 900);
    PostInfo post(String title, DateTime date) => PostInfo(
      uri: Uri.parse('posts/${title.toLowerCase().replaceAll(' ', '-')}/'),
      title: title,
      date: date,
      summary: 'About $title.',
    );
    final posts = [
      post('Older two', DateTime(2024, 1, 2)),
      post('Third', DateTime(2026, 10, 1)),
      post('Sixth', DateTime(2026, 7, 1)),
      post('Older one', DateTime(2025, 3, 4)),
      post('Newest', DateTime(2026, 12, 20)),
      post('Fifth', DateTime(2026, 8, 1)),
      post('Second', DateTime(2026, 11, 1)),
      post('Seventh', DateTime(2026, 6, 1)),
      post('Fourth', DateTime(2026, 9, 1)),
    ];
    await tester.pumpWidget(
      MediaQuery.fromView(
        view: tester.view,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: BbThemeScope(
            brightness: Brightness.light,
            child: _overlay(
              PostsPage(
                site: PageLink('Site', Uri.parse('/')),
                posts: posts,
                title: 'Writing',
                summary: 'Things written down.',
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Writing'), findsOne);
    expect(find.text('Things written down.'), findsOne);
    Rect card(String title) => tester.getRect(
      find
          .ancestor(of: find.text(title), matching: find.byType(Pressable))
          .first,
    );
    final newest = card('Newest');
    final second = card('Second');
    expect(newest.top, lessThan(second.top));
    expect(newest.width, greaterThan(second.width));
    final left = [card('Second'), card('Fourth'), card('Sixth')];
    final right = [card('Third'), card('Fifth'), card('Seventh')];
    for (var i = 0; i < left.length; i++) {
      expect(left[i].left, lessThan(right[i].left));
      expect(left[i].width, right[i].width);
      expect(left[i].top, right[i].top);
      if (i > 0) expect(left[i].top, greaterThan(left[i - 1].bottom));
    }
    expect(left.last.bottom, closeTo(right.last.bottom, .01));
    for (final title in ['Newest', 'Second', 'Third', 'Sixth', 'Seventh']) {
      expect(
        find.ancestor(of: find.text(title), matching: find.byType(TextLink)),
        findsNothing,
      );
    }
    for (final title in ['Older one', 'Older two']) {
      expect(find.widgetWithText(TextLink, title), findsOne);
      expect(find.text(title), findsOne);
    }
    expect(find.text('2025'), findsOne);
    expect(find.text('2024'), findsOne);
    expect(
      tester.getTopLeft(find.text('2025')).dy,
      greaterThan(left.last.bottom),
    );
    expect(
      tester.getTopLeft(find.text('Older one')).dy,
      tester.getTopLeft(find.text('2025')).dy,
    );
    expect(
      tester.getTopLeft(find.text('2024')).dy,
      greaterThan(tester.getTopLeft(find.text('Older one')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Older two')).dy,
      tester.getTopLeft(find.text('2024')).dy,
    );
    expect(find.text('Nothing here yet.'), findsNothing);
    final semantics = tester.ensureSemantics();
    final title = tester.getSemantics(find.text('Newest'));
    expect(title, isSemantics(label: 'Newest', isHeader: true));
    expect(title.getSemanticsData().headingLevel, 2);
    expect(title.parent, isSemantics(isLink: true));
    expect(title.parent?.getSemanticsData().linkUrl, posts[4].uri);
    semantics.dispose();
  });

  testWidgets('a wiki gives way from three columns to one, and keeps a folded '
      'branch', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    final entries = [
      WikiEntry(title: 'Home', url: Uri.parse('wiki/')),
      WikiEntry(
        title: 'Handbook',
        children: [
          WikiEntry(title: 'Intro', url: Uri.parse('wiki/intro/')),
          WikiEntry(title: 'Notes', url: Uri.parse('wiki/notes/')),
        ],
      ),
      WikiEntry(title: 'Writing', url: Uri.parse('wiki/writing/')),
    ];
    await tester.pumpWidget(
      _wikiHost(
        tester,
        page: WikiInfo(
          url: Uri.parse('wiki/notes/'),
          title: 'A guide',
          text: 'Opening.\n\n## First\n\nWords.\n\n## Second\n\nMore.',
        ),
        entries: entries,
        opened: [],
      ),
    );
    expect(find.text('On this page'), findsOne);
    expect(find.text('Handbook'), findsOne);
    expect(find.text('Notes'), findsOne);
    await tester.tap(find.text('Handbook'));
    await tester.pump();
    expect(find.text('Notes'), findsNothing);

    tester.view.physicalSize = const Size(1100, 900);
    await tester.pump();
    expect(find.text('On this page'), findsNothing);
    expect(find.text('Handbook'), findsOne);
    expect(find.widgetWithText(Button, 'Pages'), findsNothing);

    tester.view.physicalSize = const Size(900, 900);
    await tester.pump();
    expect(find.text('Handbook'), findsNothing);
    expect(find.widgetWithText(Button, 'Pages'), findsOne);
    expect(find.text('A guide'), findsOne);

    tester.view.physicalSize = const Size(1440, 900);
    await tester.pump();
    expect(find.text('On this page'), findsOne);
    expect(find.text('Handbook'), findsOne);
    expect(find.text('Notes'), findsNothing);
    await tester.tap(find.text('Handbook'));
    await tester.pump();
    expect(find.text('Notes'), findsOne);
  });

  testWidgets('Pages opens the list, choosing a page follows it, and Escape '
      'closes it', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(390, 900);
    final opened = <Uri>[];
    await tester.pumpWidget(
      _wikiHost(
        tester,
        page: WikiInfo(
          url: Uri.parse('wiki/notes/'),
          title: 'A guide',
          text: 'Opening.\n\n## First\n\nWords.',
        ),
        entries: _entries,
        opened: opened,
      ),
    );
    expect(find.text('Handbook'), findsNothing);
    await tester.tap(find.widgetWithText(Button, 'Pages'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOne);
    expect(find.text('Handbook'), findsOne);
    await tester.tap(find.widgetWithText(TreeRow, 'Writing'));
    await tester.pumpAndSettle();
    expect(opened, [Uri.parse('wiki/writing/')]);
    expect(find.text('Home'), findsNothing);

    await tester.tap(find.widgetWithText(Button, 'Pages'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOne);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsNothing);
    expect(opened, hasLength(1));
  });

  testWidgets('a wiki link to another document reaches its page, and an '
      'unknown one does nothing', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    final opened = <Uri>[];
    await tester.pumpWidget(
      _wikiHost(
        tester,
        page: WikiInfo(
          url: Uri.parse('wiki/notes/'),
          title: 'A guide',
          text:
              'Opening.\n\n'
              '[`notes`](notes.md#part)\n\n'
              '[missing](missing.md)',
        ),
        entries: _entries,
        opened: opened,
      ),
    );
    final link = find.byWidgetPredicate(
      (widget) => widget is RichText && widget.text.toPlainText() == 'notes',
    );
    expect(link, findsOneWidget);
    await tester.tapAt(tester.getTopLeft(link) + const Offset(10, 8));
    await tester.pump();
    expect(opened, [Uri.parse('wiki/notes/#part')]);
    final unknown = find.byWidgetPredicate(
      (widget) => widget is RichText && widget.text.toPlainText() == 'missing',
    );
    expect(unknown, findsOneWidget);
    await tester.tapAt(tester.getTopLeft(unknown) + const Offset(10, 8));
    await tester.pump();
    expect(opened, [Uri.parse('wiki/notes/#part')]);
  });

  testWidgets('a wiki list uses short menu names and wraps a long title to '
      'two lines', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    final long =
        'A long page title that needs more than one line in the narrow list';
    await tester.pumpWidget(
      _wikiHost(
        tester,
        page: WikiInfo(
          url: Uri.parse('wiki/long/'),
          title: 'The full page title',
          text: 'Opening.',
        ),
        entries: [
          WikiEntry(
            title: 'The full page title',
            menu: 'Long',
            url: Uri.parse('wiki/long/'),
          ),
          WikiEntry(title: long, url: Uri.parse('wiki/other/')),
        ],
        opened: [],
      ),
    );
    expect(find.text('Long'), findsOneWidget);
    expect(find.text('The full page title'), findsOneWidget);
    expect(find.text(long), findsWidgets);
    final rows = tester
        .widgetList<Text>(find.text(long))
        .where((text) => text.maxLines == 2)
        .toList();
    expect(rows, hasLength(1));
    expect(rows.single.overflow, TextOverflow.ellipsis);
  });

  testWidgets('a wiki keeps the same columns with and without contents', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    Future<({double list, double title, double? right})> show(
      String text,
    ) async {
      await tester.pumpWidget(
        _wikiHost(
          tester,
          page: WikiInfo(
            url: Uri.parse('wiki/notes/'),
            title: 'A guide',
            text: text,
          ),
          entries: _entries,
          opened: [],
        ),
      );
      final title = tester.getRect(find.text('A guide'));
      final list = tester.getRect(find.text('Handbook'));
      final right = find.text('On this page');
      return (
        list: list.left,
        title: title.left,
        right: right.evaluate().isEmpty ? null : tester.getRect(right).left,
      );
    }

    final without = await show('Opening.\n\nWords.');
    expect(find.text('On this page'), findsNothing);
    final withContents = await show(
      'Opening.\n\n## First\n\nWords.\n\n## Second\n\nMore.',
    );
    expect(find.text('On this page'), findsOne);
    expect(withContents.list, without.list);
    expect(withContents.title, without.title);
    expect(without.right, isNull);
    expect(withContents.right, isNotNull);
  });

  testWidgets('a heading is a part of the page under its slug, numbered when '
      'it repeats', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    final words = List.filled(40, 'Words.').join('\n\n');
    await tester.pumpWidget(
      _wikiHost(
        tester,
        page: WikiInfo(
          url: Uri.parse('wiki/notes/'),
          title: 'A guide',
          text:
              'Opening.\n\n## Resizing\n\n$words\n\n## Resizing\n\n$words'
              '\n\n### The `Tools`, [a kit](kit.md)!\n\n$words',
        ),
        entries: _entries,
        opened: [],
      ),
    );
    final page = tester.element(find.byType(WikiPage));
    expect(showPagePart(page, 'part-1'), isFalse);
    for (final (id, heading) in [
      ('the-tools-a-kit', find.textContaining('a kit').first),
      ('resizing-1', find.text('Resizing').at(1)),
      ('resizing', find.text('Resizing').first),
    ]) {
      expect(showPagePart(page, id), isTrue, reason: id);
      await tester.pumpAndSettle();
      expect(tester.getRect(heading).top, inInclusiveRange(0, 200), reason: id);
    }
  });

  testWidgets('a page table lines up each column as its dashes say', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpWidget(
      _wikiHost(
        tester,
        page: WikiInfo(
          url: Uri.parse('wiki/notes/'),
          title: 'A guide',
          text: '| Part | Count |\n| :--- | ----: |\n| Wheel | 4 |',
        ),
        entries: _entries,
        opened: [],
      ),
    );
    // Where the letters are, not the cell they are in.
    Rect letters(String text) {
      final line = tester.renderObject<RenderParagraph>(
        find.text(text, findRichText: true),
      );
      final all = TextSelection(baseOffset: 0, extentOffset: text.length);
      final box = line.getBoxesForSelection(all).single.toRect();
      return box.shift(line.localToGlobal(Offset.zero));
    }

    expect(letters('Wheel').left, moreOrLessEquals(letters('Part').left));
    expect(letters('4').right, moreOrLessEquals(letters('Count').right));
  });
}

final _entries = [
  WikiEntry(title: 'Home', url: Uri.parse('wiki/')),
  WikiEntry(
    title: 'Handbook',
    children: [
      WikiEntry(title: 'Intro', url: Uri.parse('wiki/intro/')),
      WikiEntry(title: 'Notes', url: Uri.parse('wiki/notes/')),
    ],
  ),
  WikiEntry(title: 'Writing', url: Uri.parse('wiki/writing/')),
];

Widget _wikiHost(
  WidgetTester tester, {
  required WikiInfo page,
  required List<WikiEntry> entries,
  required List<Uri> opened,
}) => WidgetsApp(
  color: AppColors.light.desk,
  debugShowCheckedModeBanner: false,
  pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (context, animation, secondary) => builder(context),
  ),
  builder: (context, child) => MediaQuery.fromView(
    view: tester.view,
    child: BbThemeScope(
      brightness: Brightness.light,
      child: Actions(
        actions: {
          OpenLinkIntent: CallbackAction<OpenLinkIntent>(
            onInvoke: (intent) {
              opened.add(intent.uri);
              return null;
            },
          ),
        },
        child: child!,
      ),
    ),
  ),
  home: WikiPage(
    page: page,
    entries: entries,
    name: 'Docs',
    site: PageLink('Site', Uri.parse('/')),
  ),
);

class _Counter extends StatefulWidget {
  const _Counter(this.name);
  final String name;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var _taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _taps++),
    child: Text('${widget.name} $_taps'),
  );
}

Widget _overlay(Widget child) =>
    Overlay(initialEntries: [OverlayEntry(builder: (_) => child)]);
