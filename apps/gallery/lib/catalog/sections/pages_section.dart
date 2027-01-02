import 'dart:convert';

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat/theme/bb_theme.dart';
import 'package:bb_ui/notes.dart';
import 'package:bb_ui/pages.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';
import '../catalog_tokens.dart';

final _wide = MemoryImage(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAACAAAAAUCAYAAADskT9PAAAAAXNSR0IArs4c6QAAAARnQU1B'
    'AACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAAqSURBVEhLY6hYte//QGIGdAF641EH'
    'jDpg1AGjDhh1wKgDRh0w6oBRBwAAXFkt6hjTZ8EAAAAASUVORK5CYII=',
  ),
);

final _tall = MemoryImage(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAwAAAAaCAYAAACD+r1hAAAAAXNSR0IArs4c6QAAAARnQU1B'
    'AACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAAkSURBVDhPY9g3reI/KZgBXYAQHtVA'
    'DB7VQAwe1UAMHtVADAYAbT5nlivgpoYAAAAASUVORK5CYII=',
  ),
);

final _projects = [
  ProjectInfo(
    title: 'Lantern',
    tagline: 'A small light for long evenings.',
    stage: 'Work in progress',
    uri: Uri.parse('projects/lantern/'),
    tint: Sample.amberTint,
    wide: true,
  ),
  ProjectInfo(
    title: 'Kettle',
    tagline: 'Knows when the tea is ready.',
    uri: Uri.parse('projects/kettle/'),
    tint: Sample.sageTint,
  ),
  ProjectInfo(
    title: 'Drawer',
    tagline: 'Everything that has no other place.',
    uri: Uri.parse('projects/drawer/'),
  ),
];

List<NoteSpan> _words(String text) => [NoteSpan(text)];

NoteBlock _line(
  String text, {
  NoteBlockKind kind = NoteBlockKind.paragraph,
  bool checked = false,
}) => NoteBlock(kind: kind, spans: _words(text), checked: checked);

final _supplies = NoteTable(
  head: [_words('What'), _words('Who'), _words('Pieces')],
  rows: [
    [_words('Lamp oil'), _words('Sam'), _words('2')],
    [_words('Matches'), _words('Alex'), _words('10')],
  ],
  align: const [NoteAlign.start, NoteAlign.start, NoteAlign.end],
);

final _evening = NoteTable(
  head: [
    for (final name in const [
      'Evening',
      'Lamp',
      'Tea',
      'Book',
      'Window',
      'Blanket',
      'Music',
      'Bedtime',
    ])
      _words(name),
  ],
  rows: [
    [
      for (final cell in const [
        'Monday',
        'Small one',
        'Mint',
        'The long one',
        'Open a little',
        'Green',
        'Rain',
        'Early',
      ])
        _words(cell),
    ],
  ],
);

/// The blocks a person writes with.
const _writing = [
  NoteBlock(
    kind: NoteBlockKind.callout,
    color: NoteColor(ContentColor.yellow, fill: true),
    spans: [NoteSpan('Everything for a quiet evening is on this page.')],
  ),
  NoteBlock(kind: NoteBlockKind.heading1, spans: [NoteSpan('The lantern')]),
  NoteBlock(
    spans: [
      NoteSpan('It burns '),
      NoteSpan('all night', bold: true),
      NoteSpan(', '),
      NoteSpan('without', italic: true),
      NoteSpan(' a '),
      NoteSpan('flicker', strike: true),
      NoteSpan(' hum. Fill it with '),
      NoteSpan('one cup', code: true),
      NoteSpan(' and read the '),
      NoteSpan('manual', url: 'https://example.com'),
      NoteSpan('. '),
      NoteSpan('Keep it dry', color: NoteColor(ContentColor.red, fill: true)),
      NoteSpan('.'),
    ],
  ),
  NoteBlock(kind: NoteBlockKind.heading2, spans: [NoteSpan('Before dark')]),
  NoteBlock(kind: NoteBlockKind.bulleted, spans: [NoteSpan('Trim the wick')]),
  NoteBlock(kind: NoteBlockKind.numbered, spans: [NoteSpan('Fill it')]),
  NoteBlock(kind: NoteBlockKind.numbered, spans: [NoteSpan('Light it')]),
  NoteBlock(
    kind: NoteBlockKind.todo,
    checked: true,
    spans: [NoteSpan('Buy matches')],
  ),
  NoteBlock(kind: NoteBlockKind.todo, spans: [NoteSpan('Find the blanket')]),
  NoteBlock(
    kind: NoteBlockKind.quote,
    spans: [NoteSpan('A small light is enough for one page.')],
  ),
  NoteBlock(kind: NoteBlockKind.divider),
];

/// The picture's share of the note's width, and the size of the file.
const _pictureWidth = 60;
const _manualBytes = 48000;

/// The blocks that hold something.
final _holding = [
  NoteBlock(
    kind: NoteBlockKind.toggle,
    spans: _words('If the wind is up'),
    children: [_line('Take the lantern inside.')],
  ),
  const NoteBlock(
    kind: NoteBlockKind.code,
    language: 'text',
    text: '18:00  fill\n21:00  light',
  ),
  NoteBlock(
    kind: NoteBlockKind.columns,
    children: [
      NoteBlock(
        kind: NoteBlockKind.column,
        children: [_line('Tea on the left.')],
      ),
      NoteBlock(
        kind: NoteBlockKind.column,
        children: [_line('A book on the right.')],
      ),
    ],
  ),
  NoteBlock(
    kind: NoteBlockKind.image,
    url: 'window.png',
    width: _pictureWidth,
    spans: _words('The lantern by the window'),
  ),
  const NoteBlock(
    kind: NoteBlockKind.file,
    url: 'https://example.com/manual.pdf',
    name: 'Lantern manual.pdf',
    size: _manualBytes,
  ),
  const NoteBlock(
    kind: NoteBlockKind.bookmark,
    url: 'https://example.com/lamps',
    title: 'Lamps for long evenings',
  ),
  const NoteBlock(
    kind: NoteBlockKind.page,
    url: 'https://example.com/shopping',
    title: 'Shopping list',
  ),
  NoteBlock(kind: NoteBlockKind.database, title: 'Supplies', table: _supplies),
];

/// On the sheet's colour, which what is set off on a page is set off from.
Widget _blocks(List<NoteBlock> blocks) => PageTheme(
  child: Builder(
    builder: (context) => ColoredBox(
      color: context.colors.bgPrimary,
      child: NoteBlocks(blocks, imageOf: (_) => _wide),
    ),
  ),
);

final pagesSection = CatalogSection('pages', 'Pages', [
  CatalogEntry(
    'ProjectHome',
    summary: 'A home page: a card for each project, laid out by the room.',
    also: const ['SiteHeader', 'PageTheme', 'PageFrame'],
    (context, _) => Examples([
      Example(
        'Page',
        SizedBox(
          height: Sample.pageFrame,
          child: BbThemeScope(
            brightness: context.colors.dark
                ? Brightness.dark
                : Brightness.light,
            child: ProjectHome(
              site: PageLink('Lantern & co', Uri.parse('/')),
              links: [
                PageLink('Projects', Uri.parse('#${ProjectHome.projectsId}')),
              ],
              title: 'Things for the evening',
              tagline: 'Made slowly, used daily.',
              projects: _projects,
              body: '## About\n\nThree things, each with a page of its own.',
            ),
          ),
        ),
      ),
    ]),
  ),
  CatalogEntry(
    'ProjectPage',
    summary: 'The page of a project, laid out by the room from its text.',
    also: const ['PageOpening', 'PageSection'],
    (context, _) => Examples([
      Example(
        'Page',
        SizedBox(
          height: Sample.pageFrame,
          child: BbThemeScope(
            brightness: context.colors.dark
                ? Brightness.dark
                : Brightness.light,
            child: ProjectPage(
              site: PageLink('Lantern & co', Uri.parse('/')),
              back: PageLink('All projects', Uri.parse('/#projects')),
              project: ProjectInfo(
                title: 'Lantern',
                tagline: 'A small light for long evenings.',
                stage: 'Work in progress',
                uri: Uri.parse('projects/lantern/'),
                tint: Sample.amberTint,
                links: [PageLink('Manual', Uri.parse('https://example.com'))],
                body:
                    'It burns until the last page is read.\n\n'
                    '## Quiet\n\nNo hum, no flicker.\n\n'
                    '## Light\n\nIt fits in a coat pocket.',
              ),
            ),
          ),
        ),
      ),
    ]),
  ),
  CatalogEntry(
    'PostPage',
    summary: 'The page of a post, from its opening panel to its neighbours.',
    also: const [
      'PageContents',
      'ScrollSpy',
      'PageCover',
      'PageEndCard',
      'PageGallery',
      'PageImage',
      'PageShot',
    ],
    (context, _) => Examples([
      Example(
        'Page',
        SizedBox(
          height: Sample.postFrame,
          child: BbThemeScope(
            brightness: context.colors.dark
                ? Brightness.dark
                : Brightness.light,
            child: PostPage(
              site: PageLink('Lantern & co', Uri.parse('/')),
              all: PageLink('All posts', Uri.parse('/posts/')),
              newer: PageLink('A later post', Uri.parse('posts/later/')),
              older: PageLink('An earlier post', Uri.parse('posts/earlier/')),
              post: PostInfo(
                uri: Uri.parse('posts/lantern/'),
                title: 'Lantern',
                date: Sample.day20261228,
                summary: 'A small light for long evenings.',
                tint: Sample.amberTint,
                cover: PagePicture(_wide, size: Sample.wideCover),
                coverAlt: 'A lantern on a table',
                body:
                    'It burns until the last page is read.\n\n'
                    '![Lantern by a window](wide.png)\n'
                    '![Lantern in a pocket](tall.png)\n\n'
                    '## Quiet\n\nNo hum, no flicker.\n\n'
                    '## Light\n\nIt fits in a coat pocket.\n\n'
                    '## Longevity\n\nIt lasts through the night.',
                pictures: {
                  'wide.png': PagePicture(_wide, size: Sample.widePicture),
                  'tall.png': PagePicture(_tall, size: Sample.tallPicture),
                },
              ),
            ),
          ),
        ),
      ),
    ]),
  ),
  CatalogEntry(
    'PostsPage',
    summary: 'All posts: the newest across the page, then cards and years.',
    also: const ['PageHeadingRows', 'PackedColumns'],
    (context, _) => Examples([
      Example(
        'Page',
        SizedBox(
          height: Sample.postsFrame,
          child: BbThemeScope(
            brightness: context.colors.dark
                ? Brightness.dark
                : Brightness.light,
            child: PostsPage(
              site: PageLink('Lantern & co', Uri.parse('/')),
              summary: 'Things made slowly, written down.',
              posts: [
                PostInfo(
                  uri: Uri.parse('posts/tea/'),
                  title: 'The tea kettle',
                  date: Sample.day20261003,
                  summary: 'It knows when the water is ready.',
                  tint: Sample.strawTint,
                ),
                PostInfo(
                  uri: Uri.parse('posts/lamp/'),
                  title: 'Drawing a lamp',
                  date: Sample.day20260815,
                  summary: 'One small light, drawn by hand.',
                  tint: Sample.leafTint,
                ),
                PostInfo(
                  uri: Uri.parse('posts/frost/'),
                  title: 'First frost',
                  date: Sample.day20251105,
                  summary: 'The garden in the morning.',
                ),
                PostInfo(
                  uri: Uri.parse('posts/year/'),
                  title: 'A year of small things',
                  date: Sample.day20261220,
                  summary: 'What came out of the workshop this year.',
                  tint: Sample.peachTint,
                  cover: PagePicture(_wide, size: Sample.wideCover),
                  coverAlt: 'A row of small lights',
                ),
                PostInfo(
                  uri: Uri.parse('posts/desk/'),
                  title: 'A quiet desk',
                  date: Sample.day20260601,
                  summary: 'Where the work happens.',
                  tint: Sample.skyTint,
                  cover: PagePicture(_tall, size: Sample.tallPicture),
                  coverAlt: 'A desk by a window',
                ),
                PostInfo(
                  uri: Uri.parse('posts/evenings/'),
                  title: 'Long evenings',
                  date: Sample.day20260420,
                  summary: 'Making the most of the light.',
                  tint: Sample.lilacTint,
                ),
                PostInfo(
                  uri: Uri.parse('posts/paper/'),
                  title: 'Paper and ink',
                  date: Sample.day20260211,
                  summary: 'Notes that stay on the desk.',
                  tint: Sample.mintTint,
                  cover: PagePicture(_wide, size: Sample.wideCover),
                  coverAlt: 'A notebook and a pen',
                ),
                PostInfo(
                  uri: Uri.parse('posts/light/'),
                  title: 'Notes on light',
                  date: Sample.day20251230,
                  summary: 'Colours for the quiet hours.',
                  tint: Sample.roseTint,
                ),
                PostInfo(
                  uri: Uri.parse('posts/morning/'),
                  title: 'Slow morning',
                  date: Sample.day20240302,
                  summary: 'Tea, toast and no hurry.',
                ),
              ],
            ),
          ),
        ),
      ),
    ]),
  ),
  CatalogEntry(
    'WikiPage',
    summary: 'A wiki page beside its list of pages and its own contents.',
    also: const ['WikiColumns', 'WikiPageList', 'PageTableBlock'],
    (context, _) => Examples([
      Example(
        'Page',
        SizedBox(
          height: Sample.postFrame,
          child: BbThemeScope(
            brightness: context.colors.dark
                ? Brightness.dark
                : Brightness.light,
            child: WikiPage(
              site: PageLink('Lantern & co', Uri.parse('/')),
              name: 'Lantern wiki',
              page: WikiInfo(
                url: Uri.parse('wiki/layout/'),
                title: 'Layout',
                text:
                    'One page at every width.\n\n'
                    '## How it works\n\n'
                    'See [Testing](testing.md#resizing) for the checks.\n\n'
                    '### Widths\n\n'
                    '| Width | Columns |\n'
                    '| --- | --- |\n'
                    '| Wide | Three |\n'
                    '| Narrow | One |\n\n'
                    '### Code\n\n'
                    '```dart\nfinal width = PageSizes.facts;\n```\n\n'
                    '## End\n\n'
                    'Every page has a neighbour.',
              ),
              entries: [
                WikiEntry(title: 'Home', url: Uri.parse('wiki/')),
                WikiEntry(
                  title: 'Guides',
                  children: [
                    WikiEntry(title: 'Layout', url: Uri.parse('wiki/layout/')),
                    WikiEntry(
                      title: 'Testing',
                      url: Uri.parse('wiki/testing/'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ]),
  ),
  CatalogEntry(
    'NotePage',
    summary: 'A shared note as a page: its title, properties and blocks.',
    also: const ['NoteDesk', 'NoteSheet', 'NoteMark'],
    (context, _) => Examples([
      Example(
        'Page',
        SizedBox(
          height: Sample.pageFrame,
          child: BbThemeScope(
            brightness: context.colors.dark
                ? Brightness.dark
                : Brightness.light,
            child: PageTheme(
              child: NotePage(
                Note(
                  title: 'An evening in',
                  properties: const [
                    NoteProperty('When', 'Friday'),
                    NoteProperty('Who', 'Sam and Alex'),
                  ],
                  blocks: _writing,
                ),
                from: const NoteFrom(
                  'Lantern & co',
                  url: 'https://example.com',
                  icon: 'https://example.com/icon.png',
                ),
                imageOf: (_) => _tall,
              ),
            ),
          ),
        ),
      ),
    ]),
  ),
  CatalogEntry(
    'NoteBlocks',
    summary: "A note's blocks, drawn to be read from plain data.",
    also: const [
      'NoteText',
      'NoteRow',
      'NoteList',
      'NoteToggle',
      'NoteTocLink',
      'NoteCode',
      'NoteColumns',
      'NoteImage',
    ],
    (context, _) => Examples([
      Example('Writing', _blocks(_writing)),
      Example('Holding', _blocks(_holding)),
      // Without semantics: its navigation landmark beside the unnamed one of
      // a page above fails Flutter's landmark check.
      Example(
        'Contents',
        ExcludeSemantics(
          child: _blocks(const [
            NoteBlock(kind: NoteBlockKind.toc),
            NoteBlock(
              kind: NoteBlockKind.heading1,
              spans: [NoteSpan('The lantern')],
            ),
            NoteBlock(
              kind: NoteBlockKind.heading2,
              spans: [NoteSpan('Before dark')],
            ),
          ]),
        ),
      ),
    ]),
  ),
  CatalogEntry(
    'NoteTableView',
    summary: 'A table sized by what it holds; it scrolls only where it must.',
    (context, _) => Examples([
      Example(
        'Fits',
        _blocks([NoteBlock(kind: NoteBlockKind.table, table: _supplies)]),
      ),
      Example(
        'Scrolls',
        SizedBox(
          width: Sample.narrowFrame,
          child: _blocks([
            NoteBlock(kind: NoteBlockKind.table, table: _evening),
          ]),
        ),
      ),
    ]),
  ),
  CatalogEntry(
    'ProjectCard',
    summary: 'What a project is, on a home page. Its name leads to its page.',
    also: const ['ProjectIcon'],
    (context, _) => Examples([
      Example('Wide', PageTheme(child: ProjectCard(_projects.first))),
      Example('Plain', PageTheme(child: ProjectCard(_projects.last))),
    ]),
  ),
]);
