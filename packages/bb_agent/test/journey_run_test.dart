import 'dart:convert';
import 'dart:io';

import 'package:bb_agent/src/journey_run.dart';
import 'package:bb_ui_testing/journey_core.dart';
import 'package:flutter_test/flutter_test.dart';

const _png = [137, 80, 78, 71, 13, 10, 26, 10];

JourneyNode _node(
  int id, {
  String role = 'group',
  String label = '',
  String value = '',
  String identifier = '',
  String tooltip = '',
  List<String> actions = const [],
  List<String> flags = const [],
  List<int> rect = const [0, 0, 100, 40],
}) => {
  'id': id,
  'role': role,
  if (label.isNotEmpty) 'label': label,
  if (value.isNotEmpty) 'value': value,
  if (identifier.isNotEmpty) 'identifier': identifier,
  if (tooltip.isNotEmpty) 'tooltip': tooltip,
  'rect': rect,
  'flags': flags,
  'actions': actions,
};

/// A bridge that serves a fixed semantics tree and records what it is asked to
/// do; [onCall] plays the app's reaction.
class _FakeBridge implements BridgeClient {
  _FakeBridge(this.nodes, {this.onCall, this.dropAfter});

  final List<JourneyNode> nodes;
  final void Function(String command, Map<String, Object?> body)? onCall;

  /// The number of calls after which the connection is gone.
  final int? dropAfter;
  final calls = <String>[];
  var _count = 0;

  void _check() {
    if (dropAfter != null && _count++ >= dropAfter!) {
      throw BridgeConnectionError('connection refused');
    }
  }

  @override
  Future<Map<String, Object?>> call(
    String command, [
    Map<String, Object?> body = const {},
  ]) async {
    _check();
    if (command == 'ping') return {'ok': true, 'semantics': true};
    if (command == 'tree') {
      return {
        'tree': {'id': 0, 'role': 'group', 'children': nodes},
      };
    }
    calls.add('$command ${jsonEncode(body)}');
    onCall?.call(command, body);
    return {'idle': true, 'semantics': true};
  }

  @override
  Future<List<int>> screenshot() async {
    _check();
    calls.add('shot');
    return _png;
  }
}

class _Result {
  _Result(this.code, this.out, this.err);

  final int code;
  final List<String> out;
  final List<String> err;
}

Future<_Result> _run(
  List<String> args,
  _FakeBridge bridge, {
  List<String> before = const ['--expect-timeout', '0'],
}) async {
  final out = <String>[], err = <String>[];
  final code = await runJourneyCli(
    [...before, ...args],
    bridge,
    out: out.add,
    err: err.add,
  );
  return _Result(code, out, err);
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('bb-journey-run-'));
  tearDown(() => dir.deleteSync(recursive: true));

  String write(String name, String text) {
    final file = File('${dir.path}/$name')..writeAsStringSync(text);
    return file.path;
  }

  Map<String, Object?> readReport() =>
      jsonDecode(File('${dir.path}/report.json').readAsStringSync())
          as Map<String, Object?>;

  test(
    'maps every step to bridge commands and counts like the test driver',
    () async {
      late final _FakeBridge bridge;
      bridge = _FakeBridge(
        [
          _node(1, role: 'button', identifier: 'add', actions: ['tap']),
          _node(2, role: 'textfield', label: 'Name'),
          _node(
            4,
            role: 'button',
            label: 'Reset',
            tooltip: 'Reset samples',
            actions: ['tap'],
          ),
          _node(5, role: 'scrollable', label: 'List', rect: [0, 0, 200, 200]),
          _node(6, label: 'Row 9', rect: [0, 500, 100, 20]),
        ],
        onCall: (command, body) {
          if (command == 'tap' && body['target'] == 1) {
            // The tap opens a route: a new scope appears.
            bridge.nodes.add(_node(9, flags: ['scopesRoute']));
          }
          if (command == 'type') {
            bridge.nodes[1] = _node(
              2,
              role: 'textfield',
              label: 'Name',
              value: 'Alice',
            );
          }
          if (command == 'scroll') {
            bridge.nodes[4] = _node(6, label: 'Row 9', rect: [0, 100, 100, 20]);
          }
        },
      );
      final file = write('tour.yaml', '''
goal: Tour
steps:
  - tap:
      key: add
  - longPress:
      tooltip: Reset samples
  - type:
      find:
        semanticsLabel: Name
      text: Alice
  - scroll:
      find:
        text: Row 9
      in:
        semanticsLabel: List
      dy: -100
  - key: Arrow Down
  - back: ~
  - expect:
      find:
        text: Alice
  - expect:
      find:
        text: Gone
      present: false
  - wait: 1
''');

      final result = await _run([
        file,
        '--report',
        '${dir.path}/report.json',
        '--screenshots',
        '${dir.path}/shots',
      ], bridge);

      expect(result.err, isEmpty);
      expect(result.code, 0);
      expect(bridge.calls, [
        'tap {"target":1,"kind":"tap"}',
        'shot',
        'tap {"target":4,"kind":"long"}',
        'shot',
        'tap {"target":2}',
        'type {"text":"Alice","replace":true}',
        'shot',
        'scroll {"target":5,"dx":0.0,"dy":100.0}',
        'shot',
        'key {"chord":"Arrow Down","down":true,"up":true}',
        'shot',
        'back {}',
        'shot',
        'shot',
        'shot',
        'shot',
      ]);
      expect(readReport(), {
        'goals': [
          {
            'goal': 'Tour',
            'counts': {
              'taps': 2,
              'textEntries': 1,
              'scrolls': 1,
              'keys': 2,
              'menus': 1,
            },
            'total': 6,
            'stepCount': 9,
            'failedStep': null,
          },
        ],
      });
      final shots = Directory('${dir.path}/shots')
          .listSync()
          .map((f) => f.path);
      expect(shots.length, 9);
      expect(shots.any((p) => p.endsWith('/1-Tour-step-9.png')), isTrue);
    },
  );

  test(
    'a failed step stops the run, names the step and still reports',
    () async {
      final bridge = _FakeBridge([
        _node(1, role: 'button', identifier: 'add', actions: ['tap']),
      ]);
      final file = write('fail.yaml', '''
goal: Break it
steps:
  - tap:
      key: add
  - tap:
      key: missing
  - tap:
      key: add
''');

      final result = await _run([
        file,
        '--report',
        '${dir.path}/report.json',
        '--screenshots',
        '${dir.path}/shots',
      ], bridge);

      expect(result.code, 1);
      expect(
        result.err.single,
        allOf(
          contains('journey "Break it" failed at step 2'),
          contains('{"tap":{"key":"missing"}}'),
          contains('no node matches key "missing"'),
        ),
      );
      final goal = (readReport()['goals'] as List).single as Map;
      expect(goal['failedStep'], 2);
      expect(goal['stepCount'], 1);
      expect(bridge.calls, ['tap {"target":1,"kind":"tap"}', 'shot', 'shot']);
      expect(Directory('${dir.path}/shots').listSync().length, 2);
    },
  );

  test('finders match by their documented field and refuse to guess', () async {
    final nodes = [
      _node(1, identifier: 'save', label: 'Save'),
      _node(2, label: 'Line one\nSave'),
      _node(3, label: 'Title', value: 'Save'),
      _node(4, tooltip: 'Save'),
      // The same control published twice: one target.
      _node(5, role: 'clickable', label: 'Twin', rect: [0, 0, 5, 5]),
      _node(6, role: 'button', label: 'Twin', rect: [0, 0, 5, 5]),
    ];
    List<int> ids(String kind, String text) => [
      for (final n in findNodes(nodes, JourneySelector(kind, text)))
        n['id']! as int,
    ];
    expect(ids('key', 'save'), [1]);
    expect(ids('key', 'Save'), isEmpty, reason: 'exact and case-sensitive');
    expect(ids('text', 'Save'), [1, 2, 3]);
    expect(ids('semanticsLabel', 'Save'), [1]);
    expect(ids('tooltip', 'Save'), [4]);
    expect(ids('text', 'Twin'), [6]);

    const cases = {
      'tap:\n      key: absent': 'no node matches key "absent"',
      'tap:\n      text: Save': 'matches 3 nodes',
      'expect:\n      find:\n        key: save\n      present: false':
          'expected no node for key "save"',
      'expect:\n      find:\n        tooltip: Nope':
          'expected a node for tooltip',
    };
    for (final entry in cases.entries) {
      final file = write(
        'case.yaml',
        'goal: Refuse\nsteps:\n  - ${entry.key}\n',
      );
      final result = await _run([file], _FakeBridge(nodes));
      expect(result.code, 1, reason: entry.key);
      expect(result.err.single, contains(entry.value), reason: entry.key);
    }
  });

  test(
    'usage and connection errors exit 2 and a lost app keeps its report',
    () async {
      final good = write(
        'good.yaml',
        'goal: G\nsteps:\n  - back: ~\n  - back: ~\n',
      );
      final broken = write('broken.yaml', 'goal: [\n');

      final cases = {
        'no file': (<String>[], _FakeBridge([])),
        'unknown option': ([good, '--nope'], _FakeBridge([])),
        'missing file': (['${dir.path}/none.yaml'], _FakeBridge([])),
        'invalid journey': ([broken], _FakeBridge([])),
        'app not reachable': ([good], _FakeBridge([], dropAfter: 0)),
      };
      for (final entry in cases.entries) {
        final result = await _run(entry.value.$1, entry.value.$2);
        expect(result.code, 2, reason: entry.key);
        expect(result.err, isNotEmpty, reason: entry.key);
      }

      // The bridge answers ping and the first step, then the app is gone.
      final lost = _FakeBridge([], dropAfter: 2);
      final result = await _run([
        good,
        '--report',
        '${dir.path}/report.json',
      ], lost);
      expect(result.code, 2);
      final goal = (readReport()['goals'] as List).single as Map;
      expect(goal['failedStep'], 2);
      expect(goal['stepCount'], 1);
    },
  );

  test('budgets fail a run that does more than its budget allows', () async {
    final file = write(
      'b.yaml',
      'goal: B\nsteps:\n  - key: Enter\n  - key: Enter\n',
    );
    final budgets = '${dir.path}/budgets.json';
    for (final (limit, code) in [(1, 1), (2, 0)]) {
      File(budgets).writeAsStringSync(
        jsonEncode({
          'goals': {
            'B': {'total': limit},
          },
        }),
      );
      final result = await _run([file, '--budgets', budgets], _FakeBridge([]));
      expect(result.code, code, reason: 'budget $limit');
      if (code == 1) {
        expect(result.err.single, contains('total: 2 > 1'));
      }
    }
  });
}
