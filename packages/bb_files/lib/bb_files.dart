/// Picking and saving files: what an app's code sees. Pure Dart.
///
/// The app's start file hands in `systemFiles` from `system.dart`, tests hand
/// in `FakeFiles` from `testing.dart`.
library;

export 'src/files.dart'
    show FileKind, Files, FilesException, PickedFile, SavedFile;
