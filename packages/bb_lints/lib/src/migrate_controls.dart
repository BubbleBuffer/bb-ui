// The 0.37 step of `dart run bb_lints:migrate`: one name per control and one
// meaning per colour name. Calls to the deleted buttons and fields become
// `Button` and `Field`, argument by argument, and the renamed colours of
// `AppColors` follow. What cannot be decided here gets a TODO.

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import 'migrate.dart' show Edit;

const _guide = 'docs/migration-0.37.md in bb-ui';
const _marker = 'TODO(bb_ui 0.37)';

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
  /// Before 0.37: `accentInk` is ink on an accent fill.
  old,

  /// Since 0.37: `accentInk` is accent-coloured text.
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
    // `show PrimaryButton, SecondaryButton` would name `Button` twice.
    final list = node.parent;
    if (list is ShowCombinator || list is HideCombinator) {
      final names = switch (list) {
        ShowCombinator(:final shownNames) => shownNames,
        HideCombinator(:final hiddenNames) => hiddenNames,
        _ => const <SimpleIdentifier>[],
      };
      final index = names.indexOf(node as SimpleIdentifier);
      final earlier = names
          .take(index)
          .any((n) => (_replacedBy[n.name] ?? n.name) == name);
      final written = names.any((n) => n.name == name);
      if (earlier || written) {
        final next = index + 1 < names.length ? names[index + 1] : null;
        if (index > 0) {
          final start = names[index - 1].end;
          _put(start, node.end - start, '');
        } else if (next != null) {
          _put(node.offset, next.offset - node.offset, '');
        }
        return;
      }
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
    switch (old) {
      case 'PrimaryButton':
        _rename(token, 'Button.primary');
      case 'SecondaryButton' || 'OutlineButton':
        final danger = args['danger'];
        final value = danger?.argumentExpression;
        if (value == null || _isBool(value, false)) {
          _rename(token, 'Button.secondary');
          if (danger != null) _drop(list, danger);
        } else if (_isBool(value, true)) {
          _rename(token, 'Button.danger');
          _drop(list, danger!);
        } else {
          _rename(token, 'Button');
          _swap(danger!, 'tone', value, 'danger', 'neutral');
        }
      case 'DialogButton':
        _dialog(node, token, list, args);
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
        _add(list, [
          'obscured: true',
          if (args['placeholder'] == null) "placeholder: 'Passphrase'",
        ]);
    }
  }

  /// The button of a dialog: as wide as its slot, `filled` for the main one,
  /// and red when it was filled and had a `color`.
  void _dialog(AstNode node, Token token, ArgumentList list, _Args args) {
    final filled = args['filled'], color = args['color'];
    final height = args['height'];
    final isFilled = filled?.argumentExpression;
    final red = color?.argumentExpression;
    final noRed = red == null || red is NullLiteral;
    if (isFilled == null || _isBool(isFilled, false)) {
      // The colour did nothing on a button without a fill.
      _rename(token, 'Button.secondary');
      if (filled != null) _drop(list, filled);
      if (color != null) _drop(list, color);
    } else if (_isBool(isFilled, true) && noRed) {
      _rename(token, 'Button.primary');
      _drop(list, filled!);
      if (color != null) _drop(list, color);
    } else if (_isBool(isFilled, true)) {
      final chosen = red is ConditionalExpression ? red : null;
      final onlyThen = chosen?.elseExpression is NullLiteral;
      final onlyElse = chosen?.thenExpression is NullLiteral;
      if (onlyThen != onlyElse) {
        _rename(token, 'Button');
        _drop(list, filled!);
        _swap(
          color!,
          'tone',
          chosen!.condition,
          onlyThen ? 'danger' : 'accent',
          onlyThen ? 'accent' : 'danger',
        );
        _add(list, ['fill: true', 'outline: false']);
      } else {
        _rename(token, 'Button.destructive');
        _drop(list, filled!);
        _drop(list, color!);
        if (red!.staticType?.nullabilitySuffix.name == 'question') {
          _note(node, 'without its `color` this was `Button.primary`');
        }
      }
    } else {
      _rename(token, 'Button');
      final when = _paren(isFilled);
      _put(filled!.name.offset, filled.name.length, 'fill');
      if (color != null) _drop(list, color);
      _add(list, [
        'outline: !$when',
        'tone: $when ? ButtonTone.${noRed ? 'accent' : 'danger'} '
            ': ButtonTone.neutral',
      ]);
      if (red != null && red is! NullLiteral) {
        _note(node, 'check `tone`: it was red only with a `color`');
      }
    }
    _add(list, ['expand: true']);
    if (height != null) _height(list, height);
  }

  void _height(ArgumentList list, NamedArgument height) {
    final value = height.argumentExpression;
    final source = value.toSource();
    final number = switch (value) {
      IntegerLiteral(:final value?) => value.toDouble(),
      DoubleLiteral(:final value) => value,
      _ => null,
    };
    String? size;
    if (number != null) {
      size = 'ControlSize.${_nearestSize(number)}';
    } else if (source.endsWith('.height') &&
        _endsInSize(value) &&
        value is! ConditionalExpression) {
      size = source.substring(0, source.length - '.height'.length);
    }
    if (value is NullLiteral) {
      _drop(list, height);
    } else if (size != null) {
      _put(height.offset, height.length, 'size: $size');
    } else {
      _drop(list, height);
      _note(height, 'give `size:` the ControlSize nearest to `$source`');
    }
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
  void _swap(
    NamedArgument arg,
    String name,
    Expression condition,
    String yes,
    String no,
  ) => _put(
    arg.offset,
    arg.length,
    '$name: ${_paren(condition)} ? ButtonTone.$yes : ButtonTone.$no',
  );

  String _paren(Expression e) =>
      e is ConditionalExpression || e is BinaryExpression || e is AsExpression
      ? '(${e.toSource()})'
      : e.toSource();

  /// Takes [arg] out of [list] with its comma.
  void _drop(ArgumentList list, NamedArgument arg) {
    final args = list.arguments;
    final index = args.indexOf(arg);
    final comma = arg.endToken.next!;
    if (index + 1 < args.length) {
      _put(arg.offset, args[index + 1].offset - arg.offset, '');
    } else {
      final start = index == 0
          ? list.leftParenthesis.end
          : args[index - 1].endToken.next!.offset;
      // The comma before it stays when there was one after it, too.
      final end = comma.lexeme == ',' ? comma.offset : arg.end;
      _put(start, end - start, '');
    }
  }

  void _add(ArgumentList list, List<String> added) {
    if (added.isEmpty) return;
    final open = list.arguments.isEmpty;
    final text = added.join(', ');
    _put(list.leftParenthesis.end, 0, open ? text : '$text, ');
  }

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
