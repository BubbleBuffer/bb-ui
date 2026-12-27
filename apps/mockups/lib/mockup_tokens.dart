// The board's own layout values: the frames and how far they shrink. Shared
// design values come from bb_tokens.

import 'dart:ui' show Size;

/// The windows a screen is drawn in, at real size.
enum Device {
  phone(Size(390, 844)),
  desktop(Size(1280, 800));

  const Device(this.size);
  final Size size;

  /// The narrowest a frame gets on the board; past that the board scrolls.
  double get narrowest => this == phone ? 220 : 380;

  /// The largest a frame gets on the board, against real size.
  double get largest => this == phone ? .8 : .7;
}

abstract final class BoardSizes {
  /// A box for something the kit lacks, when the board gives no height.
  static const double box = 96;

  /// The widest content gets when it stands in columns.
  static const double columns = 1080;

  /// The dashes around it.
  static const double dash = 6, dashGap = 4;
}
