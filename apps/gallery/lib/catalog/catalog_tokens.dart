import 'package:bb_ui/bb_ui.dart';

// The catalog's own layout values and sample data. Shared design values come
// from bb_tokens; only what is particular to the catalog lives here.

/// Sizes of the catalog's chrome.
abstract final class Chrome {
  /// The sidebar's width.
  static const double sidebar = 248;

  /// Below this window width the sidebar becomes a menu.
  static const double sidebarMinWindow = 760;

  /// The phone frame's width.
  static const double phone = 390;

  /// How far a section's top may sit below the viewport's top and still
  /// count as the one in view.
  static const double spyOffset = 72;

  /// How far below the viewport's top a linked heading is put.
  static const double anchorGap = Space.xxl;

  /// A linked heading is held in place for at most this many frames, and
  /// is done once it stayed still for [stableFrames] of them.
  static const int settleFrames = 240;
  static const int stableFrames = 30;
  static const double anchorTolerance = .5;

  /// The widest the content grows.
  static const double contentMax = 1100;

  /// Height of the menu sheet's list on a narrow window, as a share of the
  /// window.
  static const double menuSheetShare = .6;

  /// How long a scroll to a section takes.
  static const Duration scroll = Duration(milliseconds: 280);

  /// Cells of the icon grid and the colour list.
  static const double iconCell = 96;
  static const double iconCellHeight = 76;
  static const double swatchCell = 168;

  /// Height of a moving artwork.
  static const double artHeight = 120;

  /// Between two mascots, and how far one reaches out of its box when it is
  /// seen from the side: over a third of its size.
  static const double mascotGap = 64;
  static const double mascotReach = 48;

  /// Name and value columns of the token tables.
  static const double nameColumn = 120;
  static const double valueColumn = 90;
}

/// Sample values for the examples.
abstract final class Sample {
  static const double shortFrame = 160;
  static const double midFrame = 220;
  static const double panelStage = 320;
  static const double wideFrame = 360;
  static const double narrowFrame = 240;
  static const double canvasFrame = 260;
  static const double qrFrame = 140;
  static const double contentWidth = 560;
  static const double contentHeight = 340;
  static const double card = 320;
  static const double progress = .4;
  static const double toastProgress = .6;
  static const double slider = .35;
  static const double sliderStep = .5;
  static const double sliderWidth = 200;
  static const int sliderSteps = 10;
  static const double number = 42;
  static const double numberMin = 0;
  static const double numberMax = 100;
  static const double numberWidth = 120;
  static const double hundred = 100;
  static const double sheetList = 220;
  static const double checkboxLarge = 20;
  static const double zoomStart = 1;
  static const double zoomMin = .25;
  static const double zoomMax = 4;
  static const double zoomFit = 1.5;
  static const double lift = 2;
  static const int screenWidth = 2560;
  static const int screenHeight = 1440;
  static const int screen2Width = 1920;
  static const int screen2Height = 1080;
  static const List<double> sparkline = [3, 5, 4, 7, 6, 9, 8, 12, 10, 11];
  static const List<int> codeGroups = [4, 4];
  static const String oneTimeCode = 'K7QM-92XD';
  static const String comparison = '482916';
  static const double radiusSample = 56;
  static const double colourChip = 40;
  static const double toneCard = 140;
  static const double frameHeight = 520;
  static const double wideWindow = 760;
  static const double speed = 1.5;
  static const double speedMax = 2;
  static const int speedSteps = 8;

  /// Scales for the bars of the token tables.
  static const double widthScale = .5;
  static const double msScale = .2;
}
