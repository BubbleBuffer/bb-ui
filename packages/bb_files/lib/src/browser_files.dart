// The browser's file input and download. Only package:web and dart:js_interop,
// so this also runs without Flutter's web engine.

import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart';

import 'files.dart';

final Files systemFiles = BrowserFiles();

class BrowserFiles implements Files {
  static const _pieceSize = 1024 * 1024;

  /// How long the browser has to start a download before its data is dropped.
  static const _downloadStart = Duration(minutes: 1);

  @override
  Future<PickedFile?> pick({
    List<FileKind> kinds = const [],
    String? confirm,
  }) async => (await _ask(kinds, multiple: false)).firstOrNull;

  @override
  Future<List<PickedFile>> pickMany({
    List<FileKind> kinds = const [],
    String? confirm,
  }) => _ask(kinds, multiple: true);

  Future<List<PickedFile>> _ask(
    List<FileKind> kinds, {
    required bool multiple,
  }) {
    return guardFiles(dialogFailed, () async {
      final input = HTMLInputElement()
        ..type = 'file'
        ..multiple = multiple
        ..accept = [
          for (final kind in kinds)
            if (kind == FileKind.images)
              'image/*'
            else
              for (final e in kind.extensions) '.$e',
        ].join(',');
      input.style.display = 'none';
      final answered = Completer<void>();
      final onAnswer = ((Event _) {
        if (!answered.isCompleted) answered.complete();
      }).toJS;
      input
        ..addEventListener('change', onAnswer)
        ..addEventListener('cancel', onAnswer);
      // Some browsers forget an input that is not in the page.
      document.body!.append(input);
      try {
        input.click();
        await answered.future;
        final files = input.files;
        return [
          for (var i = 0; i < (files?.length ?? 0); i++)
            _picked(files!.item(i)!),
        ];
      } finally {
        input.remove();
      }
    });
  }

  PickedFile _picked(File file) => PickedFile(
    name: file.name,
    size: file.size,
    readAll: () => _bytes(file),
    openRead: () async* {
      for (var at = 0; at < file.size; at += _pieceSize) {
        yield await _bytes(
          file.slice(at, math.min(at + _pieceSize, file.size)),
        );
      }
    },
  );

  Future<Uint8List> _bytes(Blob blob) async =>
      (await blob.arrayBuffer().toDart).toDart.asUint8List();

  @override
  Future<SavedFile?> save(
    String name,
    Uint8List bytes, {
    FileKind? kind,
    String? confirm,
  }) => guardFiles(saveFailed, () async {
    final url = URL.createObjectURL(
      Blob(
        [bytes.toJS].toJS,
        BlobPropertyBag(type: 'application/octet-stream'),
      ),
    );
    final link = HTMLAnchorElement()
      ..href = url
      ..download = withExtension(name, kind);
    document.body!.append(link);
    link
      ..click()
      ..remove();
    Timer(_downloadStart, () => URL.revokeObjectURL(url));
    return const SavedFile();
  });

  @override
  Null get pickFolder => null;
}
