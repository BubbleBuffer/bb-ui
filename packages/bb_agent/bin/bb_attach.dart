// Hot reload and restart for `bb`: a small local daemon around
// `flutter attach --machine`, so the flutter tool owns the incremental
// compile and the VM service calls. Pure dart:io.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Where the daemon records its own port and token: next to the info file.
String attachFileFor(String info) => '$info.attach.json';

/// `bb attach`: starts `flutter attach` for the app named by [cfg] and serves
/// reload/restart requests until stopped. Runs in the foreground; with
/// `--detach` it re-launches itself without a console and waits until ready.
Future<void> runAttach(
  String info,
  Map<String, dynamic> cfg,
  List<String> args,
) async {
  String? opt(String f) {
    final i = args.indexOf(f);
    if (i < 0) return null;
    final v = args[i + 1];
    args.removeRange(i, i + 2);
    return v;
  }

  final detach = args.remove('--detach');
  final appDir = opt('--app-dir') ?? Directory.current.path;
  final target = opt('--target');
  final flutter =
      opt('--flutter') ?? Platform.environment['BB_FLUTTER'] ?? 'flutter';
  final vm = cfg['vmService'] as String?;
  if (vm == null) {
    stderr.writeln(
      'bb attach: the app reports no VM service. Hot reload needs a debug '
      'build (release builds have none).',
    );
    exit(1);
  }
  final file = File(attachFileFor(info));

  if (detach) {
    if (file.existsSync()) file.deleteSync();
    final self = Platform.script.toFilePath();
    final child = await Process.start(Platform.resolvedExecutable, [
      self,
      '--info',
      info,
      'attach',
      '--app-dir',
      appDir,
      '--flutter',
      flutter,
      if (target != null) ...['--target', target],
    ], mode: ProcessStartMode.detachedWithStdio);
    unawaited(child.stdout.drain<void>());
    unawaited(child.stderr.drain<void>());
    final sw = Stopwatch()..start();
    while (sw.elapsed < const Duration(seconds: 120)) {
      if (file.existsSync()) {
        stdout.writeln('attached (daemon pid ${_attachPid(file)})');
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    stderr.writeln('bb attach: timed out waiting for flutter attach');
    exit(1);
  }

  if (file.existsSync()) file.deleteSync();
  final flutterArgs = [
    'attach',
    '-d',
    'windows',
    '--debug-url',
    vm,
    '--machine',
    if (target != null) ...['--target', target],
  ];
  final proc = await Process.start(
    flutter,
    flutterArgs,
    workingDirectory: appDir,
    // flutter is flutter.bat on Windows.
    runInShell: Platform.isWindows,
  );

  final pending = <int, Completer<Map<String, dynamic>>>{};
  final logs = <String>[];
  final started = Completer<void>();
  String? appId;
  var nextId = 1;

  void onLine(String line) {
    line = line.trim();
    if (!line.startsWith('[')) {
      // Plain tool output (not protocol): keep it for error reports.
      if (line.isNotEmpty) logs.add(line);
      return;
    }
    Object? j;
    try {
      j = jsonDecode(line);
    } on FormatException {
      return;
    }
    if (j is! List) return;
    for (final m in j) {
      if (m is! Map<String, dynamic>) continue;
      final ev = m['event'];
      final p = m['params'];
      if (ev == 'app.start' && p is Map) {
        appId = p['appId'] as String?;
      } else if (ev == 'app.started') {
        if (!started.isCompleted) started.complete();
      } else if (ev == 'app.log' && p is Map) {
        logs.add('${p['log']}'.trimRight());
      } else if (ev == 'daemon.logMessage' && p is Map) {
        logs.add('${p['message']}'.trimRight());
      } else if (ev == 'app.stop') {
        if (!started.isCompleted) started.completeError('app stopped');
      } else if (m['id'] is int) {
        pending.remove(m['id'])?.complete(m);
      }
    }
  }

  proc.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen(onLine);
  proc.stderr
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((l) => logs.add(l.trimRight()));
  unawaited(
    proc.exitCode.then((c) {
      if (file.existsSync()) file.deleteSync();
      stderr.writeln('flutter attach exited ($c)');
      exit(c == 0 ? 0 : 1);
    }),
  );

  try {
    await started.future.timeout(const Duration(seconds: 120));
  } on Object catch (e) {
    stderr.writeln('bb attach: flutter attach did not start the app ($e)');
    stderr.writeln(logs.join('\n'));
    proc.kill();
    exit(1);
  }

  Future<Map<String, Object?>> restart(bool full) async {
    final id = nextId++;
    final done = Completer<Map<String, dynamic>>();
    pending[id] = done;
    logs.clear();
    final sw = Stopwatch()..start();
    proc.stdin.writeln(
      jsonEncode([
        {
          'id': id,
          'method': 'app.restart',
          'params': {
            'appId': appId,
            'fullRestart': full,
            'pause': false,
            'reason': 'bb',
          },
        },
      ]),
    );
    final res = await done.future.timeout(
      const Duration(minutes: 2),
      onTimeout: () => {'error': 'timed out waiting for flutter'},
    );
    sw.stop();
    final r = res['result'];
    final code = r is Map ? r['code'] : null;
    final ok = res['error'] == null && code == 0;
    return {
      'ok': ok,
      'ms': sw.elapsedMilliseconds,
      'message': r is Map ? r['message'] : res['error'],
      'log': List<String>.of(logs),
    };
  }

  final token = base64Url.encode([
    for (var i = 0; i < 24; i++) Random.secure().nextInt(256),
  ]);
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  var busy = false;
  server.listen((req) async {
    Future<void> reply(int code, Object body) async {
      req.response.statusCode = code;
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(body));
      await req.response.close();
    }

    if (req.headers.value('x-bb-token') != token ||
        req.headers.value('origin') != null) {
      await reply(401, {'error': 'unauthorized'});
      return;
    }
    final cmd = req.uri.pathSegments.isEmpty ? '' : req.uri.pathSegments.first;
    if (cmd == 'stop') {
      await reply(200, {'ok': true});
      proc.stdin.writeln(
        jsonEncode([
          {
            'id': nextId++,
            'method': 'app.detach',
            'params': {'appId': appId},
          },
        ]),
      );
      Timer(const Duration(seconds: 2), () {
        proc.kill();
        exit(0);
      });
      return;
    }
    if (cmd != 'reload' && cmd != 'restart') {
      await reply(404, {'error': 'unknown command $cmd'});
      return;
    }
    if (busy) {
      await reply(409, {'error': 'a reload is already running'});
      return;
    }
    busy = true;
    try {
      await reply(200, await restart(cmd == 'restart'));
    } finally {
      busy = false;
    }
  });

  final tmp = File('${file.path}.tmp');
  tmp.writeAsStringSync(
    jsonEncode({'port': server.port, 'token': token, 'pid': pid}),
  );
  tmp.renameSync(file.path);
  stdout.writeln('attached (daemon pid $pid)');
  await Completer<void>().future;
}

int? _attachPid(File f) {
  try {
    return (jsonDecode(f.readAsStringSync()) as Map)['pid'] as int?;
  } on Object {
    return null;
  }
}

/// `bb reload` / `bb restart` / `bb detach`: asks the daemon; returns the exit
/// code.
Future<int> sendAttach(String info, String cmd) async {
  final f = File(attachFileFor(info));
  if (!f.existsSync()) {
    stderr.writeln(
      'not attached: run `bb attach` first (debug build only; a release or '
      'profile build has no hot reload)',
    );
    return 1;
  }
  final cfg = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  final client = HttpClient();
  try {
    final req = await client.postUrl(
      Uri.parse('http://127.0.0.1:${cfg['port']}/$cmd'),
    );
    req.headers.set('x-bb-token', cfg['token'] as String);
    req.write('{}');
    final res = await req.close();
    final text = await utf8.decodeStream(res);
    if (res.statusCode != 200) {
      stderr.writeln('error ${res.statusCode}: $text');
      return 1;
    }
    if (cmd == 'stop') {
      stdout.writeln('detached');
      return 0;
    }
    final j = jsonDecode(text) as Map<String, dynamic>;
    final what = cmd == 'reload' ? 'reload' : 'restart';
    if (j['ok'] == true) {
      stdout.writeln('$what ok ${j['ms']} ms');
      return 0;
    }
    stderr.writeln('$what failed after ${j['ms']} ms');
    final msg = '${j['message'] ?? ''}'.trim();
    if (msg.isNotEmpty) stderr.writeln(msg);
    for (final l in (j['log'] as List)) {
      stderr.writeln(l);
    }
    return 1;
  } on SocketException {
    stderr.writeln('the attach daemon is gone: run `bb attach` again');
    return 1;
  } finally {
    client.close();
  }
}
