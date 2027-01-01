import 'dart:io';

import 'package:test/test.dart';

import '../tool/contract.dart';

void main() {
  test('a parameter the web part neither reads nor refuses is named, as is a part without a scenario', () async {
    final dir = Directory.systemTemp.createTempSync('contract-case');
    addTearDown(() => dir.deleteSync(recursive: true));
    void write(String path, String source) => File('${dir.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(source);
    write('lib/thing.dart', '''
import 'package:flutter/widgets.dart';

class Thing extends StatelessWidget {
  const Thing({super.key, required this.label, this.gap = 0, this.onPick});
  final String label;
  final double gap;
  final void Function()? onPick;

  @override
  Widget build(BuildContext context) => Text(label);
}
''');
    write('lib/thing.web.dart', '''
import 'package:flutter/widgets.dart';

import 'thing.dart';

Widget webThing(BuildContext context, Thing thing) {
  if (thing.onPick != null) throw UnsupportedError('Thing.onPick is not on the web');
  return Text(thing.label);
}
''');
    Directory('${dir.path}/scenarios').createSync();

    final result = await contract(
      packages: {'kit': '${dir.path}/lib'},
      repo: '../..',
      scenarios: '${dir.path}/scenarios',
    );

    expect(result.failures, [
      'Thing.gap: packages/kit/lib/thing.web.dart neither reads nor refuses it',
      'Thing: no scenario; add parity/scenarios/Thing.json',
    ]);
    expect(result.parts, ['Thing: 1 read; refused onPick']);
  });
}
