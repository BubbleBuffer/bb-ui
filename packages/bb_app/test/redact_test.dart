// Every value below is made up.

import 'package:bb_app/bb_app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final hex = 'ab12' * 16;
  final base64 = 'Zm9v/YmFy+' * 5;
  const frame =
      '#0 Foo.bar (package:some_app/src/screens/settings/account_page.dart:1:2)';

  test('takes each kind of secret out and leaves the rest', () {
    final table = {
      // URLs.
      'GET /x?code=123456&name=pc&api_key=a.b#token=zz':
          'GET /x?code=[redacted]&name=pc&api_key=[redacted]',
      "?token=ab'cdef&n=1": '?token=[redacted]&n=1',
      '/a?next=/b?token=ab;cd,ef)gh&n=1': '/a?next=/b?token=[redacted]&n=1',
      '?token=Bearer abcdef': '?token=[redacted] [redacted]',
      '?key_id=a1&KEYCODE=65&my_key_code=6&code=404&secret=':
          '?key_id=[redacted]&KEYCODE=[redacted]&my_key_code=[redacted]'
          '&code=404&secret=',
      '/x?mykey=a&client-secret=b&sig=c&keyboard=us':
          '/x?mykey=[redacted]&client-secret=[redacted]&sig=[redacted]'
          '&keyboard=[redacted]',
      'https://ann:pw1@host.example/p': 'https://[redacted]@host.example/p',
      // Headers.
      'sent bearer   abc.d-1 ok': 'sent bearer   [redacted] ok',
      'myBearer abcdef': 'myBearer [redacted]',
      'Authorization: Bearer abc.d-1 end': 'Authorization: [redacted]',
      'Authorization: [redacted] abc': 'Authorization: [redacted]',
      'a\nauthorization: Basic dXNlcg== x\nb':
          'a\nauthorization: [redacted]\nb',
      'Authorization=Digest u="a", r="b"': 'Authorization=[redacted]',
      // Pairs in free text.
      'login password=hunter22 ok': 'login password=[redacted] ok',
      'failed: passphrase: correct-horse': 'failed: passphrase: [redacted]',
      "secret='two words' next": 'secret=[redacted] next',
      'apikey=abc accessToken=def': 'apikey=[redacted] accessToken=[redacted]',
      'passWord=a toKen: b sEcret=c to_ken=d':
          'passWord=[redacted] toKen: [redacted] sEcret=[redacted] '
          'to_ken=[redacted]',
      'keyCode=65 key_code: 6 key.frame=a keycode=65 device_key_id=7':
          'keyCode=[redacted] key_code: [redacted] key.frame=[redacted] '
          'keycode=[redacted] device_key_id=[redacted]',
      'password="two words\nnext': 'password=[redacted]\nnext',
      '--token=a -token=b _token: c .token=d 2fa_token=e --api-key=f':
          '--token=[redacted] -token=[redacted] _token: [redacted] '
          '.token=[redacted] 2fa_token=[redacted] --api-key=[redacted]',
      'x _authToken: a SSHKey=b deviceSSHKey: c api_key2=d sshkey=e':
          'x _authToken: [redacted] SSHKey=[redacted] '
          'deviceSSHKey: [redacted] api_key2=[redacted] '
          'sshkey=[redacted]',
      'run --token abc --api-key a,b --password "a b" --secret -v':
          'run --token [redacted] --api-key [redacted] '
          '--password [redacted] --secret -v',
      'token=[redacted]abc, n=1': 'token=[redacted], n=1',
      'the pairing key Zk3-9f is set': 'the pairing key [redacted] is set',
      // JSON.
      '{"token":"a\\"b","name":"pc"}': '{"token":"[redacted]","name":"pc"}',
      r'{"b":"{\"token\":\"a b\",\"n\":1}"}':
          r'{"b":"{\"token\":\"[redacted]\",\"n\":1}"}',
      '{"key": [a", "token":"b}c"}': '{"key": "[redacted]"}',
      '{"token":"a={"key":["b","c"]}"}':
          '{"token":"[redacted]"key":"[redacted]"}"}',
      '{"pairing_code": 123456}': '{"pairing_code": "[redacted]"}',
      '{"code": 500, "n": {"code": 5000}}':
          '{"code": 500, "n": {"code": "[redacted]"}}',
      '{"a":{"b":{"token":"x"}},"keys":{"c":{"d":1},"e":"f"},"g":1}':
          '{"a":{"b":{"token":"[redacted]"}},"keys":"[redacted]","g":1}',
      // Exit and status codes stay, longer ones may be for pairing.
      'exit code: 3, status_code=404. code=-1':
          'exit code: 3, status_code=404. code=-1',
      'code: 1234 code=12a code=123 456 pairing_code=123':
          'code: [redacted] code=[redacted] code=[redacted] '
          'pairing_code=[redacted]',
      '{"keys": ["a1","b2"], "n": 1}': '{"keys": "[redacted]", "n": 1}',
      // Opaque runs.
      'hash $hex done': 'hash [redacted] done',
      'b64 $base64== end': 'b64 [redacted-blob] end',
      'at $frame': isNot(contains('account_page')),
      // Not secrets.
      for (final plain in [
        'keyboard=us keyframe: 2',
        'at 12:30 --port=80 --keyboard=de --code 3 --name ann',
        'at /usr/lib/some_app/main.dart:12:3 (exit code: 3)',
        'Connected in 120 ms (h264, 1920x1080), sha 0123456789abcdef',
      ])
        plain: plain,
    };
    for (final MapEntry(key: text, value: expected) in table.entries) {
      final out = redactText(text);
      expect(out, expected);
      // Text is redacted when logged and again when reported.
      expect(redactText(out), out);
    }
  });

  test('keepPaths keeps long paths and still takes blobs', () {
    expect(redactText(frame, keepPaths: true), frame);
    expect(redactText('x' * 40, keepPaths: true), redactedBlob);
  });

  test('literal secrets go whole: longest first, before the other rules', () {
    String clean(String text) =>
        redactText(text, secrets: ['hunter', 'hunter two', 'token', ' ']);
    expect(clean('a hunter two b hunter'), 'a [redacted] b [redacted]');
    expect(clean('password=hunter two'), 'password=[redacted]');
    expect(clean('Authorization: hunter x'), 'Authorization: [redacted]');
    expect(clean('?q=hunter;token=abc'), '?q=[redacted];[redacted]=[redacted]');
    // One too short to blot out is a mistake, a blank one is not.
    expect(() => redactText('a', secrets: ['abc']), throwsAssertionError);
    expect(() => LogBuffer().addSecret('abc'), throwsAssertionError);
    LogBuffer().addSecret('');
  });

  test('writes the home folder as ~, only as a whole folder', () {
    const windows = r'C:\Users\Ann';
    const linux = '/home/ann';
    const spaced = r'C:\Users\Zoë B';
    for (final (home, text, expected) in [
      (
        windows,
        r'C:\Users\Ann\a c:/users/ann/b C:\\Users\\Ann.',
        r'~\a ~/b ~.',
      ),
      (
        windows,
        'at f (file:///C:/Users/Ann/x.dart:1:2)',
        'at f (file:///~/x.dart:1:2)',
      ),
      (windows, r'/C:/Users/Ann \\?\C:\Users\Ann\a', r'/~ \\?\~\a'),
      (windows, 'abC:/Users/Ann', 'ab~'),
      ('C:/Users/A\uD800', 'C:/Users/A\uD800/x', '~/x'),
      (windows, r'a\nC:\\Users\\Ann\\b', r'a\n~\\b'),
      (windows, '?path=%2FC%3A%5CUsers%5CAnn%5Ca', '?path=%2F~%5Ca'),
      (
        spaced,
        'file:///C:/Users/Zo%C3%AB%20B/x C:/Users/zoË b',
        'file:///~/x ~',
      ),
      (linux, 'file:///home/ann/x.dart /home/ann', 'file://~/x.dart ~'),
      ('/home/zoë b', 'file:///home/zo%c3%ab%20b/x', 'file://~/x'),
      for (final other in ['C:/Users/Anna/x', 'C:/Users/Ann.old/x'])
        (windows, other, other),
      (
        linux,
        '/home/anna file:///home/ann.old',
        '/home/anna file:///home/ann.old',
      ),
    ]) {
      expect(redactText(text, home: home), expected);
    }
    expect(redactText('/a/b', home: '/'), '/a/b');
  });

  test('fields: the name decides, and nested values are walked', () {
    expect(
      redactField('fields', {
        'apiKey': ['x', 'y'],
        'list': [
          {'ticket': 1},
          'Bearer abc',
        ],
        'code': 1,
        'loginCode': 1234,
        'ms': 42,
        'none': null,
        'uri': Uri.parse('https://h.example/?token=abc'),
        'stack': frame,
      }),
      {
        'apiKey': redacted,
        'list': [
          {'ticket': redacted},
          'Bearer [redacted]',
        ],
        'code': 1,
        'loginCode': redacted,
        'ms': 42,
        'none': null,
        'uri': 'https://h.example/?token=[redacted]',
        'stack': frame,
      },
    );
  });

  test('long lines stay fast', () {
    for (final part in [
      '?key=',
      'key=',
      '"key":1',
      '"key":{',
      'key="',
      r'\',
      ' ',
      'a ',
      '-_.1',
      '--token ',
      '/',
      'bearer ', //
    ]) {
      final watch = Stopwatch()..start();
      final line = part * (200000 ~/ part.length);
      redactText(line, home: r'C:\Users\Zoë B');
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)), reason: part);
    }
  });

  test('never throws', () {
    final loop = <Object?>[];
    loop.add(loop);
    expect(redactField('x', loop), isA<String>());
    expect(redactText('a', secrets: _Broken()), isNot('a'));
  });
}

class _Broken extends Iterable<String> {
  @override
  Iterator<String> get iterator => throw StateError('broken');
}
