// The home page's companion, as the site's app wires it: a house cat. Its code
// and artwork are fetched by the pages that have one, so this file is the part
// of the site's script that waits.
import 'package:bb_mascots/bb_mascots.dart';
import 'package:bb_ui/pages/project_home.web.dart' show companionRoom;
import 'package:flutter/widgets.dart';

/// The cat, built by itself at the size the home page's box for it gives it.
Widget mascot(BuildContext context) => LayoutBuilder(
  builder: (context, box) => MascotView(
    size: box.maxWidth,
    day: const MascotDay(room: companionRoom),
    followPointer: true,
    named: true,
  ),
);

/// Reads the artwork of the cat that is shown where the colours are [dark].
Future<void> preload(bool dark) =>
    MascotView.preload(Mascot.fitting(dark: dark));
