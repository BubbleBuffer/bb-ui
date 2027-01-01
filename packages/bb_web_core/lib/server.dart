/// Writes a page to a file, in the Dart VM.
library;

import 'dart:io';

import 'core.dart';
import 'src/css.dart';
import 'src/draw_vm.dart';
import 'src/island_page.dart';
import 'src/node.dart';
import 'src/page.dart';
import 'src/passes.dart';
import 'src/presses.dart';

const _fonts = {
  'Atkinson Hyperlegible Next': ('atkinson.woff2', '200 800'),
  'Bricolage Grotesque': ('bricolage.woff2', '200 800'),
  'Fragment Mono': ('fragment-mono.woff2', '400'),
};

String _escape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('"', '&quot;');

final _closesStyle = RegExp('</(?=style)', caseSensitive: false);

const _empty = {'input', 'img', 'br', 'hr', 'source'};

/// The words of [node], for the name of a heading that has none.
String _words(VNode node) => [
  ?node.text,
  for (final child in node.children) _words(child),
].join(' ').trim();

/// Gives every heading without an id one from its words.
void _nameHeadings(VNode node, Set<String> taken) {
  if (RegExp(r'^h[1-6]$').hasMatch(node.tag) && !node.attrs.containsKey('id')) {
    var name = _words(node)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    if (name.isEmpty) name = 'section';
    var id = name;
    for (var i = 2; !taken.add(id); i++) {
      id = '$name-$i';
    }
    node.attrs['id'] = id;
  }
  for (final child in node.children) {
    _nameHeadings(child, taken);
  }
}

bool _has(VNode node, bool Function(VNode node) what) =>
    what(node) || node.children.any((c) => _has(c, what));

void _walk(VNode node, void Function(VNode node) see) {
  see(node);
  for (final child in node.children) {
    _walk(child, see);
  }
}

/// A heading a link of the page leads to takes the focus when it is followed.
void _targets(VNode tree) {
  final wanted = <String>{};
  _walk(tree, (n) {
    final href = n.attrs['href'];
    if (href != null && href.startsWith('#'))
      wanted.add(Uri.decodeComponent(href.substring(1)));
  });
  _walk(tree, (n) {
    if (RegExp(r'^h[1-6]$').hasMatch(n.tag) && wanted.contains(n.attrs['id']))
      n.attrs.putIfAbsent('tabindex', () => '-1');
  });
}

/// Marks nothing on the page reads, but for the comparison with Flutter: a page
/// its script takes over as a whole keeps them.
const _unread = {
  'data-block',
  'data-cut',
  'data-flex',
  'data-paint',
  'data-reach',
};

/// The number each drawing is given, apart from what its ids start with.
final _drawn = RegExp(
  '$idMark'
  r'p\d+',
);

/// The drawings the page holds more than once, as a copy for another width
/// does, each by what it draws: its name, to be written once and pointed at.
/// One that paints with a gradient or clips says where those are, and a short
/// one is as short written out, so both stay where they are.
Map<String, String> _same(VNode tree) {
  final seen = <String>{};
  final same = <String, String>{};
  _walk(tree, (n) {
    for (final svg in [?n.markup, ?n.darkMarkup]) {
      final drawing = svg.replaceAll(_drawn, idMark);
      if (drawing.length < 1000 ||
          drawing.contains('url(#') ||
          seen.add(drawing))
        continue;
      same.putIfAbsent(drawing, () => 'bbs${same.length}');
    }
  });
  return same;
}

/// What is inside the outermost element of [drawing].
String _inside(String drawing) => drawing.substring(
  drawing.indexOf('>') + 1,
  drawing.length - '</svg>'.length,
);

/// The drawing [svg] as the page holds it, its ids starting with [id].
String _drawing(String svg, String id, Map<String, String> same) {
  final name = same[svg.replaceAll(_drawn, idMark)];
  if (name == null) return svg.replaceAll(idMark, id);
  return '${svg.substring(0, svg.indexOf('>') + 1)}<use href="#$name"/></svg>';
}

/// [at] goes in front of a link within the page, which a base would otherwise
/// send to the site's first page.
void _html(
  VNode node,
  StringBuffer out,
  String at,
  Map<String, String> same,
  bool whole,
) {
  out.write('<${node.tag}');
  final classes = [?node.scope, ?node.name].join(' ');
  if (classes.isNotEmpty) out.write(' class="$classes"');
  node.attrs.forEach((k, v) {
    if (!whole && _unread.contains(k)) return;
    out.write(
      ' $k="${_escape(k == 'href' && v.startsWith('#') ? '$at$v' : v)}"',
    );
  });
  final area = node.tag == 'textarea';
  if (node.value != null && !area)
    out.write(' value="${_escape(node.value!)}"');
  out.write('>');
  if (_empty.contains(node.tag)) return;
  // A line break right after the tag is not part of a textarea's text.
  if (area) out.write('\n${_escape(node.value ?? '')}');
  if (node.text case final text?) {
    // HTML reads no entities in a style element: its text is written as it is,
    // only kept from closing the element early.
    out.write(
      node.tag == 'style'
          ? text.replaceAll(_closesStyle, r'<\/')
          : _escape(text),
    );
  }
  if (node.markup case final light?) {
    if (node.darkMarkup case final dark?) {
      String marked(String svg, String name, String id) =>
          _drawing(svg, id, same).replaceFirst('<svg ', '<svg class="$name" ');
      out
        ..write(marked(light, 'bbl', ''))
        ..write(marked(dark, 'bbd', 'd'));
    } else {
      out.write(_drawing(light, '', same));
    }
  }
  for (final child in node.children) {
    _html(child, out, at, same, whole);
  }
  out.write('</${node.tag}>');
}

/// The page [build] yields. [root] is the way from the page to the folder its
/// links are written from, and [at] the way back.
///
/// A [script] goes on a page that has an island, and the page keeps presses for
/// it. A [whole] page is taken over by its script from the top.
/// Puts what stands for an element at other widths after it.
void _beside(VNode node) {
  if (node.children.any((c) => c.also != null)) {
    final all = [
      for (final child in node.children) ...[child, ...?child.also],
    ];
    node.children
      ..clear()
      ..addAll(all);
  }
  node.children.forEach(_beside);
}

/// A group of radio buttons is one stop for the Tab key, at the chosen one; the
/// script moves among them with the arrow keys.
void _rove(VNode tree) => _walk(tree, (group) {
  if (group.attrs['role'] != 'radiogroup') return;
  final radios = <VNode>[];
  _walk(group, (n) {
    if (n.tag == 'button' &&
        n.attrs['role'] == 'radio' &&
        !n.attrs.containsKey('disabled'))
      radios.add(n);
  });
  if (radios.isEmpty) return;
  final stop = radios.firstWhere(
    (n) => n.attrs['aria-checked'] == 'true',
    orElse: () => radios.first,
  );
  for (final radio in radios) {
    radio.attrs['tabindex'] = identical(radio, stop) ? '0' : '-1';
  }
});

/// Runs the script named by the link before it, once the page has been read and
/// drawn: the page's first layout and the script's start are then two tasks.
const _afterPicture =
    'const at=document.currentScript.previousElementSibling.href;'
    'addEventListener("DOMContentLoaded",()=>requestAnimationFrame(()=>setTimeout(()=>'
    'document.head.append(Object.assign(document.createElement("script"),{src:at})))));';

/// The colour of the first box that paints, for what the browser shows around
/// the page: a phone pulls it past its ends, and hides and shows its own bar.
String _behind(VNode tree) {
  const dark = '@media (prefers-color-scheme:dark)';
  final light = <String, String>{}, night = <String, String>{};
  for (
    VNode? box = tree;
    box != null;
    box = box.children.length == 1 ? box.children.first : null
  ) {
    light.addAll(box.css);
    night.addAll(box.css);
    box.rules.forEach((at, css) {
      if (at.$2 == dark && at.$3.isEmpty) night.addAll(css);
    });
    if (!box.css.containsKey('background-color')) continue;
    String colour(Map<String, String> from) =>
        from['background-color']!.replaceAllMapped(
          RegExp(r'var\((--\w+)\)'),
          (m) => from[m[1]] ?? m[0]!,
        );
    return 'html{background:${colour(light)}}$dark{html{background:${colour(night)}}}';
  }
  return '';
}

void writePage(
  String path,
  Widget Function() build, {
  required String title,
  String? script,
  bool whole = false,
  String root = '',
  String fonts = '../fonts',
  String at = '',
  String? about,
}) {
  final written = Page(build, whole: whole);
  final tree = written.frame();
  _nameHeadings(tree, {'main'});
  final found = whole ? <String>{} : markIslands(tree, devices);
  if (!whole && found.isEmpty) script = null;
  _beside(tree);
  _targets(tree);
  _rove(tree);
  final inline = <String>{};
  _walk(tree, (n) {
    if (n.script case final own?) inline.add(own);
  });
  final sheet = Sheet()..add(tree);
  final body = StringBuffer();
  final same = _same(tree);
  _html(tree, body, at, same, whole);
  // Apart from the page, so that a script taking an element over removes none.
  final shared = same.isEmpty
      ? ''
      : '<svg width="0" height="0" style="position:absolute" aria-hidden="true"><defs>'
            '${[for (final MapEntry(key: drawing, value: name) in same.entries) '<g id="$name">${_inside(drawing).replaceAll(idMark, name)}</g>'].join()}'
            '</defs></svg>';
  final words = [...sheet.rules, '$body', shared].join('\n');
  // Whether [family] is what some words of the page are written in first: one
  // only named to stand in is fetched when a letter needs it.
  bool first(String family) => RegExp(
    '(font-family:|font:[^;"{}]*px )("|\'|&quot;)?${RegExp.escape(family)}',
  ).hasMatch(words);
  File(path).writeAsStringSync(
    [
      '<!DOCTYPE html>',
      '<html lang="en">',
      '<head>',
      '<meta charset="utf-8">',
      if (root.isNotEmpty) '<base href="$root">',
      '<meta name="viewport" content="width=device-width,initial-scale=1">',
      '<meta name="color-scheme" content="light dark">',
      '<title>${_escape(title)}</title>',
      if (about != null)
        '<meta name="description" content="${_escape(about)}">',
      '<link rel="icon" href="data:,">',
      // A font the page shows is fetched at once, so that no line moves later.
      for (final MapEntry(key: family, value: (file, _)) in _fonts.entries)
        if (first(family))
          '<link rel="preload" href="$fonts/$file" as="font" type="font/${file.split('.').last}" crossorigin>',
      '<style>',
      for (final MapEntry(key: family, value: (file, weights))
          in _fonts.entries)
        '@font-face{font-family:"$family";src:url($fonts/$file);font-weight:$weights}',
      ...reset,
      '@layer r{${_behind(tree)}}',
      '</style>',
      '<style id="bb">',
      ...sheet.rules,
      '</style>',
      if (script != null) ...[
        '<script>$keptPresses</script>',
        '<link rel="preload" href="$script" as="script" fetchpriority="low">',
        '<script>$_afterPicture</script>',
      ],
      '</head>',
      '<body>',
      if (_has(tree, (n) => n.tag == 'main'))
        '<a class="skip" href="$at#main">Skip to content</a>',
      '<div id="app">$body</div>',
      if (shared.isNotEmpty) shared,
      // A list that follows its end is at its end before the script is there.
      if ('$body'.contains(' data-follow'))
        '<script>for(const l of document.querySelectorAll("[data-follow]")){const end=()=>l.scrollTop=l.scrollHeight;end();'
            // The fonts can change the rows' heights after this has run.
            'document.fonts.ready.then(()=>{if(l.scrollHeight-l.scrollTop-l.clientHeight<l.clientHeight/2)end()})}</script>',
      for (final own in inline) '<script>$own</script>',
      '</body>',
      '</html>',
      '',
    ].join('\n'),
  );
}
