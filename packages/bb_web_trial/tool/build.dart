// Builds a site's writing pages (out/posts/, out/posts/<post>/), wiki pages
// (out/check/wiki/) and project
// pages (out/projects/<project>/) from its own Dart code and Markdown, the card
// (out/kit/) and out/chat/. A page is plain HTML but for its islands, the parts
// of it that can change; the site's pages share out/main.js, which knows all
// their islands, and the trial pages have kit.js and chat.js. A page without an
// island loads no script. out/parity/ has one page for each parity case, with
// parity.js.
// `node tool/cache.mjs out` then names the files by content. With --parity and
// no site, out/parity/ and the samples of screens and lists are all it
// builds, from the kit's own files. --agent-chat adds out/agent_chat/.
//
//   dart run tool/build.dart --site <app folder> --fonts <folder> [--out out]
//
// The app folder holds content/projects/<project>/*.dart, web/posts.g.dart,
// web/projects.g.dart, web/wiki.g.dart if it has a wiki, and build/assets/{icons,pictures}.
import 'dart:convert';
import 'dart:io';

import 'imported.dart';
import 'missing.dart';
import 'prune.dart';
import 'packages.dart';
import 'standin.dart';

late final String repo = File.fromUri(Platform.script)
    .parent
    .parent
    .parent
    .parent
    .path;

Future<void> main(List<String> args) async {
  String option(String name, [String? fallback]) {
    final at = args.indexOf('--$name');
    if (at >= 0 && at + 1 < args.length) return args[at + 1];
    if (fallback != null) return fallback;
    stderr.writeln(
      'usage: dart run tool/build.dart (--site <app folder> --fonts <folder> | --parity) [--out <folder>]',
    );
    exit(64);
  }

  // The parity pages and the sample of screens need no site: they take the
  // kit's own font files.
  final parity = args.contains('--parity');
  final site = parity ? '' : Directory(option('site')).absolute.path;
  final out = Directory(option('out', '$repo/packages/bb_web_trial/out'))
      .absolute
      .path;
  final trial = '$repo/packages/bb_web_trial';
  // What an earlier build left under a name of its own.
  if (Directory(out).existsSync()) {
    for (final f in Directory(
      out,
    ).listSync(recursive: true).whereType<File>()) {
      if (RegExp(r'(\.[0-9a-f]{12}\.\w+|[\\/](main|kit|chat)\.js[^\\/]*)$')
          .hasMatch(f.path))
        f.deleteSync();
    }
  }
  final work = Directory('$out/.build');
  if (work.existsSync()) work.deleteSync(recursive: true);

  Directory('$out/fonts').createSync(recursive: true);
  if (parity) {
    // The files Flutter draws with, under the names the pages ask for: a browser
    // tells a font's format by what is in it.
    for (final MapEntry(:key, :value) in _kitFonts.entries) {
      File('$repo/apps/gallery/assets/fonts/$value')
          .copySync('$out/fonts/$key');
    }
  } else {
    for (final f in Directory(option('fonts')).listSync().whereType<File>()) {
      f.copySync('$out/fonts/${f.uri.pathSegments.last}');
    }
    for (final folder in ['icons', 'pictures']) {
      _copy(Directory('$site/build/assets/$folder'), '$out/$folder');
    }
  }
  _copy(Directory('$repo/packages/bb_mascots/lib/art'), '$out/$_art');

  // The sample app of screens, which check-screens.mjs drives.
  final screens = _Page(
    {'screens.dart': '$trial/lib/app/screens.dart'},
    islands: [
      _Island('screens', 'screens.dart', 'screensIsland', framed: false),
    ],
  );
  // The sample app of long lists, which check-lists.mjs drives.
  final lists = _Page(
    {'lists.dart': '$trial/lib/app/lists.dart'},
    islands: [_Island('lists', 'lists.dart', 'listsIsland', framed: false)],
  );
  // A list that follows its end until the person scrolls up, which the same
  // check drives.
  final follow = _Page(
    {'follow.dart': '$trial/lib/app/follow.dart'},
    islands: [_Island('follow', 'follow.dart', 'followIsland', framed: false)],
  );
  // The sample of selection and keys, which check-keys.mjs drives.
  final keys = _Page(
    {'keys.dart': '$trial/lib/app/keys.dart'},
    islands: [_Island('keys', 'keys.dart', 'keysIsland', framed: false)],
  );
  // The sample of the kit's whole chat, which the web does not build yet: asked
  // for by name, so that the other builds stay green.
  final agentChat = _Page(
    {'agent_chat.dart': '$trial/lib/app/agent_chat.dart'},
    islands: [
      _Island(
        'agent_chat',
        'agent_chat.dart',
        'agentChatIsland',
        framed: false,
      ),
    ],
  );
  final failed = await _site(out, work.path, {
    if (args.contains('--agent-chat')) 'agent_chat': agentChat,
    'screens': screens,
    'lists': lists,
    'follow': follow,
    'keys': keys,
    if (!parity) ...{
      'kit': _Page(
        {
          'kit.dart': '$trial/lib/app/kit.dart',
          'site.dart': '$trial/lib/app/site.dart',
          'cards/bb-ui/card.dart': '$site/content/projects/bb-ui/card.dart',
        },
        islands: [_Island('bb_ui', 'cards/bb-ui/card.dart', 'card')],
      ),
      'chat': _Page(
        {'chat.dart': '$trial/lib/app/chat.dart'},
        islands: [_Island('chat', 'chat.dart', 'chatIsland', framed: false)],
      ),
      'twice': _Page(
        {
          'twice.dart': '$trial/lib/app/twice.dart',
          'site.dart': '$trial/lib/app/site.dart',
          'cards/bb-ui/card.dart': '$site/content/projects/bb-ui/card.dart',
        },
        islands: [_Island('bb_ui', 'cards/bb-ui/card.dart', 'card')],
      ),
      ..._sitePages(site, '${work.path}/made', trial),
    },
  });
  // Every web part's scenario; one without is the contract check's failure.
  final compared = [
    for (final part in webRegistry(loadSources(kitPackages(repo))).$1)
      if (File('$repo/parity/scenarios/${part.type}.json').existsSync())
        part.type,
  ]..sort();
  final scenarios = [
    for (final name in compared)
      jsonDecode(File('$repo/parity/scenarios/$name.json').readAsStringSync()),
  ];
  File('${work.path}/cases.g.dart')
    ..createSync(recursive: true)
    ..writeAsStringSync("const scenarios = r'''${jsonEncode(scenarios)}''';\n");
  await _page(
    'parity',
    '$out/parity',
    work.path,
    {
      'parity.dart': '$trial/lib/app/parity.dart',
      'nodes.dart': '$repo/parity/nodes.dart',
      'cases.g.dart': '${work.path}/cases.g.dart',
    },
    script: 'parity.js',
    shown: [
      for (final scenario in scenarios)
        for (final c in scenario['cases'] as List)
          for (final profile in {
            for (final theme in c['themes'] as List? ?? _themes)
              (theme as String).startsWith('pawth') ? 'pawth' : 'standard',
          })
            '${scenario['component']}.${c['name']}.$profile',
    ],
  );

  // Before the files are named by their content, while a face names its file plainly.
  for (final page in Directory(
    out,
  ).listSync(recursive: true).whereType<File>()) {
    if (parity || !page.path.endsWith('.html')) continue;
    final html = page.readAsStringSync();
    final with_ = withStandIns(
      html,
      (address) =>
          File('$out/fonts/${address.split('/').last}').readAsBytesSync(),
    );
    if (with_ != html) page.writeAsStringSync(with_);
  }

  final named = await Process.run('node', ['$trial/tool/cache.mjs', out]);
  if (named.exitCode != 0) {
    stderr.writeln(named.stderr);
    exit(1);
  }
  stdout.writeln('${named.stdout}'.trim());
  // The scenarios' pictures keep their names, which the pages' script has them by,
  // and what parity/run.mjs is to play is written after the files have theirs.
  _copy(Directory('$repo/parity/assets'), '$out/parity/assets');
  File('$out/parity/compared.json').writeAsStringSync(jsonEncode(compared));
  if (failed.isNotEmpty) {
    stderr.writeln('Error: not built: ${failed.join(', ')}');
    exit(1);
  }
}

/// A page: what it is compiled from, for one of the site's own its path, and
/// the islands it may hold.
class _Page {
  _Page(this.sources, {this.at, this.islands = const []});
  final Map<String, String> sources;
  final String? at;
  final List<_Island> islands;
}

/// Where the cats' artwork stands in a built site, as an app ships it.
const _art = 'packages/bb_mascots/art';

/// A part of a page that the browser attaches to by itself: a Builder of
/// [function] in the app's [file]. A [framed] one stands in the site's theme.
/// The code of a [later] one is fetched when a page has it, with the artwork its
/// file's `preload(dark)` reads.
class _Island {
  _Island(
    this.name,
    this.file,
    this.function, {
    this.framed = true,
    this.later = false,
  });
  final String name, file, function;
  final bool framed, later;

  String get frame => framed ? 'islandFrame' : 'null';
}

/// The lines that name [islands] to a program writing a page.
String _named(List<_Island> islands) => [
  for (final (i, island) in islands.indexed)
    "  island('${island.name}', i$i.${island.function}, frame: ${island.frame});",
].join('\n');

/// The imports of [islands], numbered as in [all].
String _imports(List<_Island> islands, [List<_Island>? all]) => [
  if (all == null && islands.isNotEmpty)
    "import 'package:bb_web_core/core.dart' show assetRoot, island;",
  for (final island in islands)
    "import '${island.file}' as i${(all ?? islands).indexOf(island)};",
  if ((all ?? islands).any((i) => i.framed))
    "import 'site.dart' show islandFrame;",
].join('\n');

/// What a program writing a page does before it: reads what a later island
/// shows, both ways, so that the page has it.
String _ahead(List<_Island> islands, String out) => [
  for (final (i, island) in islands.indexed)
    if (island.later) ...[
      "  assetRoot = r'$out/';",
      '  await i$i.preload(false);',
      '  await i$i.preload(true);',
    ],
].join('\n');

/// What of the sources a program writing the [islands] names itself: the frame
/// they stand in, and what reads ahead for a later one.
Set<String> _frames(Iterable<_Island> islands) => {
  if (islands.any((i) => i.framed)) 'site',
  for (final island in islands)
    if (island.later) island.file.replaceAll('.dart', ''),
};

/// The first page, the writing page, each post's, each wiki page and each project's. Their code is written into
/// [made]: the page as the site's app wires it, and for a project the one entry
/// of projects.g.dart that is its own, so that a page holds only its own demo.
Map<String, _Page> _sitePages(String site, String made, String trial) {
  Directory(made).createSync(recursive: true);
  String write(String name, List<String> lines) {
    File('$made/$name').writeAsStringSync('${lines.join('\n')}\n');
    return '$made/$name';
  }

  _Page page(
    String name,
    String at,
    String title,
    String about,
    String body,
    Map<String, String> data, {
    String? from,
    String? with_,
    List<_Island> islands = const [],
    bool named = true,
  }) => _Page(
    {
      '$name.dart': write('$name.dart', [
        "import 'package:bb_ui/pages.dart';",
        "import 'package:flutter/widgets.dart';",
        "import 'site.dart';",
        "import '${from ?? 'posts.g.dart'}';",
        ?with_,
        'final title = ${named ? 'pageTitle($title)' : title};',
        'final about = $about;',
        'Widget page() => const SiteRoot(_page);',
        'Widget _page(BuildContext context) => $body;',
      ]),
      'site.dart': '$trial/lib/app/site.dart',
      ...data,
    },
    at: at,
    islands: islands,
  );

  final posts = {'posts.g.dart': '$site/web/posts.g.dart'};
  final pages = {
    'posts': page(
      'posts',
      'posts/',
      'writingTitle',
      'writingSummary',
      'PostsPage(posts: posts, site: siteLink, links: siteLinks, title: writingTitle, summary: writingSummary)',
      posts,
    ),
  };
  final postData = File(posts.values.single).readAsStringSync();
  for (final match in RegExp(
    r"uri: Uri\.parse\('posts/([^']+)/'\)",
  ).allMatches(postData)) {
    final slug = match[1]!, name = 'post_${match[1]!.replaceAll('-', '_')}';
    final one = "posts.firstWhere((p) => p.uri.path == 'posts/$slug/')";
    pages[name] = page(
      name,
      'posts/$slug/',
      '$one.title',
      '$one.summary',
      'PostPage(post: $one, site: siteLink, links: siteLinks, all: backToPosts)',
      posts,
    );
  }

  // The wiki's pages, where the site has a wiki.
  final wikiData = File('$site/web/wiki.g.dart');
  if (wikiData.existsSync()) {
    for (final match in RegExp(
      r'^  "([^"]*)": WikiInfo\($',
      multiLine: true,
    ).allMatches(wikiData.readAsStringSync().replaceAll('\r\n', '\n'))) {
      final at = match[1]!,
          name = at
              .replaceAll(RegExp('^check/|/\$'), '')
              .replaceAll(RegExp('[/-]'), '_');
      final one = "wikiPages['$at']!";
      pages[name] = page(
        name,
        at,
        '$one.title',
        '$one.title',
        'WikiPage(page: $one, entries: wikiEntries, name: wikiName, site: siteLink, links: siteLinks)',
        {'wiki.g.dart': wikiData.path},
        from: 'wiki.g.dart',
      );
    }
  }

  final projects = File('$site/web/projects.g.dart')
      .readAsStringSync()
      .replaceAll('\r\n', '\n');
  final home = <String, String>{}, cards = <_Island>[];
  for (final entry in RegExp(
    r'^  ProjectInfo\($.*?^  \),$',
    multiLine: true,
    dotAll: true,
  ).allMatches(projects)) {
    final slug = RegExp(r"uri: Uri\.parse\('projects/([^']+)/'\)")
        .firstMatch(entry[0]!)![1]!;
    final name = 'project_${slug.replaceAll('-', '_')}';
    final card = RegExp(
      "import '\\.\\./content/projects/$slug/card\\.dart' as (\\w+);",
    ).firstMatch(projects)![1];
    final data = write('$name.g.data.dart', [
      "import 'package:bb_ui/pages.dart';",
      "import 'package:flutter/widgets.dart';",
      "import 'cards/$slug/card.dart' as $card;",
      'final projects = [',
      entry[0]!,
      '];',
    ]);
    final own = {
      for (final f in Directory(
        '$site/content/projects/$slug',
      ).listSync().whereType<File>())
        if (f.path.endsWith('.dart'))
          'cards/$slug/${f.uri.pathSegments.last}': f.path,
    };
    final island = _Island(
      slug.replaceAll('-', '_'),
      'cards/$slug/card.dart',
      'card',
    );
    home.addAll(own);
    cards.add(island);
    pages[name] = page(
      name,
      'projects/$slug/',
      'projects.single.title',
      'projects.single.tagline',
      'ProjectPage(project: projects.single, site: siteLink, links: siteLinks, back: backToProjects)',
      {'${name}_data.dart': data, ...own},
      from: '${name}_data.dart',
      islands: [island],
    );
  }

  // The first page has every project, its words and its cards' code.
  final data = write('home.g.data.dart', [
    projects.replaceAll("'../content/projects/", "'cards/"),
  ]);
  pages['home'] = page(
    'home',
    '',
    'siteLink.label',
    'homeTagline',
    'ProjectHome(site: siteLink, links: siteLinks, title: homeTitle, tagline: homeTagline, body: homeBody, closing: homeClosing, projects: projects, '
        'companion: (context, size, room) => const Builder(builder: mascot))',
    {
      'home_data.dart': data,
      'companion.dart': '$trial/lib/app/companion.dart',
      ...home,
    },
    from: 'home_data.dart',
    with_: "import 'companion.dart';",
    islands: [
      ...cards,
      _Island('mascot', 'companion.dart', 'mascot', later: true),
    ],
    named: false,
  );
  return pages;
}

void _copy(Directory from, String to) {
  if (!from.existsSync()) return;
  Directory(to).createSync(recursive: true);
  for (final f in from.listSync()) {
    final name = f.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
    if (f is File) f.copySync('$to/$name');
    if (f is Directory) _copy(f, '$to/$name');
  }
}

/// The components whose web version is compared with the Flutter one.
/// The kit's font files by the names the web compiler's faces ask for.
const _kitFonts = {
  'atkinson.woff2': 'AtkinsonHyperlegibleNext[wght].ttf',
  'bricolage.woff2': 'BricolageGrotesque[opsz,wdth,wght].ttf',
  'fragment-mono.woff2': 'FragmentMono-Regular.ttf',
};
const _themes = ['light', 'dark', 'touch', 'pawth', 'pawth-dark'];

Future<bool> _run(List<String> args, {bool stop = true, String? about}) async {
  final result = await Process.run(Platform.resolvedExecutable, args);
  if (result.exitCode != 0) {
    if (about != null) stderr.writeln('--- $about ---');
    final lines = missing('${result.stdout}\n${result.stderr}');
    stderr.writeln(
      lines.isEmpty ? '${result.stdout}\n${result.stderr}' : lines.join('\n'),
    );
    if (stop) exit(1);
    return false;
  }
  final said = '${result.stdout}'.trim();
  if (said.isNotEmpty) stdout.writeln(said);
  return true;
}

/// The site's pages, each written as HTML, and their scripts: main.js holds
/// every island of the site, so that going from page to page loads nothing
/// again. The trial pages have scripts of their own.
Future<List<String>> _site(
  String out,
  String work,
  Map<String, _Page> pages,
) async {
  final eph = '$work/site';
  // Each page alone first, written once in the VM: one with a widget the web
  // has no form of is named and left out, so that the others are still built.
  final needs = <String, Pruned>{};
  final failed = <String>[];
  await Future.wait([
    for (final MapEntry(key: name, value: page) in pages.entries)
      () async {
        final probe = '$work/probe-$name';
        final pruned = _stage(probe, page.sources, {
          name,
          ..._frames(page.islands),
        });
        _registry('$probe/app/registry.g.dart', 'registerParts', pruned);
        File('$probe/app/probe.dart').writeAsStringSync('''
import 'dart:io';

import 'package:bb_web_core/server.dart';
import '$name.dart';
import 'registry.g.dart';
${_imports(page.islands)}
Future<void> main(List<String> args) async {
  registerParts();
${_named(page.islands)}
${_ahead(page.islands, out)}
  writePage(args[0], page, title: title);
  // A card may have started a timer, which would keep this running.
  exit(0);
}
''');
        if (await _run(
          [
            '--packages=$probe/.dart_tool/package_config.json',
            '$probe/app/probe.dart',
            '$probe/probe.html',
          ],
          stop: false,
          about: name,
        )) {
          needs[name] = pruned;
        } else {
          failed.add(name);
          final stale = File('$out/${page.at ?? '$name/'}index.html');
          if (stale.existsSync()) stale.deleteSync();
        }
      }(),
  ]);
  pages.removeWhere((name, _) => !needs.containsKey(name));
  final pruned = _stage(
    eph,
    {for (final page in pages.values) ...page.sources},
    {...pages.keys, ..._frames(pages.values.expand((p) => p.islands))},
  );
  _list(out, pruned);

  String script(String page) =>
      const {'kit', 'chat', 'screens', 'lists', 'follow', 'keys'}.contains(page)
      ? page
      : 'main';
  for (final one in {
    for (final MapEntry(key: name, value: page) in pages.entries)
      if (page.islands.isNotEmpty) script(name),
  }) {
    final own = [
      for (final MapEntry(key: name, value: page) in pages.entries)
        if (script(name) == one) page,
    ];
    await _script(
      out,
      work,
      one,
      [
        ...{
          for (final page in own)
            for (final island in page.islands) island.name: island,
        }.values,
      ],
      {for (final page in own) ...page.sources},
    );
  }

  for (final MapEntry(key: name, value: page) in pages.entries) {
    final at = page.at;
    // A site's page is written from the site's first page, the others from
    // beside it.
    final up = at == null ? '../' : '';
    final place = at == null
        ? ''
        : ", root: '${'../' * (at.split('/').length - 1)}', fonts: 'fonts', at: '$at', about: about";
    _registry('$eph/app/all_$name.g.dart', 'registerParts', needs[name]!);
    File('$eph/app/ssr_$name.dart').writeAsStringSync('''
import 'dart:io';

import 'package:bb_web_core/server.dart';
import '$name.dart';
import 'all_$name.g.dart';
${_imports(page.islands)}
Future<void> main(List<String> args) async {
  registerParts();
${_named(page.islands)}
${_ahead(page.islands, out)}
  writePage(args[0], page, title: title, script: '${up}${script(name)}.js'$place);
  // A card may have started a timer, which would keep this running.
  exit(0);
}
''');
    final folder = '$out/${at ?? '$name/'}';
    Directory(folder).createSync(recursive: true);
    await _run([
      '--packages=$eph/.dart_tool/package_config.json',
      '$eph/app/ssr_$name.dart',
      '${folder}index.html',
    ]);
  }
  _countLines('site', eph, pruned);
  return failed;
}

/// Compiles [name].js, which knows [islands], from [sources].
Future<void> _script(
  String out,
  String work,
  String name,
  List<_Island> islands,
  Map<String, String> sources,
) async {
  // What the islands need of the kit, by themselves: not what only the HTML
  // around them does.
  final roots = File('$work/made/roots_$name.dart')
    ..createSync(recursive: true)
    ..writeAsStringSync(
      [
        for (final (i, island) in islands.indexed)
          "import '${island.file}' as i$i;",
        if (islands.any((i) => i.framed)) "import 'site.dart';",
        'final islands = [${[for (final (i, island) in islands.indexed) '(i$i.${island.function}, ${island.framed ? 'islandFrame' : 'null'})'].join(', ')}];',
        'final ahead = [${[for (final (i, island) in islands.indexed)
          if (island.later) 'i$i.preload'].join(', ')}];',
      ].join('\n'),
    );
  final eph = '$work/script-$name';
  // Only what the islands import: what a page is written from would bring its
  // templates' parts along, for names they share with the islands' code.
  final pruned = _stage(
    eph,
    imported({...sources, 'roots_$name.dart': roots.path}, 'roots_$name.dart'),
    {'roots_$name'},
  );
  // What a later island needs of the cats' package goes with its code.
  final waits = islands.any((i) => i.later);
  bool cats(String package) => waits && package == 'bb_mascots';
  _registry(
    '$eph/app/registry.g.dart',
    'registerParts',
    pruned,
    (package) => !cats(package),
  );
  final art = [
    for (final f in Directory('$out/$_art').listSync().whereType<File>())
      "'$_art/${f.uri.pathSegments.last}'",
  ]..sort();
  for (final (i, island) in islands.indexed) {
    if (!island.later) continue;
    _registry('$eph/app/later_parts$i.g.dart', 'registerLater', pruned, cats);
    File('$eph/app/later$i.dart').writeAsStringSync('''
import 'package:bb_web_core/core.dart';
import '${island.file}' as island;
import 'later_parts$i.g.dart';

/// Everything the island needs before it is built.
Future<void> ready(bool dark) {
  registerLater();
  registerAssets(const [${art.join(', ')}]);
  return island.preload(dark);
}

Widget build(BuildContext context) => island.${island.function}(context);
''');
  }
  File('$eph/app/main.dart').writeAsStringSync('''
import 'package:bb_web_core/browser.dart';
import 'package:bb_web_core/core.dart' show Island;
import 'registry.g.dart';
${_imports([for (final i in islands)
    if (!i.later) i], islands)}
${[for (final (i, island) in islands.indexed)
    if (island.later) "import 'later$i.dart' deferred as l$i;"].join('\n')}
void main() {
  registerParts();
  attachIslands([
${[for (final (i, island) in islands.indexed)
    if (!island.later) "    Island('${island.name}', i$i.${island.function}, ${island.frame}),"].join('\n')}
  ], later: {
${[for (final (i, island) in islands.indexed)
    if (island.later) "    '${island.name}': () async {\n      await l$i.loadLibrary();\n      await l$i.ready(prefersDark());\n      return Island('${island.name}', l$i.build, ${island.frame});\n    },"].join('\n')}
  });
}
''');
  // No source maps: their names would read as names of the scripts.
  await _run([
    'compile',
    'js',
    '--packages=$eph/.dart_tool/package_config.json',
    '-O4',
    '--no-source-maps',
    '--dump-info=json',
    '-o',
    '$out/$name.js',
    '$eph/app/main.dart',
  ]);
  _eager('$out/$name.js');
  _countLines(name, eph, pruned);
}

/// Marks [script] and its parts so that a browser which knows the hint compiles
/// their functions as they arrive, beside the page, and not each one on the
/// page's thread when it is first called.
void _eager(String script) {
  final at = File(script);
  final name = at.uri.pathSegments.last;
  for (final f in at.parent.listSync().whereType<File>()) {
    final other = f.uri.pathSegments.last;
    if (other == name ||
        other.startsWith('${name}_') && other.endsWith('.part.js')) {
      f.writeAsStringSync(
        '//# allFunctionsCalledOnLoad\n${f.readAsStringSync()}',
      );
    }
  }
}

/// Copies the sources and what they reach of the kit into [eph], ready to compile.
Pruned _stage(String eph, Map<String, String> sources, Set<String> roots) {
  final app = Directory('$eph/src')..createSync(recursive: true);
  sources.forEach((as, from) {
    File('${app.path}/$as').parent.createSync(recursive: true);
    File(from).copySync('${app.path}/$as');
  });

  final pruned = prune(
    packages: {...kitPackages(repo), 'app': app.path},
    roots: {for (final name in roots) 'package:app/$name.dart'},
    out: eph,
    standIn: '$repo/packages/bb_web_core/lib',
  );

  writePackages(eph, repo, [...kit, 'app']);
  pruned.parts.sort((a, b) => a.type.compareTo(b.type));
  pruned.scopes.sort((a, b) => a.type.compareTo(b.type));
  return pruned;
}

void _list(String out, Pruned pruned) {
  Directory(out).createSync(recursive: true);
  File('$out/pruned.txt').writeAsStringSync(
    [
      for (final f in pruned.files)
        '${f.uri} ${[
          for (final d in f.decls)
            if (d.kept) '\n    ${d.names.join(',')} (${d.why})${[for (final m in d.parts)
                if (m.kept) '\n      .${m.name.split('@').first} (${m.why})'].join()}',
        ].join()}',
    ].join('\n'),
  );
}

void _registry(
  String path,
  String function,
  Pruned pruned, [
  bool Function(String package)? of,
]) {
  final parts = [
    for (final p in pruned.parts)
      if (of?.call(p.file.package) ?? true) p,
  ];
  final scopes = [
    for (final s in pruned.scopes)
      if (of?.call(s.file.package) ?? true) s,
  ];
  File(path).writeAsStringSync(
    [
      "import 'package:bb_web_core/core.dart';",
      for (var i = 0; i < parts.length; i++)
        "import '${parts[i].file.uri}' as p$i;",
      for (var i = 0; i < scopes.length; i++)
        "import '${scopes[i].file.uri}' as s$i;",
      'void $function() {',
      for (var i = 0; i < parts.length; i++)
        "  ${parts[i].type.endsWith('Decoration') ? 'decorationPart' : 'part'}(p$i.${parts[i].function});",
      for (var i = 0; i < scopes.length; i++)
        "  scope('${scopes[i].type}', s$i.webEncode${scopes[i].type}, s$i.webDecode${scopes[i].type});",
      '}',
    ].join('\n'),
  );
}

/// Pages with a script of their own.
Future<void> _page(
  String name,
  String out,
  String work,
  Map<String, String> sources, {
  String? script,
  // Several pages from one script: what each shows, which is also its name.
  List<String>? shown,
}) async {
  final eph = '$work/$name';
  final pruned = _stage(eph, sources, {name});
  _list(out, pruned);
  _registry('$eph/app/registry.g.dart', 'registerParts', pruned);
  final options =
      'title: title, script: args.length > 1 ? args[1] : null, whole: true';
  final write = shown == null
      ? 'writePage(args[0], page, $options);'
      // A page the web refuses to build is not written; the runner reads why.
      : '''final refused = <String, String>{};
  for (final name in const [${shown.map((s) => "'$s'").join(', ')}]) {
    shown = name;
    try {
      writePage('\${args[0]}/\$name.html', page, $options);
    } on UnsupportedError catch (e) {
      refused[name] = '\${e.message}';
    }
  }
  File('\${args[0]}/refused.json').writeAsStringSync(jsonEncode(refused));''';
  File('$eph/app/ssr.dart').writeAsStringSync('''
${shown == null ? '' : "import 'dart:convert';\nimport 'dart:io';\n"}import 'package:bb_web_core/server.dart';
import '$name.dart';
import 'registry.g.dart';
void main(List<String> args) {
  registerParts();
  $write
}
''');
  Directory(out).createSync(recursive: true);
  final packages = '--packages=$eph/.dart_tool/package_config.json';
  await _run([
    packages,
    '$eph/app/ssr.dart',
    shown == null ? '$out/index.html' : out,
    ?script,
  ]);

  if (script != null) {
    File('$eph/app/main.dart').writeAsStringSync('''
import 'package:bb_web_core/browser.dart';
import '$name.dart';
import 'registry.g.dart';
void main() {
  registerParts();
  ${shown == null ? '' : r"shown = Uri.base.pathSegments.last.replaceFirst('.html', '');"}
  attach(page);
}
''');
    await _run([
      'compile',
      'js',
      packages,
      '-O4',
      '--dump-info=json',
      '-o',
      '$out/$script',
      '$eph/app/main.dart',
    ]);
    _eager('$out/$script');
  }

  _countLines(name, eph, pruned);
}

void _countLines(String name, String eph, Pruned pruned) {
  final lines = <String, int>{};
  for (final f in pruned.files) {
    lines.update(
      f.package,
      (n) => n + _count('$eph/${f.package}/${f.path}'),
      ifAbsent: () => _count('$eph/${f.package}/${f.path}'),
    );
  }
  stdout.writeln(
    '$name: ${pruned.parts.length} web parts; pruned source lines $lines',
  );
}

int _count(String path) =>
    File(path)
        .readAsLinesSync()
        .where((l) => l.trim().isNotEmpty && !l.trim().startsWith('//'))
        .length;
