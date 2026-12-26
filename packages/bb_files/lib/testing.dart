/// Files for an app's tests: no dialog opens.
library;

import 'dart:typed_data';

import 'bb_files.dart';

/// Answers with what the test sets and remembers what was saved.
class FakeFiles implements Files {
  FakeFiles({this.hasFolders = true});

  /// False for Android and a browser, where [pickFolder] is null.
  final bool hasFolders;

  /// What the next picks return; empty is cancelled.
  List<PickedFile> picked = [];

  /// The folder the next [pickFolder] returns; null is cancelled.
  String? folder;

  /// How a save ends; null is cancelled.
  SavedFile? saveAs = const SavedFile();

  /// When set, every call throws it.
  FilesException? error;

  /// What was saved, by its suggested name.
  final Map<String, Uint8List> saved = {};

  /// `pick`, `pickMany`, `pickFolder` or `save <name>` for each call.
  final List<String> calls = [];

  void _called(String call) {
    calls.add(call);
    if (error case final error?) throw error;
  }

  @override
  Future<PickedFile?> pick({
    List<FileKind> kinds = const [],
    String? confirm,
  }) async {
    _called('pick');
    return picked.firstOrNull;
  }

  @override
  Future<List<PickedFile>> pickMany({
    List<FileKind> kinds = const [],
    String? confirm,
  }) async {
    _called('pickMany');
    return picked;
  }

  @override
  Future<SavedFile?> save(
    String name,
    Uint8List bytes, {
    FileKind? kind,
    String? confirm,
  }) async {
    _called('save $name');
    if (saveAs != null) saved[name] = bytes;
    return saveAs;
  }

  @override
  Future<String?> Function({String? confirm})? get pickFolder =>
      hasFolders ? _pickFolder : null;

  Future<String?> _pickFolder({String? confirm}) async {
    _called('pickFolder');
    return folder;
  }
}
