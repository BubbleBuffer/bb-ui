/// The dialogs of the system the app runs on. For the app's start file only:
/// everything else takes a `Files`.
library;

export 'src/browser_files.dart'
    if (dart.library.io) 'src/system_files.dart'
    show systemFiles;
