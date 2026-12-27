// The 0.38 step of `dart run bb_lints:migrate`: one name per control and one
// meaning per colour name. Calls to the deleted buttons and fields become
// `Button` and `Field`, argument by argument, and the renamed colours of
// `AppColors` follow. What cannot be decided here gets a TODO.

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';

import 'migrate.dart' show Edit;

const _guide = 'docs/migration-0.38.md in bb-ui';
const _marker = 'TODO(bb_ui 0.38)';

/// Deleted class -> the class that replaces it.
const _replacedBy = {
  'PrimaryButton': 'Button',
  'SecondaryButton': 'Button',
  'OutlineButton': 'Button',
  'DialogButton': 'Button',
  'TextBtn': 'Button',
  'IconBtn': 'Button',
  'SettingsField': 'Field',
  'ObscuredField': 'Field',
};

/// Deleted class -> the arguments its last version took. A call with another
/// one is older than this step.
const _known = {
  'PrimaryButton': {'label', 'intent', 'size', 'icon', 'expand', 'keyHint'},
  'SecondaryButton': {
    'label',
    'intent',
    'size',
    'icon',
    'danger',
    'expand',
    'keyHint',
  },
  'OutlineButton': {'label', 'intent', 'danger', 'icon', 'keyHint'},
  'DialogButton': {'label', 'intent', 'color', 'filled', 'height'},
  'TextBtn': {'intent', 'size', 'color', 'icon', 'keyHint'},
  'IconBtn': {
    'intent',
    'size',
    'glyph',
    'color',
    'radius',
    'selected',
    'width',
    'semanticLabel',
    'tooltip',
    'command',
  },
  'SettingsField': {
    'controller',
    'placeholder',
    'onSubmitted',
    'onChanged',
    'mono',
    'fieldKey',
    'autofocus',
    'label',
    'error',
    'trailing',
    'readOnly',
  },
  'ObscuredField': {
    'controller',
    'focusNode',
    'placeholder',
    'autofocus',
    'onChanged',
    'onSubmitted',
    'textInputAction',
    'semanticLabel',
  },
};

/// Properties of a deleted class that its replacement has under no name.
const _gone = {'danger', 'filled', 'height'};

/// Renamed colours whose old names are free now, so a second run finds
/// nothing.
const _renamed = {
  'seam': 'shadow',
  'seamHover': 'shadowHover',
  'stack': 'shadowStack',
  'shadowSmall': 'shadow',
  'shadowMenu': 'shadowHover',
  'rail': 'darkRail',
  'rail2': 'darkRail2',
  'railInk': 'darkRailInk',
  'railMuted': 'darkRailMuted',
  'railLine': 'darkRailLine',
};

/// The swap: `accentInk` is a name before and after, with another meaning.
const _swapped = {'accentText': 'accentInk', 'accentInk': 'onAccent'};

/// The accent names, for a quick look before a library is resolved.
final accentNames = RegExp(r'\b(accentText|accentInk|onAccent)\b');

/// In which state the accent names of a project are.
enum AccentNames {
  /// Before 0.38: `accentInk` is ink on an accent fill.
  old,

  /// Since 0.38: `accentInk` is accent-coloured text.
  current,

  /// Cannot be told from the names in use.
  unknown;

  /// Told from the accent names in use on `AppColors`. `accentText` exists
  /// only before the step and `onAccent` only after it.
  static AccentNames of(Set<String> used) {
    if (!used.contains('accentInk')) return old;
    final before = used.contains('accentText');
    final after = used.contains('onAccent');
    if (before == after) return unknown;
    return before ? old : current;
  }
}

/// Where the step had to leave a decision, and what it rewrote.
class ControlEdits {
  final edits = <Edit>[];

  /// Accent names of `AppColors` in use.
  final accents = <String>{};
  int calls = 0, types = 0, colors = 0;
  final todos = <String>[];
}

/// The edits for one unit. [content] is its source. Without [accents] the
/// swapped colours are left alone.
ControlEdits collectControlEdits(
  CompilationUnit unit,
  String content, {
  AccentNames accents = AccentNames.unknown,
}) {
  final v = _ControlCollector(unit, content, accents);
  unit.accept(v);
  v._writeTodos();
  return v.out;
}

class _ControlCollector extends RecursiveAstVisitor<void> {
  _ControlCollector(this.unit, this.content, this.accents);
  final CompilationUnit unit;
  final String content;
  final AccentNames accents;
  final out = ControlEdits();
  final _notes = <int, List<String>>{};

  // ---- names ---------------------------------------------------------------

  /// The deleted bb_ui class [token] names, or null. [element] is what it
  /// resolves to; unresolved, it is taken for bb_ui's.
  String? _deleted(Token token, Element? element) {
    final name = token.lexeme;
    if (!_replacedBy.containsKey(name)) return null;
    return _ours(element) ? name : null;
  }

  bool _ours(Element? element) {
    final uri = element?.library?.uri;
    return uri == null || uri.path.startsWith('bb_ui/');
  }

  /// Whether the replacement's name means something else in this library.
  bool _taken(String name) {
    final found = unit.declaredFragment?.scope.lookup(name).getter;
    return found != null && !_ours(found);
  }

  void _put(int offset, int length, String text) =>
      out.edits.add(Edit(offset, length, text));

  void _rename(Token token, String text) =>
      _put(token.offset, token.length, text);

  void _note(AstNode at, String message) {
    out.todos.add(message);
    final line = content.lastIndexOf('\n', at.offset - 1) + 1;
    final notes = _notes[line] ??= [];
    if (!notes.contains(message)) notes.add(message);
  }

  void _writeTodos() {
    _notes.forEach((start, messages) {
      final previous = start == 0
          ? ''
          : content.substring(
              content.lastIndexOf('\n', start - 2) + 1,
              start - 1,
            );
      if (previous.trim().startsWith('// $_marker')) return;
      final indent = RegExp(r'[ \t]*').matchAsPrefix(content, start)![0]!;
      _put(
        start,
        0,
        '$indent// $_marker: ${messages.join('; ')}. See $_guide.\n',
      );
    });
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.constructorName.type;
    final old = _deleted(type.name, type.element);
    if (old != null && node.constructorName.name == null) {
      _call(node, type.name, old, node.argumentList);
      node.argumentList.accept(this);
      return;
    }
    if (type.name.lexeme == 'AppColors') _labels(node.argumentList);
    super.visitInstanceCreationExpression(node);
  }

  // Without `new` or `const`, a call to an unresolved class parses as a method
  // call.
  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.target;
    final prefixed =
        target is SimpleIdentifier && target.element is PrefixElement;
    if (target == null || prefixed) {
      final old = _deleted(node.methodName.token, node.methodName.element);
      if (old != null) {
        _call(node, node.methodName.token, old, node.argumentList);
        node.argumentList.accept(this);
        return;
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitNamedType(NamedType node) {
    final old = _deleted(node.name, node.element);
    if (old != null) _type(node, node.name, old);
    super.visitNamedType(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    // `accentInk` and the like are read through their target, below.
    final old = _deleted(node.token, node.element);
    if (old != null && !node.inDeclarationContext()) {
      _type(node, node.token, old);
    }
    super.visitSimpleIdentifier(node);
  }

  void _type(AstNode node, Token token, String old) {
    final name = _replacedBy[old]!;
    if (_taken(name)) {
      _note(node, 'replace `$old` with bb_ui\'s `$name`');
      return;
    }
    out.types++;
    _rename(token, name);
    final call = node.thisOrAncestorOfType<MethodInvocation>();
    if (call != null &&
        call.methodName.name == 'byType' &&
        call.argumentList.arguments.first.offset == node.offset) {
      _note(node, 'this finds every `$name` now, not only a former `$old`');
    }
  }

  /// Whether [node] names a deleted class whose replacement can take its place.
  bool _becomes(String name, Element? element) =>
      _replacedBy.containsKey(name) &&
      _ours(element) &&
      !_taken(_replacedBy[name]!);

  @override
  void visitShowCombinator(ShowCombinator node) => _list(node.shownNames);

  @override
  void visitHideCombinator(HideCombinator node) => _list(node.hiddenNames);

  /// `show SecondaryButton, Ico, PrimaryButton` becomes `show Button, Ico`: each
  /// name once, in the order the lint `combinators_ordering` asks for.
  void _list(List<SimpleIdentifier> names) {
    final gone = names.where((n) => _becomes(n.name, n.element)).toSet();
    if (gone.isEmpty) {
      for (final name in names) {
        name.accept(this);
      }
      return;
    }
    final now = {
      for (final n in names) gone.contains(n) ? _replacedBy[n.name]! : n.name,
    }.toList()..sort();
    final start = names.first.offset, end = names.last.end;
    // Keeps the line breaks of a list written over several lines.
    final between = names.length < 2
        ? ', '
        : content.substring(names[0].end, names[1].offset);
    out.types += gone.length;
    _put(start, end - start, now.join(between.trim() == ',' ? between : ', '));
  }

  /// Tests of a type that repeat an earlier one of the same chain once the
  /// names are replaced. They go, and nothing in them is looked at.
  final _repeats = <AstNode>{};

  /// Drops from [chain], the members of `w is PrimaryButton || w is TextBtn`,
  /// each that would test for `Button` once more. [test] gives the type a
  /// member tests for and the rest of the test, or null.
  void _dropRepeats(
    List<AstNode> chain,
    (NamedType, String)? Function(AstNode) test,
  ) {
    final seen = <String, bool>{};
    for (final (i, node) in chain.indexed) {
      final found = test(node);
      if (found == null) continue;
      final (type, rest) = found;
      final old = type.name.lexeme;
      final becomes = _becomes(old, type.element);
      final key = '${becomes ? _replacedBy[old] : type.toSource()} $rest';
      final earlier = seen[key];
      seen[key] = becomes || (earlier ?? false);
      // One that was written twice before stays.
      if (earlier == null || !becomes && !earlier) continue;
      final start = chain[i - 1].end;
      if (content.substring(start, node.offset).contains('/')) continue;
      _put(start, node.end - start, '');
      _repeats.add(node);
    }
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    final operator = node.operator.lexeme;
    final parent = node.parent;
    final inner =
        parent is BinaryExpression && parent.operator.lexeme == operator;
    if ((operator == '||' || operator == '&&') && !inner) {
      final chain = <AstNode>[node.rightOperand];
      var left = node.leftOperand;
      while (left is BinaryExpression && left.operator.lexeme == operator) {
        chain.insert(0, left.rightOperand);
        left = left.leftOperand;
      }
      chain.insert(0, left);
      _dropRepeats(
        chain,
        (e) => e is IsExpression && e.type is NamedType
            ? (
                e.type as NamedType,
                '${e.notOperator != null} ${e.expression.toSource()}',
              )
            : null,
      );
    }
    super.visitBinaryExpression(node);
  }

  @override
  void visitIsExpression(IsExpression node) {
    if (!_repeats.contains(node)) super.visitIsExpression(node);
  }

  @override
  void visitLogicalOrPattern(LogicalOrPattern node) {
    if (node.parent is! LogicalOrPattern) {
      final chain = <AstNode>[node.rightOperand];
      var left = node.leftOperand;
      while (left is LogicalOrPattern) {
        chain.insert(0, left.rightOperand);
        left = left.leftOperand;
      }
      chain.insert(0, left);
      _dropRepeats(
        chain,
        (p) => p is ObjectPattern
            ? (p.type, p.fields.map((f) => f.toSource()).join(', '))
            : null,
      );
    }
    super.visitLogicalOrPattern(node);
  }

  // ---- calls ---------------------------------------------------------------

  void _call(AstNode node, Token token, String old, ArgumentList list) {
    final name = _replacedBy[old]!;
    if (_taken(name)) {
      _note(node, 'replace `$old` with bb_ui\'s `$name`');
      return;
    }
    final args = _Args(list);
    final strange = args.named.keys
        .where((k) => k != 'key' && !_known[old]!.contains(k))
        .toList();
    if (strange.isNotEmpty) {
      _note(node, '`$name` has no `${strange.join('`, `')}` (was `$old`)');
      return;
    }
    out.calls++;
    final edit = _CallEdit(list);
    switch (old) {
      case 'PrimaryButton':
        _rename(token, 'Button.primary');
      case 'SecondaryButton' || 'OutlineButton':
        final danger = args['danger'];
        final value = danger?.argumentExpression;
        if (value == null || _isBool(value, false)) {
          _rename(token, 'Button.secondary');
          edit.drop(danger);
        } else if (_isBool(value, true)) {
          _rename(token, 'Button.danger');
          edit.drop(danger);
        } else {
          _rename(token, 'Button');
          _tone(danger!, value, 'danger', 'neutral');
        }
      case 'DialogButton':
        _dialog(node, token, args, edit);
      case 'TextBtn':
        _rename(token, 'Button.quiet');
        final label = args.positional.firstOrNull;
        if (label != null) _put(label.offset, 0, 'label: ');
      case 'IconBtn':
        _rename(token, 'Button.icon');
      case 'SettingsField':
        _rename(token, 'Field');
      case 'ObscuredField':
        _rename(token, 'Field');
        edit.add('obscured: true');
        if (args['placeholder'] == null) edit.add("placeholder: 'Passphrase'");
    }
    out.edits.addAll(edit.edits());
  }

  /// The button of a dialog: as wide as its slot, `filled` for the main one,
  /// and red when it was filled and had a `color`.
  void _dialog(AstNode node, Token token, _Args args, _CallEdit edit) {
    final filled = args['filled'], color = args['color'];
    final height = args['height'];
    final isFilled = filled?.argumentExpression;
    final red = color?.argumentExpression;
    final noRed = red == null || red is NullLiteral;
    if (isFilled == null || _isBool(isFilled, false)) {
      // The colour did nothing on a button without a fill.
      _rename(token, 'Button.secondary');
      edit
        ..drop(filled)
        ..drop(color);
    } else if (_isBool(isFilled, true) && noRed) {
      _rename(token, 'Button.primary');
      edit
        ..drop(filled)
        ..drop(color);
    } else if (_isBool(isFilled, true)) {
      edit.drop(filled);
      final chosen = red is ConditionalExpression ? red : null;
      final onlyThen = chosen?.elseExpression is NullLiteral;
      final onlyElse = chosen?.thenExpression is NullLiteral;
      if (onlyThen != onlyElse) {
        _rename(token, 'Button');
        _tone(
          color!,
          chosen!.condition,
          onlyThen ? 'danger' : 'accent',
          onlyThen ? 'accent' : 'danger',
        );
        edit
          ..add('fill: true')
          ..add('outline: false');
      } else {
        _rename(token, 'Button.destructive');
        edit.drop(color);
        if (red!.staticType?.nullabilitySuffix == NullabilitySuffix.question) {
          _note(node, 'without its `color` this was `Button.primary`');
        }
      }
    } else {
      _rename(token, 'Button');
      final when = _paren(isFilled);
      _rename(filled!.name, 'fill');
      edit
        ..drop(color)
        ..add('outline: !$when')
        ..add(
          'tone: $when ? ButtonTone.${noRed ? 'accent' : 'danger'} '
          ': ButtonTone.neutral',
        );
      if (!noRed) {
        _note(node, 'check `tone`: it was red only with a `color`');
      }
    }
    edit.add('expand: true');
    if (height == null) return;
    final value = height.argumentExpression;
    final size = _size(value);
    if (size == 'null') {
      edit.drop(height);
    } else if (size != null) {
      _put(height.offset, height.length, 'size: $size');
    } else {
      edit.drop(height);
      _note(
        node,
        'give `size:` the ControlSize nearest to `${value.toSource()}`',
      );
    }
  }

  /// The `ControlSize` for the height [value], as source; null when it cannot
  /// be told.
  String? _size(Expression value) {
    switch (value) {
      case NullLiteral():
        return 'null';
      case IntegerLiteral(:final value?):
        return 'ControlSize.${_nearestSize(value.toDouble())}';
      case DoubleLiteral(:final value):
        return 'ControlSize.${_nearestSize(value)}';
      case ConditionalExpression():
        final then = _size(value.thenExpression);
        final other = _size(value.elseExpression);
        if (then == null || other == null) return null;
        return '${value.condition.toSource()} ? $then : $other';
    }
    final source = value.toSource();
    if (!source.endsWith('.height') || !_endsInSize(value)) return null;
    return source.substring(0, source.length - '.height'.length);
  }

  /// Whether [value] reads the height of a `ControlSize`.
  bool _endsInSize(Expression value) {
    final target = switch (value) {
      PrefixedIdentifier(:final prefix) => prefix,
      PropertyAccess(:final realTarget) => realTarget,
      _ => null,
    };
    final type = target?.staticType;
    if (type is InterfaceType) return type.element.name == 'ControlSize';
    return target?.toSource().startsWith('ControlSize.') ?? false;
  }

  /// `old: x` becomes `tone: x ? ButtonTone.yes : ButtonTone.no`.
  void _tone(NamedArgument arg, Expression when, String yes, String no) => _put(
    arg.offset,
    arg.length,
    'tone: ${_paren(when)} ? ButtonTone.$yes : ButtonTone.$no',
  );

  String _paren(Expression e) =>
      e is ConditionalExpression || e is BinaryExpression || e is AsExpression
      ? '(${e.toSource()})'
      : e.toSource();

  bool _isBool(Expression e, bool value) =>
      e is BooleanLiteral && e.value == value;

  // ---- colours -------------------------------------------------------------

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    _member(node.prefix.staticType, node.identifier);
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    _member(node.realTarget.staticType, node.propertyName);
    super.visitPropertyAccess(node);
  }

  @override
  void visitObjectPattern(ObjectPattern node) {
    if (_repeats.contains(node)) return;
    if (node.type.name.lexeme == 'AppColors' && _colors(node.type.element)) {
      for (final field in node.fields) {
        final name = field.effectiveName;
        if (_renamed.containsKey(name) || _swapped.containsKey(name)) {
          _note(field, 'rename `$name` in this pattern by hand');
        }
      }
    }
    super.visitObjectPattern(node);
  }

  bool _colors(Element? element) {
    final path = element?.library?.uri.path;
    return path == null ||
        path.startsWith('bb_ui/') ||
        path.startsWith('bb_tokens/');
  }

  void _member(DartType? type, SimpleIdentifier property) {
    if (type is! InterfaceType) return;
    final owner = type.element.name;
    if (owner == 'AppColors' && _colors(type.element)) {
      _color(property.token);
    } else if (_replacedBy.containsKey(owner) &&
        _ours(type.element) &&
        _gone.contains(property.name)) {
      _note(
        property,
        '`${_replacedBy[owner]}` has no `${property.name}`; '
        'compare its `tone`, `fill` or `size`',
      );
    }
  }

  void _labels(ArgumentList list) {
    for (final a in list.arguments) {
      if (a is NamedArgument) _color(a.name);
    }
  }

  void _color(Token name) {
    final old = name.lexeme;
    if (accentNames.hasMatch(old)) out.accents.add(old);
    final to = switch (accents) {
      AccentNames.old => _swapped[old] ?? _renamed[old],
      _ => _renamed[old],
    };
    if (to == null) return;
    out.colors++;
    _rename(name, to);
  }
}

/// The arguments one call loses and gains.
class _CallEdit {
  _CallEdit(this.list);
  final ArgumentList list;
  final _dropped = <AstNode>{};
  final _added = <String>[];

  void drop(NamedArgument? argument) {
    if (argument != null) _dropped.add(argument);
  }

  void add(String argument) => _added.add(argument);

  /// One edit per run of dropped arguments, so that no two touch each other,
  /// and one for what is added after the last argument that stays.
  List<Edit> edits() {
    final args = list.arguments;
    final edits = <Edit>[];
    var last = -1;
    for (var i = 0; i < args.length; i++) {
      if (!_dropped.contains(args[i])) {
        last = i;
        continue;
      }
      var next = i;
      while (next < args.length && _dropped.contains(args[next])) {
        next++;
      }
      if (next < args.length) {
        final start = args[i].offset;
        edits.add(Edit(start, args[next].offset - start, ''));
      } else {
        // At the end the comma before the run goes, and one after it stays.
        final end = args[next - 1].endToken.next!;
        final start = i == 0
            ? list.leftParenthesis.end
            : args[i - 1].endToken.next!.offset;
        final until = i > 0 && end.lexeme == ','
            ? end.offset
            : list.rightParenthesis.offset;
        edits.add(Edit(start, until - start, ''));
      }
      i = next - 1;
    }
    if (_added.isNotEmpty) {
      final text = _added.join(', ');
      edits.add(
        last < 0
            ? Edit(list.leftParenthesis.end, 0, text)
            : Edit(args[last].end, 0, ', $text'),
      );
    }
    return edits;
  }
}

class _Args {
  _Args(ArgumentList list) {
    for (final a in list.arguments) {
      if (a is NamedArgument) {
        named[a.name.lexeme] = a;
      } else {
        positional.add(a);
      }
    }
  }
  final named = <String, NamedArgument>{};
  final positional = <AstNode>[];
  NamedArgument? operator [](String name) => named[name];
}

const _sizes = [
  ('xs', 24.0),
  ('sm', 28.0),
  ('md', 32.0),
  ('dense', 34.0),
  ('lg', 36.0),
  ('xl', 44.0),
  ('standard', 46.0),
  ('xxl', 48.0),
];

/// The step nearest to [height]; a tie takes the smaller, as the button did.
String _nearestSize(double height) {
  var best = _sizes.first;
  for (final s in _sizes) {
    if ((s.$2 - height).abs() < (best.$2 - height).abs()) best = s;
  }
  return best.$1;
}
