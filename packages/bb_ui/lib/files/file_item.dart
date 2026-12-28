// One entry of a folder: its name, whether it is a folder, its size and
// whether it is hidden. Plain data, with value equality.

/// One file or folder in a [FileBrowser].
class FileItem {
  /// Creates a file or folder item. A folder has no [size]; a file may have
  /// one in bytes.
  const FileItem({
    required this.name,
    required this.folder,
    this.size,
    this.hidden = false,
  });

  /// The name shown on the row.
  final String name;

  /// Whether the row is a folder and opens a folder.
  final bool folder;

  /// The file's size in bytes, or null when unknown. Folders show none.
  final int? size;

  /// Whether the item is drawn in the quiet text colour.
  final bool hidden;

  @override
  bool operator ==(Object other) =>
      other is FileItem &&
      other.name == name &&
      other.folder == folder &&
      other.size == size &&
      other.hidden == hidden;

  @override
  int get hashCode => Object.hash(name, folder, size, hidden);
}
