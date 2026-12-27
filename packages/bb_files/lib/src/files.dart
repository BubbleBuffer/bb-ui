import 'dart:typed_data';

/// The person's files, through the system's own dialogs.
///
/// Every method throws a [FilesException] when the dialog or the file fails.
abstract interface class Files {
  /// Asks for one file; null when cancelled. [kinds] is what the dialog offers,
  /// empty for any file. It is a hint: a person can pick something else.
  ///
  /// [confirm] is the label of the dialog's button, where the system allows
  /// one (Windows and Linux).
  Future<PickedFile?> pick({List<FileKind> kinds = const [], String? confirm});

  /// Like [pick] for any number of files; empty when cancelled.
  Future<List<PickedFile>> pickMany({
    List<FileKind> kinds = const [],
    String? confirm,
  });

  /// Asks where to put [bytes], with [name] as the suggestion, and writes them;
  /// null when cancelled. A failed write leaves nothing behind, and a file that
  /// was there keeps its contents.
  ///
  /// With a [kind], a name typed without its extension gets it. A browser may
  /// not ask, and downloads the file.
  Future<SavedFile?> save(
    String name,
    Uint8List bytes, {
    FileKind? kind,
    String? confirm,
  });

  /// Asks for a folder and returns its path, or null when cancelled. Itself
  /// null on Android and in a browser, where an app cannot read a folder by
  /// path: leave the control out.
  Future<String?> Function({String? confirm})? get pickFolder;
}

/// One choice in a dialog's list of file types.
class FileKind {
  /// [extensions] are in lower case, without the dot. The first one is added
  /// to the name of a saved file that has none of them.
  const FileKind(this.label, this.extensions);

  /// Pictures. Android and browsers show their own image picker.
  static const images = FileKind('Images', [
    'png',
    'jpg',
    'jpeg',
    'gif',
    'webp',
    'bmp',
  ]);

  final String label;
  final List<String> extensions;
}

/// A file the person picked.
class PickedFile {
  const PickedFile({
    required this.name,
    required this._readAll,
    required this._openRead,
    this.size,
    this.path,
  });

  /// A file that is already in memory.
  PickedFile.bytes(this.name, Uint8List bytes, {this.path})
    : size = bytes.length,
      _readAll = (() async => bytes),
      _openRead = (() => Stream.value(bytes));

  /// With the extension, without a folder.
  final String name;

  /// In bytes; null when the system does not say.
  final int? size;

  /// Where a native library can read the file itself. Null in a browser. On
  /// Android it is a copy in the app's cache, so do not keep it.
  final String? path;

  final Future<Uint8List> Function() _readAll;
  final Stream<Uint8List> Function() _openRead;

  static const _failed = 'Could not read the file.';

  /// The whole contents. For a big file use [openRead], or [path].
  Future<Uint8List> readAll() => guardFiles(_failed, _readAll);

  /// The contents in pieces.
  Stream<Uint8List> openRead() => _openRead().handleError(
    (Object e) => throw FilesException(_failed, cause: e),
  );
}

/// A file that was written.
class SavedFile {
  const SavedFile({this.path});

  /// Where it went. Null where the system does not tell: on Android and in a
  /// browser.
  final String? path;
}

/// A dialog or file that failed. [message] is for the person, [cause] for the
/// log.
class FilesException implements Exception {
  const FilesException(this.message, {this.cause});

  final String message;
  final Object? cause;

  /// With the [cause], for an uncaught one in the log. Show the [message].
  @override
  String toString() => cause == null ? message : '$message ($cause)';
}

/// Runs [body] and turns whatever it throws into a [FilesException].
Future<T> guardFiles<T>(String message, Future<T> Function() body) async {
  try {
    return await body();
  } on FilesException {
    rethrow;
  } on Object catch (e) {
    throw FilesException(message, cause: e);
  }
}

const dialogFailed = 'Could not open the file dialog.';
const saveFailed = 'Could not save the file.';

/// [name] with the extension of [kind], unless it has one of them.
String withExtension(String name, FileKind? kind) {
  final lower = name.toLowerCase();
  return kind == null || kind.extensions.any((e) => lower.endsWith('.$e'))
      ? name
      : '$name.${kind.extensions.first}';
}
