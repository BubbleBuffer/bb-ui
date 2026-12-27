import 'dart:typed_data';
import 'dart:ui' show Size;

/// Where the board comes from and its comments go: the local server, or
/// something in memory for a test.
abstract interface class BoardSource {
  Future<String> readBoard();
  Future<String> readComments();
  Future<void> writeComments(String text);

  /// The bytes of a picture in the board's folder, or null when there is none
  /// of that [name].
  Future<Uint8List?> readPicture(String name);

  /// Fires when a file in the board's folder has changed.
  Stream<void> get changes;

  /// The view the address names, and keeping the address at the view.
  Map<String, String> get place;
  set place(Map<String, String> value);

  /// Says that the page stands, and how large it is with nothing cut off.
  void ready(Size size);
}
