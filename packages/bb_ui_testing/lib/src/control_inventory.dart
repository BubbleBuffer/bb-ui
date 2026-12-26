// The inventory reads bb_ui's ControlMark from the app's own bb_ui. A package
// dependency would add a second source for bb_ui to an app that pins it from
// Git, so the package is imported without being declared.
// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';

import 'package:bb_ui/bb_ui.dart'
    show
        CommandPalette,
        ControlMark,
        EdgeStrip,
        MenuSurface,
        ModalPanelRoute,
        Run,
        SheetSurface,
        ToolRail;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rule names a [ControlFinding] can carry.
const duplicateActionRule = 'duplicate-action';
const lookAlikeRule = 'look-alike';
const toggleShadowRule = 'toggle-shadow';
const identityIntentRule = 'identity-intent';

const _secondaryRegions = {'command-palette', 'menu'};

/// One interactive control on stage, as its `ControlMark` reports it.
class ControlEntry {
  ControlEntry._({
    required this.intent,
    required this.actionId,
    required this.action,
    required this.isValue,
    required this.widget,
    required this.label,
    required this.tooltip,
    required this.icon,
    required this.key,
    required this.enabled,
    required this.region,
  });

  /// The Intent a tap runs (for a value control, the one built from its
  /// current or next value).
  final Intent intent;

  /// Equal for entries whose Intents have one runtime type and are `==`.
  final int actionId;

  /// The readable action key: the Intent's type, plus `[n]` or its
  /// properties when Intents of that type differ.
  final String action;
  final bool isValue;

  /// The control's widget type.
  final String widget;
  final String? label, tooltip, icon, key;
  final bool enabled;

  /// The nearest known container: `tool-rail`, `edge-strip`, `sheet`, `menu`,
  /// `modal`, `command-palette`, or `body`.
  final String region;

  /// Command palette and menus; every other region is primary.
  bool get secondary => _secondaryRegions.contains(region);

  /// Short text for findings.
  String get describe {
    final name = label ?? tooltip ?? icon ?? key ?? '';
    return '$widget${name.isEmpty ? '' : ' "$name"'} in $region -> $action';
  }

  Map<String, Object?> toJson() => {
    'action': action,
    'value': isValue,
    'widget': widget,
    'label': label,
    'tooltip': tooltip,
    'icon': icon,
    'key': key,
    'enabled': enabled,
    'region': region,
    'surface': secondary ? 'secondary' : 'primary',
  };
}

/// One broken rule: [rule], the [keys] an allowlist entry can name (the
/// action keys, and for `look-alike` the shared text or icon first), and the
/// [controls] involved.
class ControlFinding {
  ControlFinding(this.rule, this.detail, this.keys, this.controls);

  final String rule;
  final String detail;
  final List<String> keys;
  final List<ControlEntry> controls;

  @override
  String toString() =>
      '$rule: $detail\n${controls.map((c) => '    ${c.describe}').join('\n')}';

  Map<String, Object?> toJson() => {
    'rule': rule,
    'detail': detail,
    'keys': keys,
    'controls': controls.map((c) => c.toJson()).toList(),
  };
}

/// Every interactive bb_ui control on stage in one view.
class ControlInventory {
  ControlInventory._(this.view, this.controls);

  final String view;
  final List<ControlEntry> controls;

  List<ControlEntry> get _primary =>
      controls.where((c) => !c.secondary).toList();

  /// Checks the four redundancy rules; [allowlist] is the path of a text
  /// file with one `<rule> <action key or label>` entry per line (see
  /// `docs/testing.md`).
  ControlCheck check({String? allowlist}) {
    final found = _findings();
    final entries = allowlist == null ? <_Allow>[] : _readAllowlist(allowlist);
    final applicable = entries.where((e) => e.view == null || e.view == view);
    final used = <_Allow>{};
    final open = <ControlFinding>[];
    final allowed = <ControlFinding>[];
    for (final finding in found) {
      final hits = applicable.where(
        (e) => e.rule == finding.rule && finding.keys.contains(e.key),
      );
      if (hits.isEmpty) {
        open.add(finding);
      } else {
        used.addAll(hits);
        allowed.add(finding);
      }
    }
    return ControlCheck._(this, open, allowed, [
      for (final e in applicable)
        if (!used.contains(e)) '${e.rule} ${e.key}',
    ]);
  }

  List<ControlFinding> _findings() {
    final primary = _primary;
    final findings = <ControlFinding>[];

    final byAction = <int, List<ControlEntry>>{};
    for (final c in primary) {
      byAction.putIfAbsent(c.actionId, () => []).add(c);
    }
    for (final group in byAction.values.where((g) => g.length > 1)) {
      findings.add(
        ControlFinding(
          duplicateActionRule,
          'the action ${group.first.action} is on ${group.length} controls',
          _keys([group.first.action], group),
          group,
        ),
      );
    }

    final byText = <String, List<ControlEntry>>{};
    final byIcon = <String, List<ControlEntry>>{};
    for (final c in primary) {
      for (final text in {?c.label, ?c.tooltip}) {
        if (text.trim().isNotEmpty) {
          byText.putIfAbsent(text.trim(), () => []).add(c);
        }
      }
      if (c.icon != null) byIcon.putIfAbsent(c.icon!, () => []).add(c);
    }
    for (final (kind, groups) in [('text', byText), ('icon', byIcon)]) {
      for (final MapEntry(key: shared, value: group) in groups.entries) {
        final actions = {for (final c in group) c.actionId: c.action};
        if (actions.length < 2) continue;
        findings.add(
          ControlFinding(
            lookAlikeRule,
            'the $kind "$shared" is on controls with ${actions.length} '
            'different actions',
            _keys([shared, ...actions.values], group),
            group,
          ),
        );
      }
    }

    // The type of a Run says nothing about its action, so there each action
    // is a group of its own.
    final byType = <Object, List<ControlEntry>>{};
    for (final c in primary) {
      final intent = c.intent;
      byType
          .putIfAbsent(
            intent is Run ? c.actionId : intent.runtimeType,
            () => [],
          )
          .add(c);
    }
    for (final group in byType.values) {
      final type = group.first.intent.runtimeType;
      if (group.any((c) => c.isValue) && group.any((c) => !c.isValue)) {
        findings.add(
          ControlFinding(
            toggleShadowRule,
            'a value control and a command control both send $type',
            _keys(['$type'], group),
            group,
          ),
        );
      }
      // Unequal Intents of one type that both hash by identity: if two of
      // them are the same action in spirit, `==` cannot tell, so the other
      // rules miss the duplicate.
      final byIdentity = <int, ControlEntry>{
        for (final c in group)
          if (c.intent.hashCode == identityHashCode(c.intent)) c.actionId: c,
      };
      if (byIdentity.length > 1) {
        findings.add(
          ControlFinding(
            identityIntentRule,
            '$type has ${byIdentity.length} unequal Intents that hash by '
            'identity; give it value equality (extend ValueIntent)',
            _keys(['$type'], group),
            group,
          ),
        );
      }
    }
    return findings;
  }

  Map<String, Object?> toJson() => {
    'view': view,
    'controls': controls.map((c) => c.toJson()).toList(),
  };
}

/// The outcome of [ControlInventory.check]: findings no allowlist entry
/// covers, findings it does, and entries that matched nothing (stale).
class ControlCheck {
  ControlCheck._(this.inventory, this.findings, this.allowed, this.stale);

  final ControlInventory inventory;
  final List<ControlFinding> findings, allowed;
  final List<String> stale;

  bool get passed => findings.isEmpty && stale.isEmpty;

  String get summary {
    final controls = inventory.controls;
    final secondary = controls.where((c) => c.secondary).length;
    return '${controls.length} controls (${controls.length - secondary} primary, '
        '$secondary secondary): ${findings.length} findings, '
        '${allowed.length} allowed; ${stale.length} stale allowlist entries.';
  }

  /// The failure text: every open finding and stale entry.
  String get message => [
    'Control inventory of "${inventory.view}" failed. $summary',
    ...findings.map((f) => f.toString()),
    for (final entry in stale)
      'stale allowlist entry (matches no finding): $entry',
  ].join('\n');

  Map<String, Object?> toJson() => {
    'view': inventory.view,
    'summary': {
      'controls': inventory.controls.length,
      'findings': findings.length,
      'allowed': allowed.length,
      'staleAllowlist': stale.length,
      'passed': passed,
    },
    'findings': findings.map((f) => f.toJson()).toList(),
    'allowed': allowed.map((f) => f.toJson()).toList(),
    'staleAllowlist': stale,
    'controls': inventory.controls.map((c) => c.toJson()).toList(),
  };

  String toMarkdown() {
    final buffer = StringBuffer(
      '# Control inventory: ${inventory.view}\n\n$summary\n\n',
    );
    for (final (title, list) in [
      ('Findings', findings),
      ('Allowed', allowed),
    ]) {
      if (list.isEmpty) continue;
      buffer.writeln('## $title\n');
      for (final f in list) {
        buffer.writeln('- **${f.rule}**: ${_cell(f.detail)}');
        for (final c in f.controls) {
          buffer.writeln('  - ${_cell(c.describe)}');
        }
      }
      buffer.writeln();
    }
    if (stale.isNotEmpty) {
      buffer.write('Stale allowlist entries: ${stale.join(', ')}.\n\n');
    }
    buffer
      ..writeln('## Controls\n')
      ..writeln(
        '| Action | Value | Widget | Label | Tooltip | Icon | Key | '
        'Enabled | Region |',
      )
      ..writeln('| --- | --- | --- | --- | --- | --- | --- | --- | --- |');
    for (final c in inventory.controls) {
      buffer.writeln(
        '| ${_cell(c.action)} | ${c.isValue ? 'yes' : ''} | ${_cell(c.widget)} '
        '| ${_cell(c.label ?? '')} | ${_cell(c.tooltip ?? '')} '
        '| ${c.icon ?? ''} | ${_cell(c.key ?? '')} | ${c.enabled} '
        '| ${c.region} |',
      );
    }
    return buffer.toString();
  }
}

/// [first] plus the Intent type names of [group], so an allowlist entry can
/// name a type to cover all of its actions.
List<String> _keys(List<String> first, List<ControlEntry> group) =>
    {...first, for (final c in group) '${c.intent.runtimeType}'}.toList();

String _cell(String value) => value.replaceAll('|', r'\|');

class _Allow {
  _Allow(this.view, this.rule, this.key);
  final String? view;
  final String rule, key;
}

List<_Allow> _readAllowlist(String path) {
  final entries = <_Allow>[];
  for (final raw in File(path).readAsLinesSync()) {
    var line = raw.replaceFirst(RegExp(r'(^|\s)#(\s|$).*'), '').trim();
    if (line.isEmpty) continue;
    String? view;
    if (line.startsWith('[')) {
      final end = line.indexOf(']');
      if (end < 0) throw FormatException('Unclosed [view] in "$raw".');
      view = line.substring(1, end).trim();
      line = line.substring(end + 1).trim();
    }
    final split = line.indexOf(RegExp(r'\s'));
    if (split < 0) {
      throw FormatException('Allowlist entry needs "<rule> <key>": "$raw".');
    }
    entries.add(
      _Allow(view, line.substring(0, split), line.substring(split).trim()),
    );
  }
  return entries;
}

/// Lists the interactive controls on stage in the pumped view of [tester]:
/// every bb_ui control that takes an `intent` and is not offstage.
///
/// Two Intents are the same action when they have the same runtime type and
/// are `==`, so a payload Intent should implement `==`.
ControlInventory takeControlInventory(
  WidgetTester tester, {
  required String view,
}) {
  final marks = tester.elementList(find.byType(ControlMark)).toList();
  // Per runtime type, the distinct Intents seen, each with its action id.
  final classes = <Type, List<(Intent, int)>>{};
  final found = <(Element, ControlMark, Intent, int)>[];
  var nextId = 0;
  for (final element in marks) {
    final mark = element.widget as ControlMark;
    final intent = mark.intent;
    if (intent == null) continue;
    final sameType = classes.putIfAbsent(intent.runtimeType, () => []);
    // A Run without a function or an id is no action, so it repeats none.
    final empty = intent is Run && intent.run == null && intent.id == null;
    var index = empty ? -1 : sameType.indexWhere((other) => other.$1 == intent);
    if (index < 0) {
      sameType.add((intent, nextId++));
      index = sameType.length - 1;
    }
    found.add((element, mark, sameType[index].$1, sameType[index].$2));
  }
  final controls = <ControlEntry>[
    for (final (element, mark, intent, id) in found)
      ControlEntry._(
        intent: intent,
        actionId: id,
        action: _actionKey(intent, [
          for (final (other, _) in classes[intent.runtimeType]!) other,
        ]),
        isValue: mark.isValue,
        widget: '${mark.control}',
        label: mark.label ?? mark.semanticLabel,
        tooltip: mark.tooltip,
        icon: mark.icon?.name,
        key: switch (mark.controlKey) {
          null => null,
          ValueKey(:final value) => '$value',
          final other => '$other',
        },
        enabled: mark.enabled,
        region: _regionOf(element),
      ),
  ];
  return ControlInventory._(view, controls);
}

String _actionKey(Intent intent, List<Intent> sameType) {
  final type = '${intent.runtimeType}';
  if (sameType.length == 1) return type;
  final props = intent
      .toDiagnosticsNode()
      .getProperties()
      .where((p) => p.level != DiagnosticLevel.hidden)
      .map((p) => '${p.name}: ${p.toDescription()}')
      .toList();
  return props.isEmpty
      ? '$type[${sameType.indexOf(intent) + 1}]'
      : '$type(${props.join(', ')})';
}

String _regionOf(Element element) {
  var region = 'body';
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    final found = switch (widget) {
      ToolRail() => 'tool-rail',
      EdgeStrip() => 'edge-strip',
      CommandPalette() => 'command-palette',
      SheetSurface() => 'sheet',
      MenuSurface() =>
        ModalRoute.of<Object?>(ancestor) is ModalPanelRoute ? 'modal' : 'menu',
      _ => null,
    };
    if (found == null) return true;
    region = found;
    return false;
  });
  return region;
}

/// Fails the test with every open finding of [inventory] and every stale
/// [allowlist] entry. Writes `<view>.json` and `<view>.md` to
/// [reportDirectory] first (pass null to skip the files).
void expectDistinctControls(
  ControlInventory inventory, {
  String? allowlist,
  String? reportDirectory = 'build/control-inventory',
}) {
  final check = inventory.check(allowlist: allowlist);
  if (reportDirectory != null) {
    final name = inventory.view.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final directory = Directory(reportDirectory)..createSync(recursive: true);
    File('${directory.path}/$name.json').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(check.toJson())}\n',
    );
    File('${directory.path}/$name.md').writeAsStringSync(check.toMarkdown());
  }
  if (!check.passed) fail(check.message);
}
