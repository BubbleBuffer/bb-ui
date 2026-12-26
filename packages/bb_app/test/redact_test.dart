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
          'GET /x?code=[redacted]&name=pc&api_key=[redacted]#token=[redacted]',
      '/x?mykey=a&client-secret=b&sig=c&keyboard=us':
          '/x?mykey=[redacted]&client-secret=[redacted]&sig=[redacted]'
          '&keyboard=us',
      'https://ann:pw1@host.example/p': 'https://[redacted]@host.example/p',
      // Headers.
      'sent bearer   abc.d-1 ok': 'sent Bearer [redacted] ok',
      'Authorization: Bearer abc.d-1 end':
          'Authorization: Bearer [redacted] end',
      'a\nauthorization: Basic dXNlcg== x\nb':
          'a\nauthorization: [redacted]\nb',
      'Authorization=Digest u="a", r="b"': 'Authorization=[redacted]',
      // Pairs in free text.
      'login password=hunter22 ok': 'login password=[redacted] ok',
      'failed: passphrase: correct-horse': 'failed: passphrase: [redacted]',
      "secret='two words' next": 'secret=[redacted] next',
      'apikey=abc accessToken=def': 'apikey=[redacted] accessToken=[redacted]',
      'the pairing key Zk3-9f is set': 'the pairing key [redacted] is set',
      // JSON.
      '{"token":"a\\"b","name":"pc"}': '{"token":"[redacted]","name":"pc"}',
      '{"pairing_code": 123456}': '{"pairing_code": "[redacted]"}',
      '{"code": 500, "n": {"code": 5000}}':
          '{"code": 500, "n": {"code": "[redacted]"}}',
      '{"a":{"b":{"token":"x"}},"keys":{"c":{"d":1},"e":"f"},"g":1}':
          '{"a":{"b":{"token":"[redacted]"}},"keys":"[redacted]","g":1}',
      // Exit and status codes stay, longer ones may be for pairing.
      'exit code: 3, status_code=404. code=-1':
          'exit code: 3, status_code=404. code=-1',
      'code: 1234 code=12a code=123 456 pairing_code=123':
          'code: [redacted] code=[redacted] code=[redacted] 456 '
          'pairing_code=[redacted]',
      '{"keys": ["a1","b2"], "n": 1}': '{"keys": "[redacted]", "n": 1}',
      // Opaque runs.
      'hash $hex done': 'hash [redacted] done',
      'b64 $base64== end': 'b64 [redacted-blob] end',
      'at $frame': isNot(contains('account_page')),
      // Not secrets.
      for (final plain in [
        'keyboard=us keyframe: 2 keyCode=65 device_key_id=7',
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
        redactText(text, secrets: ['hunter', 'hunter two', 'abc', ' ']);
    expect(clean('a hunter two b hunter'), 'a [redacted] b [redacted]');
    expect(clean('password=hunter two'), 'password=[redacted]');
    expect(clean('abc'), 'abc', reason: 'too short to blot out');
  });

  test('writes the home folder as ~, only as a whole folder', () {
    const home = r'C:\Users\Ann';
    expect(
      redactText(r'C:\Users\Ann\a c:/users/ann/b C:\\Users\\Ann.', home: home),
      r'~\a ~/b ~.',
    );
    for (final other in ['C:/Users/Anna/x', 'C:/Users/Ann.old/x']) {
      expect(redactText(other, home: home), other);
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
