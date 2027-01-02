// One shared note as a page: a request, one JSON object, on stdin, and the HTML
// document on stdout. A request that cannot be read or drawn leaves stdout
// empty, says why on stderr without the note's words, and exits with 1.
//
//   dart run tool/program.dart --entry program/note_page.dart --out <folder>
//   <folder>/note_page < request.json > page.html
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bb_web_core/server.dart';
import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat/theme/bb_theme.dart' show BbThemeScope;
import 'package:bb_ui/notes.dart';
import 'package:bb_ui/pages.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  try {
    final bytes = await stdin.fold<List<int>>(
      [],
      (all, part) => all..addAll(part),
    );
    // Nothing but the page is written to stdout.
    final html = runZoned(
      () => _write(utf8.decode(bytes)),
      zoneSpecification: ZoneSpecification(print: (_, _, _, _) {}),
    );
    stdout.add(utf8.encode(html));
    await stdout.flush();
    // A widget may have started a timer, which would keep this running.
    exit(0);
  } catch (e) {
    // The kind only: a message may quote the note.
    stderr.writeln(
      e is FormatException
          ? 'the request is not a JSON object in UTF-8'
          : 'the page could not be written (${e.runtimeType})',
    );
    exit(1);
  }
}

String _write(String request) {
  // No control characters in a page, nor half a surrogate pair.
  final json = jsonDecode(
    request,
    reviver: (_, value) => value is String ? _clean(value) : value,
  );
  if (json is! Map) throw const FormatException();
  final note = Note.fromJson(json['note']), page = _map(json['page']);
  final name = note.title.trim().isEmpty ? 'Untitled' : note.title;
  final about = page['description'] is String
      ? _string(page['description'])
      : null;
  final preview = page['preview'];
  return pageHtml(
    () => _Page(note, NoteFrom.fromJson(page['from'], icon: page['icon'])),
    title: name,
    about: about,
    icon: page['icon'] is String ? _string(page['icon']) : null,
    fonts: page['fonts'] is String ? _string(page['fonts']) : 'fonts',
    meta: [
      for (final tag in _list(page['meta']).map(_map))
        (
          name: tag['name'] is String ? _string(tag['name']) : null,
          property: tag['property'] is String ? _string(tag['property']) : null,
          content: _string(tag['content']),
        ),
      if (preview is Map)
        ...previewTags(
          title: name,
          description: about,
          url: _string(preview['url']),
          site: _string(preview['site']),
          image: _picture(preview['image']),
          icon: _picture(preview['icon']),
        ),
    ],
  );
}

PreviewImage? _picture(Object? value) {
  if (value is! Map) return null;
  int? size(Object? of) => of is num && of.isFinite ? of.round() : null;
  return (
    url: _string(value['url']),
    width: size(value['width']),
    height: size(value['height']),
    alt: _string(value['alt']),
  );
}

final _controls = RegExp(r'[\x00-\x08\x0B-\x1F\x7F]');

String _clean(String s) => String.fromCharCodes(
  // Runes join the pairs; a half left alone is no character.
  s
      .replaceAll(_controls, '')
      .runes
      .map((c) => c >= 0xD800 && c <= 0xDFFF ? 0xFFFD : c),
);

Map<Object?, Object?> _map(Object? value) => value is Map ? value : const {};
List<Object?> _list(Object? value) => value is List ? value : const [];
String _string(Object? value) => value is String ? value : '';

class _Page extends StatelessWidget {
  const _Page(this.note, this.from);
  final Note note;
  final NoteFrom? from;

  @override
  Widget build(BuildContext context) => BbThemeScope(
    brightness: MediaQuery.platformBrightnessOf(context),
    density: Density.forPlatform(defaultTargetPlatform),
    child: PageTheme(child: NotePage(note, from: from)),
  );
}
