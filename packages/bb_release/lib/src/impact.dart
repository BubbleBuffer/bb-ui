// Consumer impact: for a local checkout of a repository that pins packages
// from this one, the release entries between its pin and a target version,
// with the places in its Dart sources that use the symbols they name.

import 'dart:io';

import 'consumers.dart';
import 'docs.dart';
import 'git.dart';
import 'notes.dart';
import 'scan.dart';
import 'versions.dart';

/// One entry to act on, with where the consumer uses its symbols as
/// `file:line`.
class Item {
  Item(this.change, this.uses);

  final Change change;
  final List<String> uses;
}

/// The upgrade of one pin: [items] for the releases after [from] up to [to].
class Upgrade {
  Upgrade({
    required this.pin,
    this.package,
    this.from,
    this.to,
    this.items = const [],
    this.missing = const [],
    this.note,
  });

  final Pin pin;
  final String? package;
  final String? from;
  final String? to;
  final List<Item> items;

  /// Releases in range that `notes.json` has no notes for.
  final List<String> missing;

  /// Why there is nothing to check, when that is so.
  final String? note;

  List<Item> get used => [
    for (final i in items)
      if (i.uses.isNotEmpty) i,
  ];
  List<Item> get unused => [
    for (final i in items)
      if (i.uses.isEmpty) i,
  ];
}

/// Upgrades for every pin on [slug] in the pubspecs of [consumer].
List<Upgrade> planUpgrades(
  Git git,
  String slug,
  List<Package> packages,
  Map<String, List<Release>> history,
  List<SavedNotes> saved,
  Directory consumer, {
  String? to,
  bool fetch = true,
}) {
  final upgrades = <Upgrade>[];
  final files = walkFiles(consumer);
  for (final file in files.where(
    (f) => f == 'pubspec.yaml' || f.endsWith('/pubspec.yaml'),
  )) {
    final pins = parsePins(
      File('${consumer.path}/$file').readAsStringSync(),
      repo: dirName(consumer.path),
      file: file,
      slug: slug,
    );
    final base = file == 'pubspec.yaml'
        ? ''
        : file.substring(0, file.length - 'pubspec.yaml'.length);
    final dart = [
      for (final f in files)
        if (f.startsWith(base) && f.endsWith('.dart')) f,
    ];
    for (final pin in pins) {
      final r = checkPin(git, pin, packages, history, fetch: fetch);
      final name = r.package?.name;
      if (name == null || r.version == null) {
        upgrades.add(
          Upgrade(
            pin: pin,
            package: name,
            note: name == null
                ? 'the package of this pin cannot be told'
                : r.status == PinStatus.unpinned
                ? 'no ref: the pin follows the lockfile'
                : 'the ref does not resolve in this repository',
          ),
        );
        continue;
      }
      final mine = saved.where((n) => n.package == name).toList();
      final released = [
        for (final n in mine)
          if (n.version != null) n.version!,
      ];
      final target =
          to ??
          (released.isEmpty
              ? null
              : released.reduce((a, b) => compareVersions(a, b) >= 0 ? a : b));
      if (target == null) {
        upgrades.add(
          Upgrade(
            pin: pin,
            package: name,
            from: r.version,
            note: 'notes.json has no releases of $name: run notes first',
          ),
        );
        continue;
      }
      bool inRange(String v) =>
          compareVersions(v, r.version!) > 0 && compareVersions(v, target) <= 0;
      final have = {
        for (final n in mine)
          if (n.version != null && n.error == null) n.version!,
      };
      final missing = [
        for (final rel in history[name]!)
          if (!rel.unreleased &&
              inRange(rel.version!) &&
              !have.contains(rel.version))
            rel.version!,
      ];
      final inRelease = [
        for (final n in mine)
          if (n.version != null && inRange(n.version!))
            for (final c in n.changes)
              if (docKinds.contains(c.kind)) c,
      ];
      final changes = [
        ...inRelease.where((c) => c.kind == 'breaking'),
        ...inRelease.where((c) => c.kind != 'breaking'),
      ];

      final sources = {
        for (final f in dart) f: File('${consumer.path}/$f').readAsLinesSync(),
      };
      upgrades.add(
        Upgrade(
          pin: pin,
          package: name,
          from: r.version,
          to: target,
          missing: missing,
          items: [for (final c in changes) Item(c, _uses(c.symbols, sources))],
        ),
      );
    }
  }
  return upgrades;
}

List<String> _uses(List<String> symbols, Map<String, List<String>> sources) {
  final found = <String>[];
  for (final s in symbols.where((s) => s.isNotEmpty)) {
    final re = identifier(s);
    for (final MapEntry(key: file, value: lines) in sources.entries) {
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains(s) && re.hasMatch(lines[i])) {
          found.add('$file:${i + 1}');
        }
      }
    }
  }
  return found.toSet().toList();
}

/// The upgrade checklist for one consumer.
String upgradeMarkdown(String name, List<Upgrade> upgrades) {
  final b = StringBuffer('# Upgrade checklist for $name\n');
  for (final u in upgrades) {
    final ref = u.pin.ref == null ? 'no ref' : '`${u.pin.ref}`';
    b.writeln(
      '\n## ${u.package ?? '?'} in `${u.pin.file}`: '
      '${u.from ?? '?'} -> ${u.to ?? '?'}\n\nPin: $ref.',
    );
    if (u.note != null) b.writeln('\n${u.note}.');
    if (u.missing.isNotEmpty) {
      b.writeln(
        '\nNo notes for ${u.missing.join(', ')}: this list may be '
        'incomplete. Run notes for them.',
      );
    }
    if (u.used.isNotEmpty) b.writeln('\n### Check\n');
    for (final i in u.used) {
      final c = i.change;
      b.writeln(
        '- [ ] **${c.kind}** ${c.version}: ${c.text} '
        '(${c.symbols.map((s) => '`$s`').join(', ')})',
      );
      for (final use in i.uses.take(8)) {
        b.writeln('  - `$use`');
      }
      if (i.uses.length > 8) b.writeln('  - and ${i.uses.length - 8} more');
    }
    if (u.unused.isNotEmpty) b.writeln('\n### No uses found\n');
    for (final i in u.unused) {
      final c = i.change;
      b.writeln(
        '- ${c.kind} ${c.version}: ${c.text}'
        '${c.symbols.isEmpty ? ' (no symbols: check by hand)' : ''}',
      );
    }
  }
  return b.toString();
}

/// One line for the terminal.
String upgradeSummary(String name, List<Upgrade> upgrades) {
  if (upgrades.isEmpty) return '$name: no pins on this repository';
  return '$name: ${[for (final u in upgrades) u.note != null ? '${u.package ?? '?'} ${u.note}' : '${u.package} ${u.from} -> ${u.to}, ${u.used.length} to check '
              '(${u.used.where((i) => i.change.kind == 'breaking').length} breaking), '
              '${u.unused.length} unused'
              '${u.missing.isEmpty ? '' : ', notes missing for ${u.missing.length}'}'].join('; ')}';
}
