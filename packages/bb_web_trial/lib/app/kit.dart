// The card alone, in a plain page with bb-ui's theme.
import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat/theme/bb_theme.dart' show BbThemeScope;
import 'package:bb_ui/pages.dart';
import 'package:flutter/widgets.dart';

import 'cards/bb-ui/card.dart';

const title = 'bb-ui';

Widget page() => const _Root();

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) => BbThemeScope(
    brightness: MediaQuery.platformBrightnessOf(context),
    density: Density.forPlatform(defaultTargetPlatform),
    child: PageTheme(child: Builder(builder: _shell)),
  );

  static Widget _shell(BuildContext context) => ColoredBox(
    color: context.colors.desk,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 34, vertical: Space.lg),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _width),
          child: Builder(builder: card),
        ),
      ),
    ),
  );

  // As wide as the card on the home page.
  static const _width = 535.0;
}
