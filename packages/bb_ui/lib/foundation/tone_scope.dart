import 'package:flutter/widgets.dart';

import 'package:bb_tokens/tokens.dart';

/// Sets the theme's quiet text, icons, seams and hover fills to the ones that
/// read on a surface in [tone].
///
/// `BlockCard`, `Tile` and `TitledCard` place one around their content, so an
/// app needs it only for a surface it paints itself. With [Tone.neutral] the
/// theme stays as it is.
class ToneScope extends StatelessWidget {
  const ToneScope({super.key, required this.tone, required this.child});
  final Tone tone;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      themeLike(AppTheme.of(context), tone: tone, child: child);
}

/// [theme] again around [child], all of it: for an overlay entry, which is not
/// below the theme, and for a surface in a [tone].
AppTheme themeLike(
  AppTheme theme, {
  Tone tone = Tone.neutral,
  required Widget child,
}) => AppTheme(
  colors: theme.colors.on(tone),
  density: theme.density,
  shape: theme.shape,
  typeScale: theme.typeScale,
  metricsOverride: theme.metricsOverride,
  child: child,
);
