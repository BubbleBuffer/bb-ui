// Tooling code, not UI: the token-scale lint does not apply.
// ignore_for_file: bb_lints/no_magic_numbers

import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart'
    show MethodCall, ServicesBinding, SystemChannels, TextInputAction;
import 'package:flutter/widgets.dart';

import 'capture.dart';
import 'input.dart';
import 'tree.dart';

const _enableDefine = String.fromEnvironment('BB_AGENT');
const _semanticsDefine = String.fromEnvironment(
  'BB_AGENT_SEMANTICS',
  defaultValue: '1',
);

/// The in-app half of the agent bridge. Call [start] from `main()` after
/// (or instead of) `WidgetsFlutterBinding.ensureInitialized()`.
///
/// Active only when the `BB_AGENT` dart-define or environment variable is set,
/// and never in release mode unless `allowRelease` is passed. Listens on
/// 127.0.0.1 on a random port; every request needs the random token.
class BbAgent with WidgetsBindingObserver {
  BbAgent._(this._server, this.token, this._settle, this._keepAlive);

  /// The running bridge, or null when not enabled.
  static BbAgent? instance;

  final HttpServer _server;
  final String token;
  final Duration _settle;
  final bool _keepAlive;
  final _rec = Recorder();
  final _pointer = PointerDriver();
  List<String> _lastTree = const [];
  SemanticsHandle? _semantics;
  FlutterExceptionHandler? _prevOnError;

  int get port => _server.port;

  /// The Dart VM service URI (debug and profile builds), which `bb reload`
  /// and `bb restart` use; null in release builds. Written to the info file
  /// as `vmService`.
  String? vmService;

  static Future<String?> _vmServiceUri() async {
    if (kReleaseMode) return null;
    try {
      var info = await developer.Service.getInfo();
      if (info.serverUri == null) {
        info = await developer.Service.controlWebServer(
          enable: true,
          silenceOutput: true,
        );
      }
      return info.serverUri?.toString();
    } on Object {
      return null;
    }
  }

  /// Where print output is captured: wrap `main`'s body in this to see
  /// `print` calls in the `errors` command.
  static R? run<R>(R Function() body) {
    return runZoned(
      body,
      zoneSpecification: ZoneSpecification(
        print: (self, parent, zone, line) {
          instance?._rec.add('print', line);
          parent.print(zone, line);
        },
      ),
    );
  }

  /// Starts the bridge when enabled; returns null when it is not.
  ///
  /// [enabled] forces the decision (tests); [infoFile] overrides the path the
  /// enabling variable names; [settle] is how long an input command waits for
  /// the UI to go idle before answering. [keepAlive] keeps frames flowing when
  /// the window is minimized or hidden (see the README).
  static Future<BbAgent?> start({
    bool? enabled,
    String? infoFile,
    bool allowRelease = false,
    Duration settle = const Duration(milliseconds: 600),
    bool keepAlive = true,
  }) async {
    if (instance != null) return instance;
    final env = _enableDefine.isNotEmpty
        ? _enableDefine
        : (Platform.environment['BB_AGENT'] ?? '');
    final on = enabled ?? env.isNotEmpty;
    if (!on) return null;
    if (kReleaseMode && !allowRelease) return null;
    WidgetsFlutterBinding.ensureInitialized();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final rnd = Random.secure();
    final token = base64Url.encode([
      for (var i = 0; i < 24; i++) rnd.nextInt(256),
    ]);
    final agent = BbAgent._(server, token, settle, keepAlive);
    agent.vmService = await _vmServiceUri();
    instance = agent;
    agent._install();
    var path = infoFile ?? env;
    if (path == '1' || path.toLowerCase() == 'true') {
      path =
          '${Directory.systemTemp.path}${Platform.pathSeparator}bb_agent_$pid.json';
    }
    if (path.isNotEmpty) {
      final tmp = File('$path.tmp');
      await tmp.writeAsString(
        jsonEncode({
          'port': server.port,
          'token': token,
          'pid': pid,
          'url': 'http://127.0.0.1:${server.port}',
          if (agent.vmService != null) 'vmService': agent.vmService,
        }),
      );
      await tmp.rename(path);
    }
    debugPrint(
      'bb_agent: listening on 127.0.0.1:${server.port}'
      '${path.isEmpty ? '' : ', info in $path'}',
    );
    server.listen(agent._handle, onError: (Object _) {});
    return agent;
  }

  void _install() {
    if ((_semanticsDefine == '1'
            ? (Platform.environment['BB_AGENT_SEMANTICS'] ?? '1')
            : _semanticsDefine) !=
        '0') {
      _semantics = SemanticsBinding.instance.ensureSemantics();
    }
    _prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      _rec.add(
        'error',
        '${details.toStringShort()}\n${details.stack.toString().split('\n').take(6).join('\n')}',
      );
      _prevOnError?.call(details);
    };
    SchedulerBinding.instance.addTimingsCallback(_rec.onTimings);
    if (_keepAlive) {
      WidgetsBinding.instance.addObserver(this);
      didChangeAppLifecycleState(
        WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed,
      );
    }
  }

  // A minimized or hidden window reports `hidden`, which turns frames off in
  // the framework: setState then never reaches the screen or the semantics
  // tree. Declaring the app resumed again keeps it rendering.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      scheduleMicrotask(() {
        if (instance == this) {
          // hidden -> resumed is not a legal transition; go through inactive.
          final b = WidgetsBinding.instance;
          if (b.lifecycleState == AppLifecycleState.hidden ||
              b.lifecycleState == AppLifecycleState.paused) {
            b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          }
          b.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        }
      });
    }
  }

  Future<void> close() async {
    FlutterError.onError = _prevOnError;
    WidgetsBinding.instance.removeObserver(this);
    SchedulerBinding.instance.removeTimingsCallback(_rec.onTimings);
    _semantics?.dispose();
    await _server.close(force: true);
    if (instance == this) instance = null;
  }

  // ---- HTTP ----

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    try {
      final host = req.headers.host;
      if (req.headers.value('origin') != null ||
          (host != '127.0.0.1' && host != 'localhost')) {
        res.statusCode = 403;
        await res.close();
        return;
      }
      if (req.headers.value('x-bb-token') != token) {
        res.statusCode = 401;
        await res.close();
        return;
      }
      final body = await utf8.decoder.bind(req).join();
      final args = body.isEmpty
          ? <String, Object?>{}
          : jsonDecode(body) as Map<String, Object?>;
      final name = req.uri.path.replaceFirst('/', '');
      final out = await _dispatch(name, args);
      if (out is List<int>) {
        res.headers.contentType = ContentType('image', 'png');
        res.add(out);
      } else {
        res.headers.contentType = ContentType.json;
        res.write(jsonEncode(out));
      }
    } on _Fail catch (e) {
      res.statusCode = 400;
      res.headers.contentType = ContentType.json;
      res.write(
        jsonEncode({
          'error': e.message,
          if (e.candidates != null) 'candidates': e.candidates,
        }),
      );
    } catch (e, st) {
      res.statusCode = 500;
      res.headers.contentType = ContentType.json;
      res.write(
        jsonEncode({
          'error': '$e',
          'stack': st.toString().split('\n').take(5).toList(),
        }),
      );
    }
    await res.close();
  }

  Future<Object> _dispatch(String name, Map<String, Object?> a) async {
    switch (name) {
      case 'ping':
        return {
          'ok': true,
          'pid': pid,
          'vmService': vmService,
          'idle': isIdle(),
          'semantics': _semantics != null,
          'lifecycle': '${WidgetsBinding.instance.lifecycleState}',
          'framesEnabled': SchedulerBinding.instance.framesEnabled,
        };
      case 'lifecycle':
        final st = AppLifecycleState.values.firstWhere(
          (x) => x.name == a['state'],
        );
        WidgetsBinding.instance.handleAppLifecycleStateChanged(st);
        return {
          'lifecycle': '${WidgetsBinding.instance.lifecycleState}',
          'framesEnabled': SchedulerBinding.instance.framesEnabled,
        };
      case 'tree':
        final snap = _snapshot(compact: a['full'] != true);
        if (a['json'] == true) return {'tree': snap.root.toJson()};
        final text = renderText(snap.root);
        if (a['changed'] != true) {
          _lastTree = text.split('\n');
          return {'text': text};
        }
        final now = text.split('\n');
        final old = _lastTree.toSet(), cur = now.toSet();
        final out = [
          for (final l in _lastTree)
            if (l.isNotEmpty && !cur.contains(l)) '- ${l.trim()}',
          for (final l in now)
            if (l.isNotEmpty && !old.contains(l)) '+ ${l.trim()}',
        ];
        _lastTree = now;
        return {'text': out.isEmpty ? '(no change)\n' : '${out.join('\n')}\n'};
      case 'find':
        return {
          'matches':
              _find(
                    _snapshot(),
                    (a['text'] as String?) ?? '',
                    role: a['role'] as String?,
                  )
                  .map(
                    (n) => {
                      'id': n.id,
                      'role': n.role,
                      'label': n.label,
                      if (n.value.isNotEmpty) 'value': n.value,
                      'rect': [
                        n.rect.left.round(),
                        n.rect.top.round(),
                        n.rect.width.round(),
                        n.rect.height.round(),
                      ],
                      if (n.intent != null) 'intent': n.intent,
                    },
                  )
                  .toList(),
        };
      case 'tap':
        final t = _target(a);
        final kind = (a['kind'] as String?) ?? 'tap';
        switch (kind) {
          case 'double':
            await _pointer.doubleTap(t.at);
          case 'long':
            await _pointer.longPress(t.at);
          case 'secondary':
            await _pointer.secondaryTap(t.at);
          default:
            await _pointer.tap(t.at);
        }
        return await _after({
          'at': _pt(t.at),
          if (t.node != null) 'node': t.node!.id,
        });
      case 'drag':
        final pts = [
          for (final p in (a['points'] as List)) _target({'target': p}).at,
        ];
        if (pts.length < 2) throw _Fail('drag needs at least two points');
        await _pointer.drag(
          pts,
          Duration(milliseconds: (a['ms'] as num?)?.toInt() ?? 300),
          buttons: a['secondary'] == true
              ? kSecondaryMouseButton
              : kPrimaryButton,
        );
        return await _after({'from': _pt(pts.first), 'to': _pt(pts.last)});
      case 'scroll':
        final t = _target(a);
        _pointer.scroll(
          t.at,
          Offset(
            (a['dx'] as num?)?.toDouble() ?? 0,
            (a['dy'] as num?)?.toDouble() ?? 0,
          ),
        );
        return await _after({'at': _pt(t.at)});
      case 'type':
        final ok = enterText(
          a['text'] as String? ?? '',
          replace: a['replace'] == true,
        );
        if (!ok) throw _Fail('no focused text field; tap one first');
        return await _after({});
      case 'key':
        try {
          await sendKey(
            a['chord'] as String,
            down: a['down'] != false,
            up: a['up'] != false,
          );
        } on FormatException catch (e) {
          throw _Fail(e.message);
        }
        return await _after({});
      case 'submit':
        return await _after({'action': _submit()});
      case 'back':
        // What the platform back button or gesture does: the navigator pops.
        // On the root route this asks the app to exit, as the platform would.
        await ServicesBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
              SystemChannels.navigation.name,
              SystemChannels.navigation.codec.encodeMethodCall(
                const MethodCall('popRoute'),
              ),
              null,
            );
        return await _after({});
      case 'act':
        final id = _target(a, needNode: true).node!.id;
        final act = ui.SemanticsAction.values
            .where((x) => x.name == a['action'])
            .firstOrNull;
        if (act == null) {
          throw _Fail('unknown semantics action "${a['action']}"');
        }
        final owner =
            RendererBinding.instance.renderViews.first.owner!.semanticsOwner!;
        owner.performAction(id, act, a['args']);
        return await _after({'node': id});
      case 'intent':
        return await _after({
          'invoked': _invokeIntent(a['name'] as String? ?? ''),
        });
      case 'shot':
        Rect? r;
        if (a['target'] != null) r = _target(a, needNode: true).node!.rect;
        return await screenshot(
          rect: r,
          scale: (a['scale'] as num?)?.toDouble() ?? 1,
        );
      case 'wait':
        return await _wait(a);
      case 'errors':
        return {'lines': _rec.drain()};
      case 'stats':
        return _rec.drainStats();
    }
    throw _Fail('unknown command "$name"');
  }

  List<double> _pt(Offset o) => [o.dx.roundToDouble(), o.dy.roundToDouble()];

  AgentSnapshot _snapshot({bool compact = true}) {
    final s = AgentSnapshot.take(compact: compact);
    if (s == null) {
      throw _Fail(
        'no semantics tree yet (is the app drawn, and semantics not disabled?)',
      );
    }
    return s;
  }

  Future<Map<String, Object?>> _after(Map<String, Object?> out) async {
    final idle = _settle == Duration.zero ? isIdle() : await waitIdle(_settle);
    return {...out, 'idle': idle};
  }

  List<AgentNode> _find(AgentSnapshot snap, String text, {String? role}) {
    final q = text.toLowerCase();
    final exact = <AgentNode>[], part = <AgentNode>[];
    final byIdentifier = text.startsWith('#');
    snap.root.visit((n) {
      if (role != null && n.role != role) return;
      if (byIdentifier) {
        if (n.identifier == text.substring(1)) exact.add(n);
        return;
      }
      final fields = [
        n.label,
        n.value,
        n.hint,
        n.identifier,
        n.tooltip,
        n.intent ?? '',
      ];
      if (q.isEmpty) {
        part.add(n);
      } else if (fields.any((f) => f.toLowerCase() == q)) {
        exact.add(n);
      } else if (fields.any((f) => f.toLowerCase().contains(q))) {
        part.add(n);
      }
    });
    return [...exact, ...part];
  }

  /// A node id, `x,y` point, or label text -> where to act.
  ({Offset at, AgentNode? node}) _target(
    Map<String, Object?> a, {
    bool needNode = false,
  }) {
    final raw = a['target'];
    if (raw is List && raw.length == 2 && raw.every((e) => e is num)) {
      if (needNode) throw _Fail('this command needs a node, not a point');
      return (
        at: Offset((raw[0] as num).toDouble(), (raw[1] as num).toDouble()),
        node: null,
      );
    }
    final s = '$raw'.trim();
    final snap = _snapshot();
    final id = int.tryParse(s);
    if (id != null) {
      final n = snap.byId[id];
      if (n == null) {
        throw _Fail(
          'no node with id $id (ids change when the tree is rebuilt; run tree again)',
        );
      }
      return (at: _tapPointOf(n), node: n);
    }
    final pt = RegExp(r'^@?(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)$').firstMatch(s);
    if (pt != null && !needNode) {
      return (
        at: Offset(double.parse(pt.group(1)!), double.parse(pt.group(2)!)),
        node: null,
      );
    }
    var hits = _find(snap, s, role: a['role'] as String?);
    final exact = hits
        .where(
          (n) => [
            n.label,
            n.value,
            n.hint,
            n.identifier,
            n.tooltip,
            n.intent ?? '',
          ].any((f) => f.toLowerCase() == s.toLowerCase()),
        )
        .toList();
    if (exact.isNotEmpty) hits = exact;
    final acting = hits
        .where((n) => n.actions.contains('tap') || n.role == 'textfield')
        .toList();
    if (acting.isNotEmpty) hits = acting;
    if (hits.isEmpty) throw _Fail('nothing matches "$s"');
    // A control often yields two nodes with one rect and one label (an
    // explicit Semantics plus the gesture detector's own); they are one
    // target, so keep the more specific role.
    const generic = {'clickable', 'group'};
    final seen = <String, AgentNode>{};
    for (final n in hits) {
      final k = '${n.rect}|${n.label}';
      final old = seen[k];
      if (old == null ||
          (generic.contains(old.role) && !generic.contains(n.role))) {
        seen[k] = n;
      }
    }
    hits = seen.values.toList();
    final index = (a['index'] as num?)?.toInt();
    if (hits.length > 1 && index == null) {
      throw _Fail(
        '"$s" matches ${hits.length} nodes; pass an id or --index',
        candidates: [
          for (final n in hits.take(10))
            '[${n.id}] ${n.role} "${n.label}" @${n.rect.left.round()},${n.rect.top.round()}',
        ],
      );
    }
    final n = hits[index ?? 0];
    return (at: _tapPointOf(n), node: n);
  }

  /// The rect centre, or the `tapPoint` of the `BbPart` with this identifier
  /// (for shapes whose centre is not on the shape).
  Offset _tapPointOf(AgentNode n) {
    if (n.identifier.isNotEmpty) {
      Offset? found;
      void walk(Element e) {
        if (found != null) return;
        if (e.widget.runtimeType.toString() == 'BbParts') {
          final box = e.renderObject;
          if (box is RenderBox && box.hasSize) {
            for (final p in (e.widget as dynamic).parts as Iterable) {
              final pt = (p as dynamic).tapPoint as Offset?;
              if (pt != null && (p as dynamic).identifier == n.identifier) {
                found = box.localToGlobal(pt);
                return;
              }
            }
          }
        }
        e.visitChildren(walk);
      }

      final root = WidgetsBinding.instance.rootElement;
      if (root != null) walk(root);
      if (found != null) return found!;
    }
    return n.rect.center;
  }

  /// What Enter does on a real keyboard with an IME: runs the text input
  /// action the focused field declares.
  String _submit() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    final state = ctx?.findAncestorStateOfType<EditableTextState>();
    if (state == null) throw _Fail('no focused text field');
    final w = state.widget;
    final action =
        w.textInputAction ??
        (w.maxLines == 1 ? TextInputAction.done : TextInputAction.newline);
    state.performAction(action);
    return '$action';
  }

  String _invokeIntent(String name) {
    final root = WidgetsBinding.instance.rootElement;
    Element? found;
    Intent? intent;
    void walk(Element e) {
      if (found != null) return;
      if (e.widget.runtimeType.toString() == 'ControlMark') {
        final i = (e.widget as dynamic).intent as Intent?;
        if (i != null && i.runtimeType.toString() == name) {
          found = e;
          intent = i;
          return;
        }
      }
      e.visitChildren(walk);
    }

    if (root != null) walk(root);
    if (found == null) {
      throw _Fail('no bb_ui control on stage carries an intent named "$name"');
    }
    final r = Actions.maybeInvoke<Intent>(found!, intent!);
    return r == null ? 'invoked (no result)' : 'invoked ($r)';
  }

  Future<Map<String, Object?>> _wait(Map<String, Object?> a) async {
    final timeout = Duration(
      milliseconds: (a['timeout'] as num?)?.toInt() ?? 5000,
    );
    final end = DateTime.now().add(timeout);
    final label = a['label'] as String?;
    final role = a['role'] as String?;
    final gone = a['gone'] == true;
    if (label == null && role == null) {
      final ok = await waitIdle(timeout);
      return {'idle': ok};
    }
    while (true) {
      final snap = AgentSnapshot.take();
      final hit = snap == null
          ? <AgentNode>[]
          : _find(snap, label ?? '', role: role);
      if (gone ? hit.isEmpty : hit.isNotEmpty) {
        return {
          'found': !gone,
          if (hit.isNotEmpty) 'id': hit.first.id,
          'idle': isIdle(),
        };
      }
      if (DateTime.now().isAfter(end)) {
        throw _Fail(
          'timeout after ${timeout.inMilliseconds} ms waiting for ${gone ? 'absence of ' : ''}${label ?? role}',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }
}

class _Fail implements Exception {
  _Fail(this.message, {this.candidates});
  final String message;
  final List<String>? candidates;
}
