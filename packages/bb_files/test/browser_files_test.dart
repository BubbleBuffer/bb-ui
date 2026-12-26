// Run with: dart test -p chrome test/browser_files_test.dart
@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:bb_files/bb_files.dart';
import 'package:bb_files/system.dart';
import 'package:test/test.dart';
import 'package:web/web.dart';

void main() {
  // Stands in for the person: gets the clicked input or link instead of the
  // browser.
  late void Function(HTMLElement clicked) person;
  final onClick = ((Event event) {
    event.preventDefault();
    person(event.target! as HTMLElement);
  }).toJS;
  setUp(() => document.addEventListener('click', onClick, true.toJS));
  tearDown(() => document.removeEventListener('click', onClick, true.toJS));

  test('a picked file has its name, size and contents, and no path', () async {
    final bytes = Uint8List(2500000)..[2400000] = 7;
    late String accept;
    person = (clicked) {
      final input = clicked as HTMLInputElement;
      accept = input.accept;
      final transfer = DataTransfer();
      transfer.items.add(File([bytes.toJS].toJS, 'a.md'));
      input
        ..files = transfer.files
        ..dispatchEvent(Event('change'));
    };
    final file = (await systemFiles.pick(
      kinds: [
        const FileKind('Notes', ['md', 'markdown']),
        FileKind.images,
      ],
    ))!;
    expect(accept, '.md,.markdown,image/*');
    expect((file.name, file.size, file.path), ('a.md', bytes.length, null));
    expect(await file.readAll(), bytes);
    final pieces = await file.openRead().toList();
    expect(pieces.length, greaterThan(1));
    expect(pieces.expand((p) => p), bytes);
    expect(document.querySelector('input'), isNull);
  });

  test('cancelled is null or empty', () async {
    person = (clicked) => clicked.dispatchEvent(Event('cancel'));
    expect(await systemFiles.pick(), isNull);
    expect(await systemFiles.pickMany(), isEmpty);
  });

  test('save downloads the bytes under the name', () async {
    late HTMLAnchorElement link;
    person = (clicked) => link = clicked as HTMLAnchorElement;
    final saved = await systemFiles.save(
      'a',
      Uint8List.fromList([1, 2, 3]),
      kind: const FileKind('Notes', ['md']),
    );
    expect(saved!.path, isNull);
    expect(link.download, 'a.md');
    final response = await window.fetch(link.href.toJS).toDart;
    final body = (await response.arrayBuffer().toDart).toDart.asUint8List();
    expect(body, [1, 2, 3]);
  });

  test('there is no folder to pick', () {
    expect(systemFiles.pickFolder, isNull);
  });
}
