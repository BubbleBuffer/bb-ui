// The 0.26 step of `dart run bb_lints:migrate`: the agent kit packages are
// part of bb_ui, and most of bb_ui's single-component libraries are gone from
// the root of `lib/`. Only import and export lines change.

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

import 'migrate.dart' show Edit, applyEdits;

const _kit = 'package:bb_ui/bb_ui.dart';

/// The bb_ui libraries that `bb_ui.dart` alone now stands for.
const _folded = [
  'buttons',
  'color_picker',
  'dpad_focus',
  'feedback',
  'fields',
  'hover',
  'icons',
  'key_chord',
  'layout',
  'lines',
  'lucide',
  'marked_list',
  'menu',
  'mobile_navigation_gesture',
  'modal',
  'number_field',
  'parts',
  'picker_sheet',
  'progress_bar',
  'property_panel',
  'reference_chip',
  'resize_handle',
  'routes',
  'section_header',
  'selection',
  'settings_controls',
  'sheet',
  'slider',
  'stack_card',
  'system_insets',
  'tab_strip',
  'tool_rail',
  'tooltip',
  'tree_row',
  'zoom_control',
];

/// Old library -> the library that has its names now.
final _moved = <String, String>{
  'package:agent_kit/agent_kit.dart': 'package:bb_ui/chat.dart',
  'package:agent_kit/testing.dart': 'package:bb_ui/chat_testing.dart',
  'package:agent_kit_core/agent_kit_core.dart': 'package:bb_ui/chat_model.dart',
  'package:agent_kit_core/fake.dart': 'package:bb_ui/chat_fake.dart',
  'package:agent_kit_bubblepaw/agent_kit_bubblepaw.dart':
      'package:bb_ui/bubblepaw.dart',
  for (final name in _folded) 'package:bb_ui/$name.dart': _kit,
};

/// [content] with its imports and exports pointed at the 0.26 libraries. A line
/// that would repeat another one is removed.
String migrateImports(String content) {
  final unit = parseString(content: content, throwIfDiagnostics: false).unit;
  final edits = <Edit>[];
  final kept = <String>{};
  final directives = unit.directives.whereType<NamespaceDirective>().toList();
  String key(NamespaceDirective d, String uri) => [
    d is ImportDirective ? 'import' : 'export',
    uri,
    content.substring(d.uri.end, d.end),
  ].join(' ');
  for (final d in directives) {
    final uri = d.uri.stringValue;
    if (uri != null && !_moved.containsKey(uri)) kept.add(key(d, uri));
  }
  for (final d in directives) {
    final target = _moved[d.uri.stringValue];
    if (target == null) continue;
    if (kept.add(key(d, target))) {
      edits.add(Edit(d.uri.offset, d.uri.length, "'$target'"));
    } else {
      final newline = content.indexOf('\n', d.end);
      final end = newline < 0 ? content.length : newline + 1;
      edits.add(Edit(d.offset, end - d.offset, ''));
    }
  }
  return applyEdits(content, edits);
}
