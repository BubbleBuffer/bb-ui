import 'dart:io';

import 'package:bb_lints/platform_check.dart';
import 'package:test/test.dart';

void main() {
  late Directory app;

  void write(String path, String text) => File('${app.path}/$path')
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(text);

  setUp(() {
    app = Directory.systemTemp.createTempSync('bb_lints_platform');
    addTearDown(() => app.deleteSync(recursive: true));
  });

  test('reports system imports outside the platform folder only', () {
    write('lib/src/a.dart', "import 'dart:io';\nimport 'dart:async';");
    write('lib/b.dart', "export 'package:url_launcher/url_launcher.dart';");
    write(
      'lib/c.dart',
      "import 'stub.dart' if (dart.library.ffi) 'dart:ffi';\n"
          "import 'package:own_plugin/own_plugin.dart';\n"
          "import 'package:bb_ui/bb_ui.dart';\n"
          "const s = \"import 'dart:io';\";",
    );
    // Allowed places and generated files.
    for (final path in [
      'lib/platform/files.dart',
      'lib/src/platform/deep/files.dart',
      'lib/main.dart',
      'lib/main_phone.dart',
      'lib/src/model.g.dart',
      'test/a_test.dart',
    ]) {
      write(path, "import 'dart:io';");
    }
    write('lib/bridge.dart', "// Generated, do not edit.\nimport 'dart:ffi';");

    expect(platformImports(app, packages: {'own_plugin'}), {
      'lib/b.dart package:url_launcher/url_launcher.dart',
      'lib/c.dart dart:ffi',
      'lib/c.dart package:own_plugin/own_plugin.dart',
      'lib/src/a.dart dart:io',
    });
  });

  test('the exceptions file can only shrink', () {
    (int, String) check([List<String> flags = const []]) {
      final out = StringBuffer();
      return (runPlatformCheck([app.path, ...flags], out), '$out');
    }

    final list = File('${app.path}/platform-exceptions.txt');
    write('lib/a.dart', "import 'dart:io';");
    write('lib/b.dart', "import 'dart:io';");
    expect(check().$1, 1, reason: 'no exceptions yet');
    expect(check(['--update']).$1, 0, reason: 'the first run writes them');
    expect(check().$1, 0);

    // A fixed file leaves a stale line, and --update takes only that away.
    write('lib/a.dart', '');
    write('lib/new.dart', "import 'dart:ffi';");
    final (code, out) = check();
    expect(code, 1);
    expect(out, contains('stale exception: lib/a.dart dart:io'));
    expect(out, contains('no_platform_in_app: lib/new.dart dart:ffi'));
    write('platform-exceptions.txt', '# why\n${list.readAsStringSync()}');
    expect(check(['--update']).$1, 1, reason: 'the new import stays an error');
    expect(list.readAsStringSync(), '# why\nlib/b.dart dart:io\n');

    // A line added by hand shows against the previous list.
    write('old.txt', list.readAsStringSync());
    write(
      'platform-exceptions.txt',
      '${list.readAsStringSync()}lib/new.dart dart:ffi\n',
    );
    expect(check().$1, 0);
    final (grownCode, grown) = check(['--previous', '${app.path}/old.txt']);
    expect(grownCode, 1);
    expect(grown, contains('new exception: lib/new.dart dart:ffi'));
  });
}
