// The dialogs of Windows, Linux and Android.

import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';

import 'files.dart';

final Files systemFiles = Platform.isAndroid ? AndroidFiles() : DesktopFiles();

class DesktopFiles implements Files {
  FileSelectorPlatform get _dialogs => FileSelectorPlatform.instance;

  @override
  Future<PickedFile?> pick({
    List<FileKind> kinds = const [],
    String? confirm,
  }) => guardFiles(dialogFailed, () async {
    final file = await _dialogs.openFile(
      acceptedTypeGroups: _groups(kinds),
      confirmButtonText: confirm,
    );
    return file == null ? null : await _picked(file);
  });

  @override
  Future<List<PickedFile>> pickMany({
    List<FileKind> kinds = const [],
    String? confirm,
  }) => guardFiles(dialogFailed, () async {
    final files = await _dialogs.openFiles(
      acceptedTypeGroups: _groups(kinds),
      confirmButtonText: confirm,
    );
    return [for (final file in files) await _picked(file)];
  });

  List<XTypeGroup> _groups(List<FileKind> kinds) => [
    for (final kind in kinds)
      XTypeGroup(label: kind.label, extensions: kind.extensions),
  ];

  Future<PickedFile> _picked(XFile file) async {
    int? size;
    try {
      size = await file.length();
    } on FileSystemException {
      // Reading it will say what is wrong.
    }
    return PickedFile(
      name: file.name,
      size: size,
      path: file.path,
      readAll: file.readAsBytes,
      openRead: file.openRead,
    );
  }

  @override
  Future<SavedFile?> save(
    String name,
    Uint8List bytes, {
    FileKind? kind,
    String? confirm,
  }) => guardFiles(saveFailed, () async {
    final location = await _dialogs.getSaveLocation(
      acceptedTypeGroups: _groups([?kind]),
      options: SaveDialogOptions(
        suggestedName: name,
        confirmButtonText: confirm,
      ),
    );
    if (location == null) return null;
    final path = withExtension(location.path, kind);
    if (path != location.path && await File(path).exists()) {
      // The dialog asked about the name without the extension.
      throw FilesException(
        '${path.split(RegExp(r'[/\\]')).last} already exists there.',
      );
    }
    await _write(path, bytes);
    return SavedFile(path: path);
  });

  /// Writes beside the target and moves it there when it is whole.
  Future<void> _write(String path, Uint8List bytes) async {
    var target = File(path);
    if (await target.exists()) {
      target = File(await target.resolveSymbolicLinks());
    }
    final folder = await target.parent.createTemp('.saving-');
    try {
      final whole = File.fromUri(folder.uri.resolve('file'));
      await whole.writeAsBytes(bytes, flush: true);
      await whole.rename(target.path);
    } finally {
      try {
        await folder.delete(recursive: true);
      } on FileSystemException {
        // The file itself is in place, or the error above says why not.
      }
    }
  }

  @override
  Future<String?> Function({String? confirm}) get pickFolder => _pickFolder;

  Future<String?> _pickFolder({String? confirm}) => guardFiles(
    dialogFailed,
    () => _dialogs.getDirectoryPathWithOptions(
      FileDialogOptions(confirmButtonText: confirm),
    ),
  );
}

class AndroidFiles implements Files {
  FilePickerPlatform get _dialogs => FilePickerPlatform.instance;

  @override
  Future<PickedFile?> pick({
    List<FileKind> kinds = const [],
    String? confirm,
  }) => guardFiles(dialogFailed, () async {
    final (type, extensions) = _filter(kinds);
    final file = await _dialogs.pickFile(
      type: type,
      allowedExtensions: extensions,
    );
    return file == null ? null : _picked(file);
  });

  @override
  Future<List<PickedFile>> pickMany({
    List<FileKind> kinds = const [],
    String? confirm,
  }) => guardFiles(dialogFailed, () async {
    final (type, extensions) = _filter(kinds);
    final files = await _dialogs.pickFiles(
      type: type,
      allowedExtensions: extensions,
    );
    return [for (final file in files) _picked(file)];
  });

  (FileType, List<String>?) _filter(List<FileKind> kinds) {
    if (kinds.isEmpty) return (FileType.any, null);
    if (kinds.every((k) => k == FileKind.images)) return (FileType.image, null);
    return (FileType.custom, [for (final k in kinds) ...k.extensions]);
  }

  PickedFile _picked(PlatformFile file) => PickedFile(
    name: file.name,
    size: file.lengthSync(),
    path: file.path,
    readAll: file.readAsBytes,
    openRead: file.readAsByteStream,
  );

  @override
  Future<SavedFile?> save(
    String name,
    Uint8List bytes, {
    FileKind? kind,
    String? confirm,
  }) => guardFiles(saveFailed, () async {
    // As a stream: a failed write then removes the new document. The plain
    // call leaves it there, empty or cut off.
    final saved = await _dialogs.saveFileFromStream(
      fileName: withExtension(name, kind),
      data: Stream.value(bytes),
      // Not a type Android knows, so it leaves the extension alone.
      mimeType: 'application/octet-stream',
    );
    return saved == null ? null : const SavedFile();
  });

  @override
  Null get pickFolder => null;
}
