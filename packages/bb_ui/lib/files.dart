/// A file browser over plain file items: a crumb bar, a filter field and a
/// lazy list of files and folders. The app brings the items and what opening
/// one does; nothing here reads a disk or speaks to a server.
library;

export 'files/crumb_bar.dart' show Crumb, CrumbBar;
export 'files/file_browser.dart' show FileBrowser;
export 'files/file_item.dart' show FileItem;
