import 'dart:convert';

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat/theme/bb_theme.dart';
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
    'ProjectCard',
    summary: 'What a project is, on a home page. Its name leads to its page.',
    also: const ['ProjectIcon'],
    (context, _) => Examples([
      Example('Wide', PageTheme(child: ProjectCard(_projects.first))),
      Example('Plain', PageTheme(child: ProjectCard(_projects.last))),
    ]),
  ),
]);
