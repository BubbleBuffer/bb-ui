// Tooling code, not UI: the token-scale lint does not apply.
// ignore_for_file: bb_lints/no_magic_numbers

// Runs journey files (the format of bb_ui_testing's `runJourney`) against a
// running app through the bridge. Pure Dart: no Flutter import, so `bb` can run
// it with the Dart VM alone.
import 'dart:convert';
import 'dart:io';

import 'package:bb_ui_testing/journey_core.dart';

/// The process exit codes of `bb journey`.
const journeyPassed = 0;
const journeyStepFailed = 1;
const journeyUsageOrConnection = 2;

/// The bridge answered with an error: a step failure, not a broken link.
class BridgeError implements Exception {
  BridgeError(this.message, {this.candidates = const []});

  final String message;
  final List<String> candidates;

  @override
  String toString() => [message, ...candidates.map((c) => '  $c')].join('\n');
}

/// The bridge cannot be reached or stopped answering.
class BridgeConnectionError implements Exception {
  BridgeConnectionError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The bridge as the journey runner sees it. [HttpBridgeClient] talks to a
/// running app; tests give it a fake.
abstract class BridgeClient {
  /// Runs a bridge command and returns its JSON answer.
  Future<Map<String, Object?>> call(
    String command, [
    Map<String, Object?> body = const {},
  ]);

  /// The PNG of the whole view.
  Future<List<int>> screenshot();
}

/// The HTTP client of the bridge described by an info file (`url`, `token`).
class HttpBridgeClient implements BridgeClient {
  HttpBridgeClient(Map<String, dynamic> info)
    : _url = info['url'] as String,
      _token = info['token'] as String;

  final String _url;
  final String _token;

  Future<List<int>> _post(String command, Map<String, Object?> body) async {
    final client = HttpClient();
    try {
      final request = await client.postUrl(Uri.parse('$_url/$command'));
      request.headers.set('x-bb-token', _token);
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
      final response = await request.close();
      final bytes = await response.fold<List<int>>([], (a, b) => a..addAll(b));
      if (response.statusCode != 200) {
        throw _errorFrom(response.statusCode, bytes);
      }
      return bytes;
    } on IOException catch (error) {
      throw BridgeConnectionError('lost the bridge at $_url: $error');
    } finally {
      client.close();
    }
  }

  BridgeError _errorFrom(int status, List<int> bytes) {
    final text = utf8.decode(bytes, allowMalformed: true);
    try {
      final json = jsonDecode(text);
      if (json is Map<String, dynamic> && json['error'] is String) {
        return BridgeError(
          json['error'] as String,
          candidates: [
            for (final c in (json['candidates'] as List?) ?? const []) '$c',
          ],
        );
      }
    } on FormatException {
      // Not the bridge's own JSON: report the raw text below.
    }
    return BridgeError('error $status: $text');
  }

  @override
  Future<Map<String, Object?>> call(
    String command, [
    Map<String, Object?> body = const {},
  ]) async {
    final bytes = await _post(command, body);
    final json = jsonDecode(utf8.decode(bytes));
    return json is Map<String, Object?> ? json : {'value': json};
  }

  @override
  Future<List<int>> screenshot() => _post('shot', const {});
}

/// One failed step: the goal, the one-based step, the step as written and why.
class JourneyStepFailure implements Exception {
  JourneyStepFailure(this.goal, this.step, this.action, this.message);

  final String goal;
  final int step;
  final String action;
  final String message;

  @override
  String toString() =>
      'journey "$goal" failed at step $step ($action): $message';
}

/// A finder or step problem that is the journey's, not the bridge's.
class _Refusal implements Exception {
  _Refusal(this.message);

  final String message;
}

/// One node of the bridge's `tree --json` answer.
typedef JourneyNode = Map<String, Object?>;

/// Every node of a `tree --json` answer, in document order.
List<JourneyNode> flattenTree(Object? root) {
  final out = <JourneyNode>[];
  void walk(Object? node) {
    if (node is! Map<String, Object?>) return;
    out.add(node);
    final children = node['children'];
    if (children is List) children.forEach(walk);
  }

  walk(root);
  return out;
}

String _field(JourneyNode node, String name) => (node[name] as String?) ?? '';

const _genericRoles = {'clickable', 'group'};

/// The nodes a journey finder names, by these rules:
///
/// - `key`: the node's Semantics identifier equals the key.
/// - `text`: the label, one line of a multi-line label, or the value equals
///   the text (`find.text` also reads text fields).
/// - `semanticsLabel`: the label equals the text.
/// - `tooltip`: the node's tooltip equals the text.
///
/// All comparisons are exact and case-sensitive. Two nodes with one rect, label
/// and identifier (a control's explicit Semantics plus its gesture detector's)
/// are one target; the more specific role is kept.
List<JourneyNode> findNodes(List<JourneyNode> nodes, JourneySelector selector) {
  final text = selector.text;
  bool matches(JourneyNode n) => switch (selector.kind) {
    'key' => _field(n, 'identifier') == text,
    'text' =>
      _field(n, 'label') == text ||
          _field(n, 'label').split('\n').contains(text) ||
          _field(n, 'value') == text,
    'tooltip' => _field(n, 'tooltip') == text,
    _ => _field(n, 'label') == text,
  };
  final seen = <String, JourneyNode>{};
  for (final n in nodes.where(matches)) {
    final k =
        '${jsonEncode(n['rect'])}|${_field(n, 'label')}|'
        '${_field(n, 'identifier')}';
    final old = seen[k];
    if (old == null ||
        (_genericRoles.contains(old['role']) &&
            !_genericRoles.contains(n['role']))) {
      seen[k] = n;
    }
  }
  return seen.values.toList();
}

String _describe(JourneyNode n) {
  final rect = (n['rect'] as List?) ?? const [];
  final at = rect.length >= 2 ? ' @${rect[0]},${rect[1]}' : '';
  return '[${n['id']}] ${n['role']} "${_field(n, 'label')}"$at';
}

bool _acts(JourneyNode n) =>
    ((n['actions'] as List?) ?? const []).contains('tap') ||
    n['role'] == 'textfield';

bool _isTextField(JourneyNode n) => n['role'] == 'textfield';

bool _isScrollable(JourneyNode n) => n['role'] == 'scrollable';

/// The one node to act on. With several matches the ones the step can act on
/// (those with a tap action or text field, or [prefer]) win; if more than one
/// remains the step fails and lists them instead of guessing.
JourneyNode _pick(
  List<JourneyNode> hits,
  JourneySelector selector, {
  bool Function(JourneyNode)? prefer,
}) {
  if (hits.isEmpty) {
    const keyHint =
        ' (key looks for the Semantics identifier; a bb_ui control sets it '
        'from its ValueKey)';
    throw _Refusal(
      'no node matches ${selector.kind} "${selector.text}"'
      '${selector.kind == 'key' ? keyHint : ''}',
    );
  }
  var narrowed = hits;
  for (final test in [?prefer, _acts]) {
    final next = narrowed.where(test).toList();
    if (next.isNotEmpty && next.length < narrowed.length) narrowed = next;
    if (narrowed.length == 1) break;
  }
  if (narrowed.length > 1) {
    throw _Refusal(
      '${selector.kind} "${selector.text}" matches ${narrowed.length} nodes; '
      'name one: ${narrowed.take(10).map(_describe).join('; ')}',
    );
  }
  return narrowed.single;
}

bool _inside(JourneyNode n, JourneyNode container) {
  List<num> rect(JourneyNode node) => [
    for (final v in (node['rect'] as List?) ?? const []) v as num,
  ];
  final r = rect(n), c = rect(container);
  if (r.length != 4 || c.length != 4 || r[2] <= 0 || r[3] <= 0) return false;
  final x = r[0] + r[2] / 2, y = r[1] + r[3] / 2;
  return x >= c[0] && x <= c[0] + c[2] && y >= c[1] && y <= c[1] + c[3];
}

Set<Object?> _routeScopes(List<JourneyNode> nodes) => {
  for (final n in nodes)
    if (((n['flags'] as List?) ?? const []).contains('scopesRoute')) n['id'],
};

const _pollInterval = Duration(milliseconds: 100);

/// How long `expect` keeps looking before it fails. The bridge settles after
/// every action, but an app can still be loading data.
const defaultExpectTimeout = Duration(seconds: 3);

/// Runs one journey step by step against a [BridgeClient], with the counts,
/// failure record and screenshots of `runJourney`.
class JourneyRunner {
  JourneyRunner(this.client, {this.expectTimeout = defaultExpectTimeout});

  final BridgeClient client;
  final Duration expectTimeout;

  /// Runs [journey] (as returned by `loadJourneyFile`), adds its record to
  /// [report] and saves the report, also when a step fails. Throws
  /// [JourneyStepFailure] on the first failed step; a lost bridge propagates as
  /// [BridgeConnectionError] (the record still shows the step).
  Future<JourneyRecord> run(
    Map<String, dynamic> journey,
    JourneyReport report,
  ) async {
    final goal = journey['goal'];
    final steps = journey['steps'];
    if (goal is! String || goal.trim().isEmpty || steps is! List) {
      throw const FormatException(
        'A journey requires a nonempty goal and steps list.',
      );
    }
    final record = JourneyRecord(goal: goal, counts: JourneyCounts());
    report.records.add(record);
    var failed = false;
    try {
      for (var index = 0; index < steps.length; index++) {
        final step = index + 1;
        record.failedStep = step;
        try {
          await _step(steps[index], record.counts);
        } on BridgeConnectionError {
          failed = true;
          rethrow;
        } on Object catch (error) {
          failed = true;
          await _shoot(report, record, step, ignoreErrors: true);
          throw JourneyStepFailure(
            goal,
            step,
            jsonEncode(steps[index]),
            _messageOf(error),
          );
        }
        try {
          await _shoot(report, record, step);
        } on BridgeConnectionError {
          failed = true;
          rethrow;
        } on Object catch (error) {
          failed = true;
          throw JourneyStepFailure(
            goal,
            step,
            jsonEncode(steps[index]),
            'could not take the screenshot: ${_messageOf(error)}',
          );
        }
        record.stepCount++;
        record.failedStep = null;
      }
      return record;
    } finally {
      if (failed) {
        try {
          report.save();
        } on Object {
          // Keep the step failure when the report destination is unwritable.
        }
      } else {
        report.save();
      }
    }
  }

  String _messageOf(Object error) => switch (error) {
    FormatException(:final message) => message,
    _Refusal(:final message) => message,
    _ => '$error',
  };

  Future<void> _shoot(
    JourneyReport report,
    JourneyRecord record,
    int step, {
    bool ignoreErrors = false,
  }) async {
    final destination = report.screenshotPath(record, step);
    if (destination == null) return;
    try {
      final bytes = await client.screenshot();
      final file = File(destination);
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes);
    } on Object {
      if (!ignoreErrors) rethrow;
    }
  }

  Future<List<JourneyNode>> _tree() async {
    final answer = await client.call('tree', {'json': true});
    return flattenTree(answer['tree']);
  }

  Future<void> _step(Object? step, JourneyCounts counts) async {
    final map = journeyMap(step, 'step');
    if (map.length != 1) {
      throw const FormatException('Each step needs one action.');
    }
    final action = map.keys.single;
    final value = map[action];
    switch (action) {
      case 'tap' || 'longPress':
        final selector = parseJourneySelector(value);
        final before = await _tree();
        final node = _pick(findNodes(before, selector), selector);
        counts.taps++;
        await client.call('tap', {
          'target': node['id'],
          'kind': action == 'tap' ? 'tap' : 'long',
        });
        if (action == 'tap') {
          // A menu or route shows up as a new route scope in the semantics.
          final after = _routeScopes(await _tree());
          if (after.difference(_routeScopes(before)).isNotEmpty) {
            counts.menus++;
          }
        }
      case 'type':
        final config = journeyConfig(value, {'find', 'text'}, {'find', 'text'});
        final text = config['text'];
        if (text is! String) {
          throw const FormatException('type.text must be a string.');
        }
        final selector = parseJourneySelector(config['find']);
        final node = _pick(
          findNodes(await _tree(), selector),
          selector,
          prefer: _isTextField,
        );
        counts.textEntries++;
        // The bridge types into the focused field: a tap focuses it. That tap
        // is part of the entry and not counted.
        await client.call('tap', {'target': node['id']});
        await client.call('type', {'text': text, 'replace': true});
      case 'scroll':
        await _scroll(value, counts);
      case 'key':
        if (value is! String || value.isEmpty) {
          throw const FormatException('key must be a key name.');
        }
        counts.keys++;
        await client.call('key', {'chord': value, 'down': true, 'up': true});
      case 'back':
        if (value != null) {
          throw const FormatException('back must have a null value.');
        }
        counts.keys++;
        await client.call('back');
      case 'expect':
        final config = journeyConfig(value, {'find', 'present'}, {'find'});
        final present = config['present'] ?? true;
        if (present is! bool) {
          throw const FormatException('expect.present must be boolean.');
        }
        await _expect(parseJourneySelector(config['find']), present);
      case 'wait':
        await Future<void>.delayed(
          Duration(milliseconds: journeyInteger(value, 'wait')),
        );
      default:
        throw FormatException('Unknown journey action: $action.');
    }
  }

  Future<void> _expect(JourneySelector selector, bool present) async {
    final deadline = DateTime.now().add(expectTimeout);
    while (true) {
      final hits = findNodes(await _tree(), selector);
      if (hits.isNotEmpty == present) return;
      if (DateTime.now().isAfter(deadline)) {
        throw _Refusal(
          present
              ? 'expected a node for ${selector.kind} "${selector.text}", '
                    'found none'
              : 'expected no node for ${selector.kind} "${selector.text}", '
                    'found ${hits.length}: '
                    '${hits.take(5).map(_describe).join('; ')}',
        );
      }
      await Future<void>.delayed(_pollInterval);
    }
  }

  // A drag in a test is a mouse wheel here: desktop scrollables ignore a
  // mouse drag, and a wheel by (-dx, -dy) moves content like a drag by
  // (dx, dy).
  Future<void> _scroll(Object? value, JourneyCounts counts) async {
    final config = journeyConfig(
      value,
      {'find', 'in', 'dx', 'dy', 'maxScrolls'},
      {'find', 'in'},
    );
    final target = parseJourneySelector(config['find']);
    final within = parseJourneySelector(config['in']);
    final dx = journeyNumber(config['dx'] ?? 0, 'scroll.dx');
    final dy = journeyNumber(
      config['dy'] ?? journeyDefaultScrollDy,
      'scroll.dy',
    );
    final maximum = journeyInteger(
      config['maxScrolls'] ?? journeyDefaultMaxScrolls,
      'scroll.maxScrolls',
    );
    if (dx == 0 && dy == 0) {
      throw const FormatException('Scroll offset cannot be zero.');
    }
    var gestures = 0;
    while (true) {
      final nodes = await _tree();
      final container = _pick(
        findNodes(nodes, within),
        within,
        prefer: _isScrollable,
      );
      final visible = [
        for (final n in findNodes(nodes, target))
          if (_inside(n, container)) n,
      ];
      if (visible.length == 1) return;
      if (visible.length > 1 || gestures >= maximum) {
        throw _Refusal(
          visible.isEmpty
              ? 'scroll target ${target.kind} "${target.text}" did not become '
                    'visible in $maximum scrolls'
              : 'scroll target ${target.kind} "${target.text}" matches '
                    '${visible.length} visible nodes: '
                    '${visible.take(5).map(_describe).join('; ')}',
        );
      }
      counts.scrolls++;
      gestures++;
      await client.call('scroll', {
        'target': container['id'],
        'dx': 0 - dx,
        'dy': 0 - dy,
      });
    }
  }
}

const _journeyUsage = '''
bb [--info FILE] journey <journey.yaml|json>... [options]

  Runs journey files against the running app: the steps of bb_ui_testing's
  runJourney (tap, longPress, type, scroll, key, back, expect, wait).

  --report FILE         write the JSON report (also when a step fails)
  --screenshots DIR     one PNG after each attempted step
  --budgets FILE        check the counts against a budgets.json
  --update-budgets      store the counts in the budgets file instead
  --expect-timeout MS   how long expect waits for its condition (default 3000)

Exit code 0 passed, 1 a step or budget failed, 2 usage or connection error.
''';

/// `bb journey`: runs the journey files named in [args] and returns the exit
/// code. Writes progress to [out] and problems to [err].
Future<int> runJourneyCli(
  List<String> args,
  BridgeClient client, {
  void Function(String line)? out,
  void Function(String line)? err,
}) async {
  final say = out ?? stdout.writeln;
  final complain = err ?? stderr.writeln;
  final files = <String>[];
  String? reportPath, screenshots, budgets;
  var update = false;
  var timeout = defaultExpectTimeout;
  int usage(String why) {
    complain('$why\n$_journeyUsage');
    return journeyUsageOrConnection;
  }

  var i = 0;
  while (i < args.length) {
    final arg = args[i++];
    switch (arg) {
      case '--report' || '--screenshots' || '--budgets' || '--expect-timeout':
        if (i >= args.length) return usage('$arg needs a value');
        final v = args[i++];
        if (arg == '--report') reportPath = v;
        if (arg == '--screenshots') screenshots = v;
        if (arg == '--budgets') budgets = v;
        if (arg == '--expect-timeout') {
          final ms = int.tryParse(v);
          if (ms == null || ms < 0) return usage('$arg needs milliseconds');
          timeout = Duration(milliseconds: ms);
        }
      case '--update-budgets':
        update = true;
      default:
        if (arg.startsWith('--')) return usage('unknown option $arg');
        files.add(arg);
    }
  }
  if (files.isEmpty) return usage('no journey file given');
  if (update && budgets == null) {
    return usage('--update-budgets needs --budgets FILE');
  }
  final journeys = <Map<String, dynamic>>[];
  for (final file in files) {
    try {
      journeys.add(loadJourneyFile(file));
    } on FormatException catch (error) {
      complain(error.message);
      return journeyUsageOrConnection;
    } on FileSystemException catch (error) {
      complain('cannot read ${error.path ?? file}: ${error.message}');
      return journeyUsageOrConnection;
    }
  }
  try {
    final ping = await client.call('ping');
    if (ping['semantics'] == false) {
      complain('the app runs without semantics (BB_AGENT_SEMANTICS=0)');
      return journeyUsageOrConnection;
    }
  } on BridgeConnectionError catch (error) {
    complain('cannot reach the app: ${error.message}');
    return journeyUsageOrConnection;
  } on BridgeError catch (error) {
    complain('the bridge refused ping: $error');
    return journeyUsageOrConnection;
  }

  final report = JourneyReport(
    path: reportPath,
    screenshotDirectory: screenshots,
  );
  final runner = JourneyRunner(client, expectTimeout: timeout);
  for (final journey in journeys) {
    try {
      final record = await runner.run(journey, report);
      say(
        'passed: "${record.goal}" (${record.stepCount} steps, '
        '${record.total} actions)',
      );
    } on JourneyStepFailure catch (error) {
      complain('$error');
      return journeyStepFailed;
    } on BridgeConnectionError catch (error) {
      complain('lost the app: ${error.message}');
      return journeyUsageOrConnection;
    } on FormatException catch (error) {
      complain(error.message);
      return journeyUsageOrConnection;
    } on FileSystemException catch (error) {
      complain('cannot write ${error.path ?? 'the report'}: ${error.message}');
      return journeyUsageOrConnection;
    }
  }
  final budgetFile = budgets;
  if (budgetFile != null) {
    try {
      enforceBudgets(report, budgetFile, update: update);
      say('budgets ${update ? 'updated' : 'met'}: $budgetFile');
    } on JourneyBudgetException catch (error) {
      complain('$error');
      return journeyStepFailed;
    } on FormatException catch (error) {
      complain('${error.message} ($budgetFile)');
      return journeyUsageOrConnection;
    }
  }
  return journeyPassed;
}
