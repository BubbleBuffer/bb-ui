import 'dart:io';
import 'dart:typed_data';

import 'package:bb_files/bb_files.dart';
import 'package:bb_files/src/system_files.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

const _notes = FileKind('Notes', ['md', 'markdown']);
final _bytes = Uint8List.fromList([1, 2, 3]);

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('bb_files_'));
  tearDown(() => folder.deleteSync(recursive: true));

  group('Windows and Linux', () {
    late _Selector dialogs;
    final files = DesktopFiles();
    setUp(() => FileSelectorPlatform.instance = dialogs = _Selector());

    test('a picked file has its name, size, path and contents', () async {
      final path = '${folder.path}/a.md';
      File(path).writeAsBytesSync(_bytes);
      dialogs.paths = [path];
      final file = (await files.pick(kinds: [_notes]))!;
      expect((file.name, file.size, file.path), ('a.md', 3, path));
      expect(await file.readAll(), _bytes);
      expect(await file.openRead().expand((b) => b).toList(), _bytes);
      expect(dialogs.groups.single.extensions, _notes.extensions);

      File(path).deleteSync();
      await expectLater(
        file.readAll(),
        throwsA(
          isA<FilesException>()
              .having((e) => e.message, 'message', isNot(contains('a.md')))
              .having((e) => '$e', 'text', contains('a.md')),
        ),
      );
      await expectLater(
        file.openRead().toList(),
        throwsA(isA<FilesException>()),
      );
    });

    test('cancelled is null or empty, not an error', () async {
      expect(await files.pick(), isNull);
      expect(await files.pickMany(), isEmpty);
      expect(await files.save('a.md', _bytes), isNull);
      expect(await files.pickFolder(), isNull);
      expect(folder.listSync(), isEmpty);
    });

    test('save adds a missing extension and never replaces unasked', () async {
      dialogs.paths = ['${folder.path}/a'];
      final path = '${folder.path}/a.md';
      expect((await files.save('x.md', _bytes, kind: _notes))!.path, path);
      expect(File(path).readAsBytesSync(), _bytes);

      await expectLater(
        files.save('x.md', Uint8List(9), kind: _notes),
        throwsA(
          isA<FilesException>().having(
            (e) => e.message,
            'message',
            'a.md already exists there.',
          ),
        ),
      );
      expect(File(path).readAsBytesSync(), _bytes);
      // Without a kind, or with one of its extensions, the name stands. The
      // dialog has asked about replacing it.
      dialogs.paths = [path];
      await files.save('x', Uint8List(2), kind: _notes);
      expect(File(path).lengthSync(), 2);
    });

    test(
      'the old file stays whole until the new one is, also behind a link',
      () async {
        final old = File('${folder.path}/old')..writeAsBytesSync(_bytes);
        final link = Link('${folder.path}/link')..createSync(old.path);
        // Who has the old file open keeps it: it was swapped, not written over.
        final open = old.openSync();
        addTearDown(open.closeSync);
        dialogs.paths = [link.path];
        await files.save('x', Uint8List(9));
        expect(open.readSync(99), _bytes);
        expect(old.lengthSync(), 9);
        expect(link.targetSync(), old.path);
      },
      // Windows refuses to replace an open file.
      testOn: '!windows',
    );

    test('a failed save leaves nothing behind', () async {
      // A folder in the way: the write itself works, putting it there fails.
      final taken = Directory('${folder.path}/taken/full')
        ..createSync(recursive: true);
      dialogs.paths = [taken.parent.path];
      await expectLater(
        files.save('x', _bytes),
        throwsA(isA<FilesException>()),
      );
      expect(folder.listSync(recursive: true).map((e) => e.path), {
        taken.parent.path,
        taken.path,
      });
    });
  });

  group('Android', () {
    late _Picker dialogs;
    final files = AndroidFiles();
    setUp(() => FilePickerPlatform.instance = dialogs = _Picker());

    test('kinds become a filter, pictures the image picker', () async {
      await files.pick();
      await files.pickMany(kinds: [FileKind.images]);
      await files.pick(kinds: [_notes, FileKind.images]);
      expect(dialogs.filters, [
        'any null',
        'image null',
        'custom ${[..._notes.extensions, ...FileKind.images.extensions]}',
      ]);
    });

    test('save has no path and reports a failure', () async {
      final saved = await files.save('a', _bytes, kind: _notes);
      expect(saved, isNotNull);
      expect(saved!.path, isNull);
      expect(dialogs.saved, {'a.md': _bytes});

      dialogs.fail = true;
      await expectLater(
        files.save('b', _bytes),
        throwsA(isA<FilesException>()),
      );
    });

    test('there is no folder to pick', () => expect(files.pickFolder, isNull));
  });
}

/// The plugin of Windows and Linux: every dialog answers [paths].
class _Selector extends FileSelectorPlatform {
  List<String> paths = [];
  List<XTypeGroup> groups = [];

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    groups = acceptedTypeGroups!;
    return paths.map(XFile.new).firstOrNull;
  }

  @override
  Future<List<XFile>> openFiles({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => paths.map(XFile.new).toList();

  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) async => paths.map(FileSaveLocation.new).firstOrNull;

  @override
  Future<String?> getDirectoryPath({
    String? initialDirectory,
    String? confirmButtonText,
  }) async => paths.firstOrNull;
}

/// The plugin of Android.
class _Picker extends FilePickerPlatform {
  final filters = <String>[];
  final saved = <String, List<int>>{};
  bool fail = false;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    filters.add('${type.name} $allowedExtensions');
    return null;
  }

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    filters.add('${type.name} $allowedExtensions');
    return [];
  }

  @override
  Future<Uri?> saveFileFromStream({
    required String fileName,
    required Stream<Uint8List> data,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    if (fail) throw StateError('disk full');
    saved[fileName] = await data.expand((b) => b).toList();
    return Uri.parse('/document/42');
  }
}
