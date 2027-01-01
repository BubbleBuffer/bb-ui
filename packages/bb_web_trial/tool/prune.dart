// Copies only what a page can reach of the packages it uses, so that a
// compiler never sees the parts of Flutter the stand-in does not have.
//
// Reachability is by name, over whole top-level declarations: a declaration is
// kept when a kept one writes its name. That keeps too much rather than too
// little. A class that has a web part loses the members the part replaces; a
// part's type is the one its file imports, not any class of that name.
//
// What is removed may cause a compile error, never a different result: an enum
// keeps all its constants, so `index` and `values` stay, and a class keeps what
// the types it extends or implements ask of it, and each `@override` of a
// member the stand-in declares, which it may call without any code here writing
// its name. An override of what only Flutter has, such as of a render object,
// goes by its name like any member.
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';

/// Members the stand-in calls, so no kit code writes their names.
const _framework = {
  'build',
  'createState',
  'initState',
  'didChangeDependencies',
  'didUpdateWidget',
  'deactivate',
  'activate',
  'dispose',
  'updateShouldNotify',
  'hashCode',
  'toString',
  'noSuchMethod',
  'paint',
  'shouldRepaint',
  'createElement',
  'getClip',
  'shouldReclip',
  'call',
  'padding',
  'dimensions',
};

/// Members of a class with a web part that only Flutter would run.
const _emptied = {'build', 'createState'};
const _removed = {
  'createRenderObject',
  'updateRenderObject',
  'didUnmountRenderObject',
  'createElement',
  'createBoxPainter',
  'lerpFrom',
  'lerpTo',
  'getClipPath',
  'scale',
};

class WebPart {
  WebPart(this.file, this.function, this.type);
  final SourceFile file;
  final String function, type;
}

/// An inherited widget an island may read from above it: `webEncodeType` puts
/// it into words and `webDecodeType` builds it from them.
class WebScope {
  WebScope(this.file, this.type);
  final SourceFile file;
  final String type;
}

/// A method, constructor or field of a class, kept apart from the class.
class Member {
  Member(this.node, this.name, this.tokens, this.always);
  final AstNode node;
  final String name;
  final Words tokens;
  final bool always;
  bool kept = false;
  late String owner;
  String why = 'framework';
}

class Decl {
  Decl(this.file, this.node, this.names, this.tokens);
  final parts = <Member>[];
  final SourceFile file;
  final CompilationUnitMember node;
  final List<String> names;
  final Words tokens;
  bool kept = false;

  /// The name that brought it in, and whose code wrote it.
  String why = 'root';
}

class SourceFile {
  SourceFile(this.package, this.path, this.source);

  /// The package and the path below its lib folder.
  final String package, path;
  String source;
  late CompilationUnit unit;
  final decls = <Decl>[];
  bool kept = false;
  String get uri => 'package:$package/$path';
}

String _norm(String path) => path.replaceAll('\\', '/');

List<Token> _tokens(AstNode node) {
  final out = <Token>[];
  Token? t = node.beginToken;
  // The doc comment is the begin token of a documented node.
  while (t != null && t.offset < node.offset) {
    t = t.next;
  }
  if (node is AnnotatedNode) t = node.firstTokenAfterCommentAndMetadata;
  while (t != null && t.offset < node.end) {
    out.add(t);
    t = t.next;
  }
  return out;
}

List<String> _namesOf(CompilationUnitMember node) {
  if (node is FunctionDeclaration) return [node.name.lexeme];
  if (node is TopLevelVariableDeclaration) {
    return [for (final v in node.variables.variables) v.name.lexeme];
  }
  final words = [for (final t in _tokens(node)) t.lexeme];
  for (var i = 0; i < words.length; i++) {
    final w = words[i];
    if (w == 'class' && i > 0 && words[i - 1] == 'mixin' || w == 'class') {
      return [words[i + 1]];
    }
    if (w == 'mixin' && words[i + 1] != 'class') return [words[i + 1]];
    if (w == 'enum') return [words[i + 1]];
    if (w == 'typedef') {
      final eq = words.indexOf('=');
      final open = words.indexOf('<');
      if (eq > 0)
        return [open > 0 && open < eq ? words[open - 1] : words[eq - 1]];
      return [words[words.indexOf('(') - 1]];
    }
    if (w == 'extension') {
      var next = words[i + 1];
      if (next == 'type')
        next = words[i + 2] == 'const' ? words[i + 3] : words[i + 2];
      return [if (next != 'on' && next != '<') next];
    }
  }
  throw StateError('unnamed declaration: ${words.take(8).join(' ')}');
}

class _Members extends RecursiveAstVisitor<void> {
  final all = <ClassMember>[];
  @override
  void visitMethodDeclaration(MethodDeclaration node) => all.add(node);
  @override
  void visitFieldDeclaration(FieldDeclaration node) => all.add(node);
  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) =>
      all.add(node);

  List<MethodDeclaration> get methods =>
      all.whereType<MethodDeclaration>().toList();
}

/// What a declared type says of its supertypes, and what it asks of them.
class _Type {
  final extended = <String>[], implemented = <String>[];
  final abstract = <String>{}, all = <String>{};
}

/// The classes and mixins of [unit], added to [into] by name.
void _types(CompilationUnit unit, Map<String, _Type> into) {
  for (final node in unit.declarations) {
    if (node is FunctionDeclaration || node is TopLevelVariableDeclaration)
      continue;
    final names = _namesOf(node);
    if (names.isEmpty) continue;
    final type = into.putIfAbsent(names.first, _Type.new);
    // The header: what follows extends, with, on or implements.
    var depth = 0;
    List<String>? list;
    for (final t in _tokens(node)) {
      final w = t.lexeme;
      if (w == '{' && depth == 0) break;
      if (w.startsWith('<')) depth += w.length;
      if (w.startsWith('>')) depth -= w.length;
      if (depth != 0) continue;
      if (w == 'extends' || w == 'with') {
        list = type.extended;
      } else if (w == 'implements') {
        list = type.implemented;
      } else if (list != null && t.isIdentifier && t.next?.lexeme != '.') {
        list.add(w);
      }
    }
    final members = _Members();
    node.visitChildren(members);
    for (final m in members.all) {
      if (m is MethodDeclaration && !m.isStatic) {
        type.all.add(m.name.lexeme);
        if (!m.isComplete) type.abstract.add(m.name.lexeme);
      } else if (m is FieldDeclaration && !m.isStatic) {
        type.all.addAll([for (final v in m.fields.variables) v.name.lexeme]);
      }
    }
  }
}

/// The members [name] must have for its supertypes: the abstract ones of what
/// it extends, and all of what it implements.
Set<String> _required(String name, Map<String, _Type> types) {
  final out = <String>{};
  final seen = <String>{};
  void visit(String type, bool whole) {
    if (type == 'Comparable') out.add('compareTo');
    final t = types[type];
    if (t == null || !seen.add('$type $whole')) return;
    out.addAll(whole ? t.all : t.abstract);
    for (final s in t.extended) {
      visit(s, whole);
    }
    for (final s in t.implemented) {
      visit(s, true);
    }
  }

  final own = types[name];
  for (final s in own?.extended ?? const <String>[]) {
    visit(s, false);
  }
  for (final s in own?.implemented ?? const <String>[]) {
    visit(s, true);
  }
  return out;
}

/// The names some code writes: [bare] may name a top-level declaration (not
/// after a dot, not a label, not something the code declares itself), [any]
/// may also name a member.
class Words {
  final bare = <String>{};
  final any = <String>{};
}

/// The import prefixes of the file being read: what follows one is top-level.
var _prefixes = <String>{};

/// The names declared inside: parameters and local variables.
class _Declared extends GeneralizingAstVisitor<void> {
  final names = <String>{};
  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    names.add(node.name.lexeme);
    super.visitVariableDeclaration(node);
  }

  @override
  void visitFormalParameter(FormalParameter node) {
    final name = node.name?.lexeme;
    if (name != null) names.add(name);
    super.visitFormalParameter(node);
  }
}

/// A private name means nothing outside its library [at].
String _scoped(String name, String at) =>
    name.startsWith('_') ? '$name@$at' : name;

Words _words(Iterable<Token> tokens, Set<String> own, String at) {
  final words = Words();
  for (final t in tokens) {
    if (t.isIdentifier || t.isKeywordOrIdentifier) {
      final before = t.previous?.lexeme;
      if (t.next?.lexeme == ':' && (before == '(' || before == ',')) continue;
      final name = _scoped(t.lexeme, at);
      words.any.add(name);
      final dotted = before == '.' || before == '?.' || before == '..';
      var prefixed = false;
      if (before == '.') {
        final on = t.previous!.previous;
        if (on != null && on.isIdentifier)
          prefixed = _prefixes.contains(on.lexeme);
      }
      if (prefixed || !dotted && !own.contains(t.lexeme)) words.bare.add(name);
    } else if (t.type == TokenType.STRING) {
      // A string's `$name` and `${a.name}` are tokens of their own.
      for (final m in RegExp(
        r'\$\{?([A-Za-z_][A-Za-z0-9_]*)',
      ).allMatches(t.lexeme)) {
        words.any.add(_scoped(m[1]!, at));
        if (!own.contains(m[1])) words.bare.add(_scoped(m[1]!, at));
      }
    }
  }
  return words;
}

Set<String> _declared(AstNode node) {
  final declared = _Declared();
  node.accept(declared);
  return declared.names;
}

/// A member of a class. One marked `@override` of a member the stand-in
/// declares, one of [called], may be called with nothing writing its name, so
/// it stays with its class.
Member _member(
  ClassMember node,
  Set<String> fields,
  String at,
  Set<String> called,
) {
  final tokens = _words(_tokens(node), {...fields, ..._declared(node)}, at);
  if (node is MethodDeclaration) {
    final name = node.name.lexeme;
    final over =
        called.contains(name) &&
        node.metadata.any((a) => a.name.name == 'override');
    return Member(
      node,
      _scoped(name, at),
      tokens,
      node.isOperator || over || _framework.contains(name),
    );
  }
  if (node is ConstructorDeclaration) {
    return Member(
      node,
      _scoped(node.name?.lexeme ?? '', at),
      tokens,
      node.name == null,
    );
  }
  final field = node as FieldDeclaration;
  // Several declared together go by any of their names, so are all kept.
  final variables = field.fields.variables;
  return Member(
    node,
    _scoped(variables.first.name.lexeme, at),
    tokens,
    !field.isStatic || variables.length > 1,
  );
}

void _parse(SourceFile f) {
  f.unit = parseString(content: f.source, path: f.path).unit;
}

/// The type a `State` class is for, or null if [node] is none.
String? _stateOf(CompilationUnitMember node) {
  final words = [
    for (final t in _tokens(node).takeWhile((t) => t.lexeme != '{')) t.lexeme,
  ];
  final at = words.indexOf('extends');
  return at >= 0 &&
          words.length > at + 3 &&
          words[at + 1] == 'State' &&
          words[at + 2] == '<'
      ? words[at + 3]
      : null;
}

/// A type by the file that declares it.
typedef _Named = (String file, String name);

/// The files that are one library with [f]: the one with the directives first.
List<SourceFile> _library(SourceFile f, Map<String, SourceFile> files) {
  var head = f;
  if (f.unit.directives.any((d) => d is PartOfDirective)) {
    head = files.values.firstWhere(
      (o) => o.unit.directives.whereType<PartDirective>().any(
        (p) => _target(o, p.uri.stringValue!, files) == f,
      ),
      orElse: () => f,
    );
  }
  return [
    head,
    for (final p in head.unit.directives.whereType<PartDirective>())
      ?_target(head, p.uri.stringValue!, files),
  ];
}

SourceFile? _target(
  SourceFile from,
  String uri,
  Map<String, SourceFile> files,
) {
  if (uri.startsWith('dart:')) return null;
  return files[uri.startsWith('package:')
      ? uri
      : Uri.parse(from.uri).resolve(uri).toString()];
}

bool _shows(NamespaceDirective directive, String name) =>
    directive.combinators.every(
      (c) => c is ShowCombinator
          ? c.shownNames.any((n) => n.name == name)
          : !(c as HideCombinator).hiddenNames.any((n) => n.name == name),
    );

/// The file that declares the type [name] as [from] sees it; null for one that
/// is not of these packages, such as a Flutter type.
SourceFile? _declaring(
  SourceFile from,
  String name,
  Map<String, SourceFile> files,
) {
  final seen = <SourceFile>{};
  SourceFile? search(SourceFile f, {required bool imported}) {
    final library = _library(f, files);
    if (!seen.add(library.first)) return null;
    for (final file in library) {
      for (final node in file.unit.declarations) {
        if (node is FunctionDeclaration || node is TopLevelVariableDeclaration)
          continue;
        if (_namesOf(node).contains(name)) return file;
      }
    }
    // What a library sees is what it imports; what it passes on, what it exports.
    for (final directive
        in library.first.unit.directives.whereType<NamespaceDirective>()) {
      if (directive is ImportDirective != imported || !_shows(directive, name))
        continue;
      final to = _target(library.first, directive.uri.stringValue!, files);
      final found = to == null ? null : search(to, imported: false);
      if (found != null) return found;
    }
    return null;
  }

  return search(from, imported: true);
}

/// Whether [name], as [from] sees it, is one of the [types].
bool _covered(
  String? name,
  SourceFile from,
  Set<_Named> types,
  Map<String, SourceFile> files,
) => name != null && types.contains((_declaring(from, name, files)?.uri, name));

/// Replaces what a web part stands in for, by the types it covers. The state of
/// a covered widget is never made, so its framework methods go too.
void _strip(SourceFile f, Set<_Named> types, Map<String, SourceFile> files) {
  final edits = <(int, int, String)>[];
  for (final node in f.unit.declarations) {
    if (node is FunctionDeclaration || node is TopLevelVariableDeclaration)
      continue;
    final names = _namesOf(node);
    if (names.isEmpty) continue;
    final state = _covered(_stateOf(node), f, types, files);
    if (!state && !types.contains((f.uri, names.first))) continue;
    final members = _Members();
    node.visitChildren(members);
    for (final m in members.methods) {
      final name = m.name.lexeme;
      if (_emptied.contains(name) || state && _framework.contains(name)) {
        edits.add((
          m.body.offset,
          m.body.end,
          "=> throw UnsupportedError('${names.first} has a web part');",
        ));
      } else if (_removed.contains(name)) {
        edits.add((m.offset, m.end, ''));
      }
    }
  }
  edits.sort((a, b) => b.$1 - a.$1);
  for (final (from, to, text) in edits) {
    f.source = f.source.replaceRange(from, to, text);
  }
  if (edits.isNotEmpty) _parse(f);
}

/// Gives the members of [f] that have a function of their own, `web$T$m`, to it.
/// A function with one parameter more than the member is given `this` first.
/// A top-level function is given to `web$$m` in the web file beside it.
void _redirect(
  SourceFile f,
  Map<(String, String, String), (SourceFile, int)> own,
) {
  final edits = <(int, int, String)>[];
  final imports = <String>{};
  for (final node in f.unit.declarations) {
    if (node is FunctionDeclaration) {
      final part = own[('', '', node.name.lexeme)];
      if (part == null ||
          part.$1.uri != f.uri.replaceFirst(RegExp(r'\.dart$'), '.web.dart'))
        continue;
      final body = node.functionExpression.body;
      final args = [
        for (final p
            in node.functionExpression.parameters?.parameters ??
                const <FormalParameter>[])
          p.name!.lexeme,
      ];
      edits.add((
        body.offset,
        body.end,
        '=> web\$\$${node.name.lexeme}(${args.join(', ')});',
      ));
      imports.add("import '${part.$1.uri}';\n");
      continue;
    }
    if (node is TopLevelVariableDeclaration) continue;
    final names = _namesOf(node);
    if (names.isEmpty) continue;
    final members = _Members();
    node.visitChildren(members);
    for (final m in members.methods) {
      final part = own[(f.uri, names.first, m.name.lexeme)];
      if (part == null) continue;
      final args = [
        for (final p in m.parameters?.parameters ?? const <FormalParameter>[])
          p.name!.lexeme,
      ];
      final (file, count) = part;
      if (count == args.length + 1) args.insert(0, 'this');
      edits.add((
        m.body.offset,
        m.body.end,
        '=> web\$${names.first}\$${m.name.lexeme}(${args.join(', ')});',
      ));
      imports.add("import '${file.uri}';\n");
    }
  }
  if (edits.isEmpty) return;
  edits.sort((a, b) => b.$1 - a.$1);
  for (final (from, to, text) in edits) {
    f.source = f.source.replaceRange(from, to, text);
  }
  _parse(f);
  final at =
      f.unit.directives.whereType<UriBasedDirective>().firstOrNull?.offset ?? 0;
  f.source = f.source.replaceRange(at, at, imports.join());
  _parse(f);
}

class Pruned {
  Pruned(this.files, this.parts, this.scopes);
  final List<WebScope> scopes;
  final List<SourceFile> files;
  final List<WebPart> parts;
}

/// The sources of the [packages] (name to lib folder), by their uri.
Map<String, SourceFile> loadSources(Map<String, String> packages) {
  final files = <String, SourceFile>{};
  for (final MapEntry(key: package, value: lib) in packages.entries) {
    final base = _norm(Directory(lib).absolute.path);
    for (final entity in Directory(lib).listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = _norm(entity.absolute.path).substring(base.length + 1);
      final f = SourceFile(package, path, entity.readAsStringSync());
      _parse(f);
      files[f.uri] = f;
    }
  }

  return files;
}

/// The registry of web parts: every `Widget webName(BuildContext context, Type
/// subject, ...)` of a `*.web.dart` file, and the scopes an island can read.
(List<WebPart>, List<WebScope>) webRegistry(Map<String, SourceFile> files) {
  // The web parts: `Widget webName(BuildContext context, Type subject, ...)`.
  final parts = <WebPart>[];
  final scopes = <WebScope>[];
  for (final f in files.values) {
    if (!f.path.endsWith('.web.dart')) continue;
    for (final node in f.unit.declarations) {
      if (node is! FunctionDeclaration || !node.name.lexeme.startsWith('web'))
        continue;
      if (node.name.lexeme.startsWith('webEncode')) {
        scopes.add(WebScope(f, node.name.lexeme.substring('webEncode'.length)));
      }
      final words = [for (final t in _tokens(node)) t.lexeme];
      final open = words.indexOf('(', words.indexOf(node.name.lexeme));
      if (open < 0 || words[open + 1] != 'BuildContext') continue;
      parts.add(
        WebPart(f, node.name.lexeme, words[words.indexOf(',', open) + 1]),
      );
    }
  }

  return (parts, scopes);
}

/// Prunes the [packages] (name to lib folder) into [out]. Everything in
/// [roots] (package:name/path) is kept; `*.web.dart` files are the web parts.
/// [standIn] is the lib folder of what stands in for Flutter: its types ask
/// for members too.
Pruned prune({
  required Map<String, String> packages,
  required Set<String> roots,
  required String out,
  String? standIn,
}) {
  final types = <String, _Type>{};
  if (standIn != null) {
    for (final entity in Directory(standIn).listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart'))
        _types(parseString(content: entity.readAsStringSync()).unit, types);
    }
  }
  final declared = {for (final type in types.values) ...type.all};
  final files = loadSources(packages);

  final (parts, scopes) = webRegistry(files);

  // Found before anything is rewritten: a part's type is the one its file sees.
  final covered = <_Named>{
    for (final p in parts)
      if (_declaring(p.file, p.type, files) case final file?)
        (file.uri, p.type),
  };
  final own = <(String, String, String), (SourceFile, int)>{};
  for (final f in files.values) {
    if (!f.path.endsWith('.web.dart')) continue;
    for (final node in f.unit.declarations.whereType<FunctionDeclaration>()) {
      final words = node.name.lexeme.split(r'$');
      if (words.length != 3 || words.first != 'web') continue;
      // `web$$m` is for a function of the file beside this one.
      final type = words[1].isEmpty ? '' : _declaring(f, words[1], files)?.uri;
      if (type == null) continue;
      own[(type, words[1], words[2])] = (
        f,
        node.functionExpression.parameters!.parameters.length,
      );
    }
  }
  final byName = <String, List<Decl>>{};
  final extensions = <Decl>[];
  for (final f in files.values) {
    _strip(f, covered, files);
    _redirect(f, own);
    _types(f.unit, types);
    _prefixes = {
      for (final i in f.unit.directives.whereType<ImportDirective>())
        ?i.prefix?.name,
    };
    for (final node in f.unit.declarations) {
      final names = _namesOf(node);
      final Decl d;
      if (node is FunctionDeclaration || node is TopLevelVariableDeclaration) {
        d = Decl(f, node, names, _words(_tokens(node), _declared(node), f.uri));
      } else {
        final members = _Members();
        node.visitChildren(members);
        // Within the class its own names hide what is outside it.
        final own = {
          for (final m in members.all.whereType<FieldDeclaration>())
            for (final v in m.fields.variables) v.name.lexeme,
          for (final m in members.methods) m.name.lexeme,
        };
        d = Decl(
          f,
          node,
          names,
          _words(
            _tokens(node).where(
              (t) => !members.all.any(
                (m) => t.offset >= m.offset && t.offset < m.end,
              ),
            ),
            own,
            f.uri,
          ),
        );
        // The state of a covered widget is never made.
        final called = _covered(_stateOf(node), f, covered, files)
            ? const <String>{}
            : declared;
        d.parts.addAll([
          for (final m in members.all) _member(m, own, f.uri, called),
        ]);
      }
      f.decls.add(d);
      for (final name in names) {
        byName.putIfAbsent(_scoped(name, f.uri), () => []).add(d);
      }
      if (node is ExtensionDeclaration) extensions.add(d);
    }
  }

  final queue = <(Words, String)>[];
  final seen = <String>{};
  final seenBare = <String>{};
  // Members of kept classes whose names nothing has written yet.
  final waiting = <String, List<Member>>{};
  void take(Member m, [String? why]) {
    if (m.kept) return;
    m.kept = true;
    if (why != null) m.why = why;
    queue.add((m.tokens, m.owner));
  }

  void keep(Decl d, [String why = 'root']) {
    if (d.kept) return;
    d.kept = true;
    d.why = why;
    queue.add((d.tokens, d.names.join(',')));
    final required = d.names.isEmpty
        ? const <String>{}
        : _required(d.names.first, types);
    for (final m in d.parts) {
      m.owner = '${d.names.join(',')}.${m.name}';
      if (m.always ||
          required.contains(m.name.split('@').first) ||
          seen.contains(m.name)) {
        take(m);
      } else {
        waiting.putIfAbsent(m.name, () => []).add(m);
      }
    }
  }

  for (final root in roots) {
    final f = files[root];
    if (f == null) throw StateError('no such root: $root');
    f.decls.forEach((d) => keep(d));
  }
  final used = <WebPart>{};
  final usedScopes = <WebScope>{};
  while (true) {
    while (queue.isNotEmpty) {
      final (tokens, owner) = queue.removeLast();
      for (final name in tokens.bare) {
        if (!seenBare.add(name)) continue;
        byName[name]?.forEach((other) {
          // A part is kept for its type, not for its own name.
          if (!(other.file.path.endsWith('.web.dart') &&
              name.startsWith('web') &&
              !name.contains(r'$'))) {
            keep(other, '$name <- $owner');
          }
        });
      }
      for (final name in tokens.any) {
        if (!seen.add(name)) continue;
        for (final e in extensions) {
          if (e.parts.any((m) => m.name == name)) keep(e, '$name <- $owner');
        }
        waiting.remove(name)?.forEach((m) => take(m, '$name <- $owner'));
      }
    }
    for (final part in parts) {
      if (used.contains(part) || !seenBare.contains(part.type)) continue;
      used.add(part);
      byName[_scoped(part.function, part.file.uri)]!.forEach(
        (d) => keep(d, 'part for ${part.type}'),
      );
    }
    for (final scope in scopes) {
      if (usedScopes.contains(scope) || !seenBare.contains(scope.type))
        continue;
      usedScopes.add(scope);
      for (final function in ['webEncode', 'webDecode']) {
        byName['$function${scope.type}']!.forEach(
          (d) => keep(d, 'words for ${scope.type}'),
        );
      }
    }
    if (queue.isEmpty) break;
  }

  for (final f in files.values) {
    f.kept = f.decls.any((d) => d.kept);
  }
  SourceFile? target(SourceFile from, String uri) => _target(from, uri, files);

  for (final f in files.values) {
    if (f.unit.directives.whereType<PartDirective>().any(
      (p) => target(f, p.uri.stringValue!)?.kept ?? false,
    )) {
      f.kept = true;
    }
  }

  // A file that only passes on others is kept if any of them is.
  for (var changed = true; changed;) {
    changed = false;
    for (final f in files.values) {
      if (f.kept) continue;
      final passes = f.unit.directives.whereType<ExportDirective>().any(
        (e) => target(f, e.uri.stringValue!)?.kept ?? false,
      );
      if (passes) {
        f.kept = true;
        changed = true;
      }
    }
  }

  final kept = [
    for (final f in files.values)
      if (f.kept) f,
  ];
  for (final f in kept) {
    final edits = <(int, int, String)>[];
    for (final directive in f.unit.directives) {
      if (directive is! UriBasedDirective) continue;
      final uri = directive.uri.stringValue!;
      if (uri == 'dart:ui') {
        edits.add((
          directive.uri.offset,
          directive.uri.end,
          "'package:flutter/ui.dart'",
        ));
        continue;
      }
      final to = target(f, uri);
      if (to != null && !to.kept)
        edits.add((directive.offset, directive.end, ''));
    }
    for (final d in f.decls) {
      if (!d.kept) {
        edits.add((d.node.offset, d.node.end, ''));
      } else {
        for (final m in d.parts) {
          if (!m.kept) edits.add((m.node.offset, m.node.end, ''));
        }
      }
    }
    edits.sort((a, b) => b.$1 - a.$1);
    var source = f.source;
    for (final (from, to, text) in edits) {
      source = source.replaceRange(from, to, text);
    }
    File('$out/${f.package}/${f.path}')
      ..createSync(recursive: true)
      ..writeAsStringSync(source.replaceAll(RegExp(r'\n{3,}'), '\n\n'));
  }
  return Pruned(kept, used.toList(), usedScopes.toList());
}
