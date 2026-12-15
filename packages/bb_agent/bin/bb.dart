// Command-line client for the bb_agent bridge. Pure Dart, no Flutter: run it
// with `dart bin/bb.dart ...` or `dart run bb_agent:bb ...` (the journey runner
// is a package import, so the package config must exist: run `pub get`).
import 'dart:convert';
import 'dart:io';

import 'package:bb_agent/src/journey_run.dart';

import 'bb_attach.dart';

const _usage = '''
bb [--info FILE] <command> [args]

  ping
  tree [--json] [--full] [--changed]  UI outline: [id] role #identifier "label" @x,y WxH flags intent {actions}
  find <text|#identifier> [--role R]  nodes whose label/value/hint/intent match
  tap <id|#identifier|label|x,y> [--double|--long|--secondary] [--index N] [--role R]
  drag <p> <p> [<p>...] [--ms N] [--secondary]      p = id or x,y (logical px)
  scroll <id|x,y> <dx> <dy>
  type <text> [--replace]           into the focused text field
  key <chord> [--down|--up]         raw key event: ctrl+shift+s, enter, escape, f5 ...
  back                              the platform back: the navigator pops (the root route
                                    asks the app to exit)
  journey <file>... [--report F] [--screenshots D] [--budgets F]
                                    run journey files (docs/testing.md); exit 0 passed,
                                    1 a step failed, 2 usage or connection error
  submit                            the focused field's text input action (what Enter does
                                    with an IME: done/go/search/newline); `key enter` is raw
  act <id> <semantics-action>       tap, longPress, increase, scrollDown ...
  intent <IntentTypeName>           run a bb_ui control's Intent via Actions
  shot <file.png> [--node <id|#identifier|label>] [--scale N]
  wait [--idle] [--label T] [--id IDENT] [--role R] [--gone] [--timeout MS]
  errors                            framework errors and prints since last call
  stats                             frame timings since last call

Hot reload (debug builds only; needs the flutter tool on PATH or BB_FLUTTER):
  attach [--detach] [--app-dir DIR] [--target FILE] [--flutter PATH]
                                    start `flutter attach` for the app (keep it
                                    running, or --detach); run from the app dir
  reload                            hot reload: ok + ms, or the compile errors
  restart                           hot restart (state is lost)
  detach                            stop the attach daemon

The info file (port + token) comes from --info, BB_AGENT_INFO, or BB_AGENT.
''';

Future<void> main(List<String> argv) async {
  final args = List<String>.of(argv);
  String? info;
  final ii = args.indexOf('--info');
  if (ii >= 0) {
    info = args[ii + 1];
    args.removeRange(ii, ii + 2);
  }
  info ??=
      Platform.environment['BB_AGENT_INFO'] ?? Platform.environment['BB_AGENT'];
  if (args.isEmpty || args.first == '-h' || args.first == '--help') {
    stdout.write(_usage);
    return;
  }
  if (info == null || info.isEmpty) {
    stderr.writeln('no info file: pass --info FILE or set BB_AGENT_INFO');
    exit(2);
  }
  final Map<String, dynamic> cfg;
  try {
    cfg = jsonDecode(File(info).readAsStringSync()) as Map<String, dynamic>;
  } on Object catch (e) {
    stderr.writeln('cannot read the info file $info: $e');
    exit(2);
  }

  bool flag(String f) => args.remove(f);
  String? opt(String f) {
    final i = args.indexOf(f);
    if (i < 0) return null;
    final v = args[i + 1];
    args.removeRange(i, i + 2);
    return v;
  }

  final cmd = args.removeAt(0);
  if (cmd == 'journey') {
    final code = await runJourneyCli(args, HttpBridgeClient(cfg));
    await stdout.flush();
    exit(code);
  }
  if (cmd == 'attach') {
    await runAttach(info, cfg, args);
    return;
  }
  if (cmd == 'reload' || cmd == 'restart' || cmd == 'detach') {
    if (cfg['vmService'] == null) {
      stderr.writeln(
        'the app reports no VM service: hot reload needs a debug build',
      );
      exit(1);
    }
    exit(await sendAttach(info, cmd == 'detach' ? 'stop' : cmd));
  }
  final body = <String, Object?>{};
  Object? point(String s) {
    final m = RegExp(r'^@?(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)$').firstMatch(s);
    return m == null
        ? s
        : [double.parse(m.group(1)!), double.parse(m.group(2)!)];
  }

  String? outFile;
  switch (cmd) {
    case 'tap':
      body['kind'] = flag('--double')
          ? 'double'
          : flag('--long')
          ? 'long'
          : flag('--secondary')
          ? 'secondary'
          : 'tap';
      final i = opt('--index');
      if (i != null) body['index'] = int.parse(i);
      final r = opt('--role');
      if (r != null) body['role'] = r;
      body['target'] = point(args.join(' '));
    case 'drag':
      final ms = opt('--ms');
      if (ms != null) body['ms'] = int.parse(ms);
      body['secondary'] = flag('--secondary');
      body['points'] = [for (final a in args) point(a)];
    case 'scroll':
      body['target'] = point(args[0]);
      body['dx'] = double.parse(args[1]);
      body['dy'] = double.parse(args[2]);
    case 'type':
      body['replace'] = flag('--replace');
      body['text'] = args.join(' ');
    case 'key':
      final down = flag('--down'), up = flag('--up');
      body['down'] = !up || down;
      body['up'] = !down || up;
      body['chord'] = args.single;
    case 'act':
      body['target'] = args[0];
      body['action'] = args[1];
    case 'intent':
      body['name'] = args.single;
    case 'find':
      final r = opt('--role');
      if (r != null) body['role'] = r;
      body['text'] = args.join(' ');
    case 'tree':
      body['json'] = flag('--json');
      body['full'] = flag('--full');
      body['changed'] = flag('--changed');
    case 'shot':
      final sc = opt('--scale');
      if (sc != null) body['scale'] = double.parse(sc);
      final nd = opt('--node');
      if (nd != null) body['target'] = nd;
      outFile = args[0];
    case 'wait':
      flag('--idle');
      final l = opt('--label');
      if (l != null) body['label'] = l;
      final wid = opt('--id');
      if (wid != null) body['label'] = '#$wid';
      final r = opt('--role');
      if (r != null) body['role'] = r;
      final t = opt('--timeout');
      if (t != null) body['timeout'] = int.parse(t);
      body['gone'] = flag('--gone');
    case 'submit':
      break;
    case 'lifecycle':
      body['state'] = args.single;
    case 'ping' || 'errors' || 'stats' || 'back':
      break;
    default:
      stderr.write('unknown command "$cmd"\n$_usage');
      exit(2);
  }

  final client = HttpClient();
  try {
    final req = await client.postUrl(Uri.parse('${cfg['url']}/$cmd'));
    req.headers.set('x-bb-token', cfg['token'] as String);
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode(body));
    final res = await req.close();
    final bytes = await res.fold<List<int>>([], (a, b) => a..addAll(b));
    if (res.statusCode != 200) {
      stderr.writeln('error ${res.statusCode}: ${utf8.decode(bytes)}');
      exit(1);
    }
    if (outFile != null) {
      File(outFile).writeAsBytesSync(bytes);
      stdout.writeln('wrote $outFile (${bytes.length} bytes)');
      return;
    }
    final j = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    if (j['text'] is String) {
      stdout.write(j['text']);
    } else if (j['lines'] is List) {
      final l = (j['lines'] as List);
      stdout.writeln(l.isEmpty ? '(none)' : l.join('\n'));
    } else if (j['matches'] is List) {
      final m = j['matches'] as List;
      if (m.isEmpty) stdout.writeln('(no match)');
      for (final n in m) {
        stdout.writeln(
          '[${n['id']}] ${n['role']} "${n['label']}" @${(n['rect'] as List).join(',')}'
          '${n['intent'] != null ? ' intent=${n['intent']}' : ''}',
        );
      }
    } else {
      stdout.writeln(jsonEncode(j));
    }
  } finally {
    client.close();
  }
}
