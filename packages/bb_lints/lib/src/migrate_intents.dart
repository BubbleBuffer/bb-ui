// The 0.12 step of `dart run bb_lints:migrate`: bb_ui controls take an
// `Intent` instead of a callback. Turning a callback into an Intent and an
// Action is a design decision, so nothing is rewritten; every call that still
// passes a removed callback gets a one-line TODO above it, once.

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'migrate.dart' show Edit;

const _guide = 'docs/migration-0.12.md in bb-ui';
const _marker = 'TODO(bb_ui 0.12)';

const _command =
    'replace `{old}` with `intent:` (an Intent that an Action answers)';
const _value =
    'replace `{old}` with `intent: (value) => Intent` (an Action answers it)';

/// Widget -> removed argument -> what replaces it.
final _removed = <String, Map<String, String>>{
  for (final w in [
    'IconBtn',
    'PrimaryButton',
    'SecondaryButton',
    'TextBtn',
    'DeviceRow',
    'MarkedRow',
    'MenuItem',
    'DialogButton',
    'PanelRow',
    'ReferenceChip',
    'SearchTypeChip',
    'SearchResultRow',
    'EdgeTab',
    'EdgeStripButton',
    'OutlineButton',
    'SheetItem',
    'FooterAction',
  ])
    w: {'onTap': _command},
  'SwatchButton': {'onPressed': _command},
  'ToolButton': {'onPressed': _command},
  'NoticeBanner': {'onDismiss': _command},
  'StacksCheckbox': {'onChanged': _value},
  'Toggle': {'onChanged': _value},
  'SelectButton': {'onChanged': _value},
  'Segmented': {'onChanged': _value},
  'BbSlider': {'onChanged': _value},
  'SwatchGrid': {'onSelected': _value},
  'DisplayPicker': {'onSelect': _value},
  'TreeRow': {'onPressed': _value},
  'ZoomControl': {
    'onZoomOut': 'replace `onZoomOut` with `zoomOut:` (an Intent)',
    'onZoomIn': 'replace `onZoomIn` with `zoomIn:` (an Intent)',
    'onLabelPressed': 'replace `onLabelPressed` with `label:` (an Intent)',
    'onFit': 'replace `onFit` with `fit:` (an Intent)',
  },
};

/// The TODO insertions for one unit. [content] is the unit's source.
List<Edit> collectIntentEdits(CompilationUnit unit, String content) {
  final v = _IntentCollector(content);
  unit.accept(v);
  return v.edits;
}

class _IntentCollector extends RecursiveAstVisitor<void> {
  _IntentCollector(this.content);
  final String content;
  final edits = <Edit>[];
  final _lines = <int, List<String>>{};

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.constructorName.type;
    final uri = type.element?.library?.uri;
    // A resolved class from another package is not bb_ui's.
    final foreign = uri != null && !uri.path.startsWith('bb_ui/');
    final named = node.constructorName.name == null;
    if (!foreign && named) _check(node, type.name.lexeme, node.argumentList);
    super.visitInstanceCreationExpression(node);
  }

  // Without `new` or `const`, a call to an unresolved class parses as a
  // method call.
  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null) {
      _check(node, node.methodName.name, node.argumentList);
    }
    super.visitMethodInvocation(node);
  }

  void _check(AstNode call, String name, ArgumentList args) {
    if (name == 'PaletteCommand') {
      final has = args.arguments.any(
        (a) => a is NamedArgument && a.name.lexeme == 'intent',
      );
      if (!has) {
        _add(
          call.offset,
          'PaletteCommand needs a required `intent:` (the Intent the command runs)',
        );
      }
      return;
    }
    final removed = _removed[name];
    if (removed == null) return;
    for (final a in args.arguments) {
      if (a is! NamedArgument) continue;
      final old = a.name.lexeme;
      final what = removed[old];
      if (what != null) _add(a.offset, what.replaceAll('{old}', old));
    }
  }

  void _add(int offset, String message) {
    final start = content.lastIndexOf('\n', offset - 1) + 1;
    (_lines[start] ??= []).add(message);
    if (_lines[start]!.length > 1) return;
    final end = content.indexOf('\n', offset);
    final line = content.substring(start, end < 0 ? content.length : end);
    final indent = line.substring(0, line.length - line.trimLeft().length);
    if (_hasTodoAbove(start)) return;
    final lines = _lines[start]!;
    edits.add(_Deferred(start, indent, lines));
  }

  bool _hasTodoAbove(int lineStart) {
    if (lineStart == 0) return false;
    final prevStart = content.lastIndexOf('\n', lineStart - 2) + 1;
    final prev = content.substring(prevStart, lineStart - 1).trim();
    return prev.startsWith('// $_marker');
  }
}

/// An insertion whose text is built when read, so that every message of the
/// same line lands in one comment.
class _Deferred extends Edit {
  _Deferred(int offset, this.indent, this.messages) : super(offset, 0, '');
  final String indent;
  final List<String> messages;

  @override
  String get text =>
      '$indent// $_marker: ${messages.join('; ')}. See $_guide.\n';
}
