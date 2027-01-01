// Every web part against the Flutter type it stands for, by the resolved code:
//
//   dart run tool/contract.dart
//
// Each public constructor parameter, field, getter and method of the type must
// be read by the part's web file, or replaced there (`web$Type$member`), or
// refused: read only to throw an UnsupportedError that names the type. What is
// left out on purpose is listed in the web file, below the reason:
//
//   // A drag on the web is never cancelled.
//   // Not on the web, BbSlider: onChangeCancel
//
// It fails when a member is none of these, when a listed name is stale, and
// when a part has no parity scenario. The parts are the registry the build
// uses.
import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import 'packages.dart';
import 'prune.dart';

class Contract {
  /// One line for each part.
  final parts = <String>[];
  final failures = <String>[];
}

Future<void> main() async {
  final repo = File.fromUri(Platform.script).parent.parent.parent.parent.path;
  final result = await contract(
    packages: kitPackages(repo),
    repo: repo,
    scenarios: '$repo/parity/scenarios',
  );
  result.parts.forEach(stdout.writeln);
  result.failures.forEach(stdout.writeln);
  stdout.writeln(
    '${result.parts.length} parts; ${result.failures.isEmpty ? 'ok' : '${result.failures.length} failures'}',
  );
  exitCode = result.failures.isEmpty ? 0 : 1;
}

/// Checks the web parts of [packages] (name to lib folder) against the stand-in
/// of [repo]; without [scenarios] no part needs one.
Future<Contract> contract({
  required Map<String, String> packages,
  required String repo,
  String? scenarios,
}) async {
  final temp = Directory.systemTemp.createTempSync('contract');
  try {
    // A copy, so that the packages resolve as the build compiles them.
    final root = temp.resolveSymbolicLinksSync();
    final sources = loadSources(packages);
    for (final source in sources.values) {
      File('$root/${source.package}/${source.path}')
        ..createSync(recursive: true)
        ..writeAsStringSync(source.source);
    }
    writePackages(root, repo, packages.keys);
    final check = _Check(
      AnalysisContextCollection(includedPaths: [Directory(root).absolute.path]),
      Directory(root).absolute.path,
      packages,
    );
    return await check.run(webRegistry(sources).$1, sources, scenarios);
  } finally {
    temp.deleteSync(recursive: true);
  }
}

class _Check {
  _Check(this.collection, this.root, this.packages);
  final AnalysisContextCollection collection;
  final String root;
  final Map<String, String> packages;
  final result = Contract();
  final _units = <String, ResolvedUnitResult>{};

  Future<ResolvedUnitResult> _unit(String path) async {
    final file = path.replaceAll('/', Platform.pathSeparator);
    return _units[file] ??=
        await collection.contextFor(file).currentSession.getResolvedUnit(file)
            as ResolvedUnitResult;
  }

  Future<Contract> run(
    List<WebPart> parts,
    Map<String, SourceFile> sources,
    String? scenarios,
  ) async {
    parts.sort((a, b) => a.type.compareTo(b.type));
    for (final part in parts) {
      await _part(part);
      if (scenarios != null) _scenario(part.type, scenarios);
    }
    return result;
  }

  void _scenario(String type, String folder) {
    bool uses(Object? node) => switch (node) {
      Map<String, Object?>() => node.containsKey(type) || node.values.any(uses),
      List<Object?>() => node.any(uses),
      _ => false,
    };
    final file = File('$folder/$type.json');
    if (!file.existsSync()) {
      result.failures.add(
        '$type: no scenario; add parity/scenarios/$type.json',
      );
    } else if (!uses(
      (jsonDecode(file.readAsStringSync()) as Map<String, Object?>)['cases'],
    )) {
      result.failures.add(
        '$type: no case of parity/scenarios/$type.json builds a $type',
      );
    }
  }

  Future<void> _part(WebPart part) async {
    final unit = await _unit('$root/${part.file.package}/${part.file.path}');
    final where = 'packages/${part.file.package}/lib/${part.file.path}';
    for (final error in unit.diagnostics) {
      if (error.severity.name == 'ERROR') {
        result.failures.add(
          '${part.type}: $where:${unit.lineInfo.getLocation(error.offset).lineNumber}: ${error.message}',
        );
      }
    }
    final function = unit.unit.declarations
        .whereType<FunctionDeclaration>()
        .firstWhere((f) => f.name.lexeme == part.function);
    final subject = function.declaredFragment!.element.formalParameters[1].type;
    if (subject is! InterfaceType) {
      result.failures.add(
        '${part.type}: the type ${part.function} is for does not resolve',
      );
      return;
    }
    final element = subject.element;
    final all = [
      element,
      for (final type in element.allSupertypes) type.element,
    ];
    final kit = [
      for (final type in all)
        if (_ofKit(type)) type,
    ];

    // What the type offers, by name; a member's code, to follow what it reads.
    final members = <String, Element?>{};
    for (final type in kit) {
      for (final field in type.fields) {
        if (!field.isStatic && field.isPublic && field.isOriginDeclaration)
          members[field.name!] ??= field;
      }
      for (final getter in type.getters) {
        if (!getter.isStatic &&
            getter.isPublic &&
            getter.isOriginDeclaration &&
            !getter.metadata.hasOverride) {
          members[getter.name!] ??= getter;
        }
      }
      for (final method in type.methods) {
        if (!method.isStatic &&
            method.isPublic &&
            !method.isOperator &&
            !method.metadata.hasOverride) {
          members[method.name!] ??= method;
        }
      }
    }
    // A parameter that is no member feeds the fields through the constructor,
    // which runs on the web as it is; one the constructor ignores is lost.
    final unused = <String>{};
    for (final constructor in element.constructors) {
      if (!constructor.isPublic) continue;
      for (final parameter in constructor.formalParameters) {
        final name = parameter.name!;
        if (name == 'key') continue;
        if (parameter is SuperFormalParameterElement) {
          members[name] ??= null;
        } else if (parameter is! FieldFormalParameterElement &&
            !members.containsKey(name)) {
          if (!await _constructorUses(constructor, parameter)) unused.add(name);
        }
      }
    }
    members.remove('key');

    final reads = _Reads(all.toSet(), members.keys.toSet());
    unit.unit.accept(reads);

    // A member of the kit's own that the web part calls reads for it.
    final followed = <String>{};
    for (var changed = true; changed;) {
      changed = false;
      for (final name in [...reads.read]) {
        final member = members[name];
        if (member is! ExecutableElement || !followed.add(name)) continue;
        final declaration = await _declaration(member);
        if (declaration != null) {
          declaration.accept(reads);
          changed = true;
        }
      }
    }

    // Where the web part builds the type anew, the kit's own code of it runs as
    // it is on that object, so only what it holds has to be passed on.
    final builds = _Builds(element);
    unit.unit.accept(builds);
    if (builds.found) {
      reads.read.addAll([
        for (final e in members.entries)
          if (e.value is ExecutableElement) e.key,
      ]);
    }

    final replaced = {
      for (final f in unit.unit.declarations.whereType<FunctionDeclaration>())
        if (f.name.lexeme.split(r'$') case ['web', final type, final member]
            when type == part.type)
          member,
    };
    final listed = _listed(part.file.source, part.type);

    final refused = <String>[], left = <String>[];
    var read = 0;
    for (final name in members.keys.toList()..sort()) {
      final reason = listed[name];
      final message = reads.refused[name];
      if (reads.read.contains(name) || replaced.contains(name)) {
        read++;
        if (reason != null)
          result.failures.add(
            '${part.type}.$name: listed as not on the web, but $where reads it',
          );
      } else if (message != null) {
        refused.add(name);
        if (!message.contains(part.type)) {
          result.failures.add(
            '${part.type}.$name: refused with a text that does not name ${part.type}: $message',
          );
        }
        if (reason != null)
          result.failures.add(
            '${part.type}.$name: listed as not on the web, but $where refuses it',
          );
      } else if (reason != null) {
        left.add('$name (${reason.isEmpty ? 'no reason' : reason})');
        if (reason.isEmpty)
          result.failures.add(
            '${part.type}.$name: left out without a reason above the list in $where',
          );
      } else {
        result.failures.add(
          '${part.type}.$name: $where neither reads nor refuses it',
        );
      }
    }
    for (final name in unused) {
      result.failures.add(
        '${part.type}.$name: the constructor takes it and does nothing with it',
      );
    }
    for (final name in listed.keys) {
      if (!members.containsKey(name))
        result.failures.add(
          '${part.type}.$name: listed as not on the web, but ${part.type} has no such member',
        );
    }
    result.parts.add(
      [
        '${part.type}: $read read',
        if (refused.isNotEmpty) 'refused ${refused.join(', ')}',
        if (left.isNotEmpty) 'left out ${left.join('; ')}',
      ].join('; '),
    );
  }

  bool _ofKit(InterfaceElement type) {
    final uri = type.library.uri.toString();
    return packages.keys.any((p) => uri.startsWith('package:$p/'));
  }

  Future<AstNode?> _declaration(Element element) async {
    final library = element.firstFragment.libraryFragment;
    if (library == null) return null;
    final unit = await _unit(library.source.fullName);
    final finder = _Find(element);
    unit.unit.accept(finder);
    return finder.found;
  }

  Future<bool> _constructorUses(
    ConstructorElement constructor,
    FormalParameterElement parameter,
  ) async {
    final node = await _declaration(constructor);
    if (node is! ConstructorDeclaration) return true;
    final uses = _Uses(parameter.name!);
    for (final initializer in node.initializers) {
      initializer.accept(uses);
    }
    node.redirectedConstructor?.accept(uses);
    node.body.accept(uses);
    return uses.found;
  }
}

class _Builds extends RecursiveAstVisitor<void> {
  _Builds(this.type);
  final InterfaceElement type;
  bool found = false;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.element?.baseElement.enclosingElement == type)
      found = true;
    super.visitInstanceCreationExpression(node);
  }
}

class _Find extends GeneralizingAstVisitor<void> {
  _Find(this.element);
  final Element element;
  AstNode? found;

  @override
  void visitDeclaration(Declaration node) {
    if (node.declaredFragment?.element == element) found = node;
    super.visitDeclaration(node);
  }
}

class _Uses extends RecursiveAstVisitor<void> {
  _Uses(this.name);
  final String name;
  bool found = false;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.name == name && node.element is FormalParameterElement)
      found = true;
  }
}

bool _refuses(AstNode? node) => switch (node) {
  Block() => node.statements.length == 1 && _refuses(node.statements.single),
  ExpressionStatement() => _refuses(node.expression),
  ThrowExpression() => _error(node) != null,
  _ => false,
};

/// The text of the UnsupportedError [node] throws.
String? _error(ThrowExpression node) {
  final source = node.expression.toSource();
  return source.startsWith('UnsupportedError(')
      ? source.substring('UnsupportedError('.length, source.length - 1)
      : null;
}

/// The text of the refusal [node] belongs to, standing in the condition of one
/// that does nothing but throw an UnsupportedError; '' inside a thrown message.
String? _refusal(AstNode node) {
  for (
    AstNode child = node, parent = node.parent!;
    ;
    child = parent, parent = parent.parent!
  ) {
    // A name in the message of a throw is no use of the member.
    if (parent is ThrowExpression) return '';
    if (parent is IfStatement &&
        parent.expression == child &&
        _refuses(parent.thenStatement)) {
      var then = parent.thenStatement;
      if (then is Block) then = then.statements.single;
      return _error(
        (then as ExpressionStatement).expression as ThrowExpression,
      );
    }
    if (parent is ConditionalExpression &&
        parent.condition == child &&
        _refuses(parent.thenExpression)) {
      return _error(parent.thenExpression as ThrowExpression);
    }
    if (parent.parent == null) return null;
  }
}

/// Which members of [types] a piece of code reads, and which only to refuse them.
class _Reads extends RecursiveAstVisitor<void> {
  _Reads(this.types, this.names);
  final Set<InterfaceElement> types;
  final Set<String> names;
  final read = <String>{};
  final refused = <String, String>{};

  void _take(String? name, AstNode node) {
    if (name == null || !names.contains(name)) return;
    final message = _refusal(node);
    if (message == null) {
      read.add(name);
    } else if (message.isNotEmpty) {
      refused[name] = message;
    }
  }

  bool _member(Element? element) =>
      (element is GetterElement || element is MethodElement) &&
      types.contains(element!.baseElement.enclosingElement);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final parent = node.parent;
    if (_member(node.element)) {
      _take(node.name, node);
    } else if (node.element == null) {
      // Through `dynamic` only the name says what is read.
      final target = switch (parent) {
        PrefixedIdentifier() when parent.identifier == node => parent.prefix,
        PropertyAccess() when parent.propertyName == node => parent.realTarget,
        MethodInvocation() when parent.methodName == node => parent.realTarget,
        _ => null,
      };
      if (target != null && target.staticType is DynamicType)
        _take(node.name, node);
    }
  }

  @override
  void visitPatternField(PatternField node) {
    if (_member(node.element)) _take(node.effectiveName, node);
    super.visitPatternField(node);
  }
}

/// The names a web file lists as left out for [type], each with the words of
/// the comment above the list.
Map<String, String> _listed(String source, String type) {
  final lines = const LineSplitter().convert(source);
  final out = <String, String>{};
  for (var i = 0; i < lines.length; i++) {
    final list = RegExp('^// Not on the web, $type: (.*)\$')
        .firstMatch(lines[i].trim());
    if (list == null) continue;
    final reason = <String>[];
    for (
      var j = i - 1;
      j >= 0 &&
          lines[j].trim().startsWith('//') &&
          !lines[j].contains('Not on the web,');
      j--
    ) {
      reason.insert(0, lines[j].trim().replaceFirst(RegExp(r'^/+\s*'), ''));
    }
    for (final name in list[1]!.split(',')) {
      if (name.trim().isNotEmpty) out[name.trim()] = reason.join(' ');
    }
  }
  return out;
}
