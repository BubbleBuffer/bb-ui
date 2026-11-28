// Doc impact: which Markdown pages mention symbols a release changed, which
// of their statements the changes make untrue (one model request per
// matching page), and which new symbols no page mentions.

import 'dart:io';

import 'harness.dart';
import 'notes.dart';
import 'scan.dart';
import 'versions.dart';

/// Kinds of entry that can make a page wrong or leave a feature undocumented.
const docKinds = {'breaking', 'feature', 'fix'};

/// The changes a doc check reads: [saved] releases newer than [since], plus
/// the unreleased one when [unreleased] is set, limited to [docKinds].
List<Change> docChanges(
  List<SavedNotes> saved, {
  String? since,
  bool unreleased = false,
}) => [
  for (final n in saved)
    if (n.version == null
        ? unreleased
        : since == null || compareVersions(n.version!, since) > 0)
      for (final c in n.changes)
        if (docKinds.contains(c.kind)) c,
];

/// For each page, the changes with a symbol it mentions. Pages with none are
/// left out.
Map<String, List<Change>> matchPages(
  Map<String, String> pages,
  List<Change> changes,
) {
  final out = <String, List<Change>>{};
  for (final MapEntry(:key, :value) in pages.entries) {
    final hits = [
      for (final c in changes)
        if (c.symbols.any((s) => s.isNotEmpty && identifier(s).hasMatch(value)))
          c,
    ];
    if (hits.isNotEmpty) out[key] = hits;
  }
  return out;
}

/// New or changed features whose symbols no page mentions, each change
/// carrying only its unmentioned symbols.
List<Change> missingCoverage(Map<String, String> pages, List<Change> changes) {
  final out = <Change>[];
  for (final c in changes) {
    if (c.kind != 'feature' && c.kind != 'breaking') continue;
    final missing = [
      for (final s in c.symbols)
        if (s.isNotEmpty && !pages.values.any(identifier(s).hasMatch)) s,
    ];
    if (missing.isNotEmpty) out.add(c.withSymbols(missing));
  }
  return out;
}

class Stale {
  Stale({required this.symbol, required this.quote, required this.reason});

  final String symbol;
  final String quote;
  final String reason;

  Map<String, Object?> toJson() => {
    'symbol': symbol,
    'quote': quote,
    'reason': reason,
  };
}

/// Parses a model reply into stale findings, dropping malformed ones.
List<Stale> parseStale(String reply) {
  final json = extractJsonObject(reply);
  return [
    for (final s in (json['stale'] as List? ?? const []))
      if (s is Map && s['quote'] is String && s['reason'] is String)
        Stale(
          symbol: '${s['symbol'] ?? ''}',
          quote: s['quote'] as String,
          reason: s['reason'] as String,
        ),
  ];
}

String docsPrompt(
  String path,
  String text,
  List<Change> changes, {
  int maxPage = 40000,
}) {
  final page = text.length > maxPage
      ? '${text.substring(0, maxPage)}\n[page cut at $maxPage characters]'
      : text;
  final list = [
    for (final c in changes)
      '- ${c.kind}, ${c.package} ${c.version ?? 'unreleased'}: ${c.text}'
          '${c.symbols.isEmpty ? '' : ' (${c.symbols.join(', ')})'}',
  ].join('\n');
  return '''
You check one documentation page against changes made to a software library.
Answer with one JSON object and nothing else, in this shape:

{"stale": [{"symbol": "the changed name",
            "quote": "the exact words on the page",
            "reason": "why the change makes them untrue"}]}

Rules:
- List only places where the page states something the changes below make
  untrue: removed or renamed names, changed behaviour, defaults or
  signatures.
- A page that merely does not mention a change is fine.
- Quote the page exactly. Answer {"stale": []} when nothing is untrue.

# Page: $path

$page

# Changes

$list
''';
}

/// One page to check.
class PageJob {
  PageJob(this.repo, this.path, this.text, this.changes);

  final String repo;
  final String path;
  final String text;
  final List<Change> changes;
}

class PageCheck {
  PageCheck(this.job, {this.stale = const [], this.error, this.cached = false});

  final PageJob job;
  final List<Stale> stale;
  final String? error;
  final bool cached;

  Map<String, Object?> toJson() => {
    'repo': job.repo,
    'path': job.path,
    'changes': [for (final c in job.changes) c.toJson()],
    'stale': [for (final s in stale) s.toJson()],
    'error': error,
  };
}

/// Asks [harness] about each page, caching replies by prompt like `notes`.
Future<List<PageCheck>> checkPages(
  List<PageJob> jobs,
  Harness harness, {
  required String cacheDir,
  int pool = 4,
}) {
  Directory(cacheDir).createSync(recursive: true);
  return pooled([
    for (final job in jobs)
      () async {
        final prompt = docsPrompt(job.path, job.text, job.changes);
        final cache = File(
          '$cacheDir/docs-${hashText('${harness.id}\n$prompt')}.txt',
        );
        final cached = cache.existsSync();
        try {
          final reply = cached
              ? cache.readAsStringSync()
              : await harness.complete(prompt);
          final stale = parseStale(reply);
          if (!cached && harness is! EchoHarness) {
            cache.writeAsStringSync(reply);
          }
          return PageCheck(job, stale: stale, cached: cached);
        } on Exception catch (e) {
          return PageCheck(job, error: '$e');
        }
      },
  ], pool);
}

String docsMarkdown(
  String slug,
  List<PageCheck> checks,
  List<Change> missing,
  int changeCount,
) {
  final b = StringBuffer(
    '# Doc impact of $slug\n\n$changeCount changes read.\n',
  );
  final repos = <String>{for (final c in checks) c.job.repo};
  for (final repo in repos) {
    final mine = checks.where((c) => c.job.repo == repo).toList();
    final hits = mine.where((c) => c.stale.isNotEmpty || c.error != null);
    b.writeln(
      '\n## $repo\n\n${mine.length} pages mention a changed symbol; '
      '${hits.length} need attention.',
    );
    for (final c in hits) {
      b.writeln('\n### ${c.job.path}\n');
      if (c.error != null) b.writeln('Check failed: ${c.error}');
      for (final s in c.stale) {
        b.writeln(
          '- ${s.symbol.isEmpty ? '' : '`${s.symbol}`: '}'
          '"${s.quote.replaceAll('\n', ' ')}" -- ${s.reason}',
        );
      }
    }
  }
  b.writeln('\n## Missing coverage in $slug\n');
  if (missing.isEmpty) {
    b.writeln('Every new or changed symbol appears on a page.');
  }
  for (final c in missing) {
    b.writeln(
      '- ${c.kind}, ${c.package} ${c.version ?? 'unreleased'}: ${c.text} '
      '(${c.symbols.map((s) => '`$s`').join(', ')})',
    );
  }
  return b.toString();
}
