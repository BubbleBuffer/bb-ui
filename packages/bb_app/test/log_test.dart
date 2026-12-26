import 'package:bb_app/bb_app.dart';
import 'package:bb_app/error_hooks.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keeps the newest lines and errors, cut to length', () {
    final log = LogBuffer(maxLines: 2, maxErrors: 1, maxLength: 4);
    log.add('one\n\ntwo\nthree');
    log.addError('first', null, source: 'test');
    log.addError('last', null, source: 'test');
    expect(log.lines.map((l) => l.text), ['two', 'thre...']);
    expect(log.errors.single.error, 'last');
    expect(log.errors.single.stack, isEmpty);
  });

  test('redacts on the way in, for the buffer and the sink', () {
    final sent = <LogLine>[];
    final log = LogBuffer(home: '/home/ann', sink: sent.add)
      ..addSecret('hunter two');
    log.add('opened /home/ann/a with hunter two');
    log.addError(
      StateError('token=abc'),
      StackTrace.fromString('#0 f (/home/ann/a.dart)'),
      source: 'test',
    );
    expect(log.lines.single.text, 'opened ~/a with [redacted]');
    expect(log.errors.single.error, 'Bad state: token=[redacted]');
    expect(log.errors.single.stack, '#0 f (~/a.dart)');
    expect(sent, [...log.lines, ...log.errors]);
  });

  test('a sink that fails or logs does not disturb the caller', () {
    late final LogBuffer log;
    log = LogBuffer(
      sink: (_) {
        log.add('from the sink');
        throw StateError('disk full');
      },
    );
    log.add('hello');
    log.add('again');
    expect(log.lines.map((l) => l.text), [
      'hello',
      'from the sink',
      'again',
      'from the sink',
    ]);
  });

  group('error hooks', () {
    final flutterBefore = FlutterError.onError;
    final platformBefore = PlatformDispatcher.instance.onError;
    tearDown(() {
      FlutterError.onError = flutterBefore;
      PlatformDispatcher.instance.onError = platformBefore;
    });

    test('record once and call the handler that was there', () {
      final flutterSeen = <Object>[], platformSeen = <Object>[];
      FlutterError.onError = (d) => flutterSeen.add(d.exception);
      PlatformDispatcher.instance.onError = (e, _) {
        platformSeen.add(e);
        return true;
      };
      final log = LogBuffer();
      installErrorHooks(log.addError);
      installErrorHooks(log.addError);

      FlutterError.onError!(const FlutterErrorDetails(exception: 'f'));
      final handled = PlatformDispatcher.instance.onError!(
        'p',
        StackTrace.empty,
      );

      expect(log.errors.map((e) => '${e.source} ${e.error}'), [
        'flutter f',
        'platform p',
      ]);
      expect(flutterSeen, ['f']);
      expect(platformSeen, ['p']);
      expect(handled, isTrue, reason: 'the previous handler decides');
    });

    test('a recorder that fails does not hide the error', () {
      final seen = <Object>[];
      FlutterError.onError = (d) => seen.add(d.exception);
      PlatformDispatcher.instance.onError = null;
      installErrorHooks((_, _, {required source}) => throw StateError('log'));
      FlutterError.onError!(const FlutterErrorDetails(exception: 'f'));
      expect(seen, ['f']);
      expect(
        PlatformDispatcher.instance.onError!('p', StackTrace.empty),
        isFalse,
      );
    });
  });
}
