// The phone's system bars. An app that draws edge to edge has the status bar,
// the gesture bar and the keyboard over whatever sits under them: this pads
// its content by their size, paints the bars in the content's colour and tells
// the system which icon colour reads on it.

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Pads [child] clear of the status bar, the gesture bar and the keyboard, and
/// paints those strips with [color].
///
/// The bottom strip is the keyboard while it is up and the gesture bar
/// otherwise; the keyboard may take any height, so the content must scroll or
/// shrink. Whatever is inside sees the bars as already padded, so
/// ScreenScaffold or another inset-aware widget does not pad twice.
class SystemInsets extends StatelessWidget {
  const SystemInsets({super.key, required this.color, required this.child});

  /// What the bars are painted with: the colour of the surface next to them.
  final Color color;
  final Widget child;

  /// Above this luminance a surface is light and takes dark system icons.
  static const double _lightLuminance = .5;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final top = media.viewPadding.top;
    final bottom = math.max(media.viewPadding.bottom, media.viewInsets.bottom);
    final icons = color.computeLuminance() > _lightLuminance
        ? Brightness.dark
        : Brightness.light;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        // The bars show the surface behind them.
        // ignore: bb_lints/no_raw_colors
        statusBarColor: const Color(0x00000000),
        statusBarIconBrightness: icons,
        // ignore: bb_lints/no_raw_colors
        systemNavigationBarColor: const Color(0x00000000),
        systemNavigationBarIconBrightness: icons,
        systemNavigationBarContrastEnforced: false,
      ),
      child: ColoredBox(
        color: color,
        child: Padding(
          padding: EdgeInsets.only(top: top, bottom: bottom),
          child: MediaQuery(
            data: media.copyWith(
              padding: media.padding.copyWith(top: 0, bottom: 0),
              viewPadding: media.viewPadding.copyWith(top: 0, bottom: 0),
              viewInsets: media.viewInsets.copyWith(bottom: 0),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
