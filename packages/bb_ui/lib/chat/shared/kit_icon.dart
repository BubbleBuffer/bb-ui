// The agent kit's icon widget. Each caller keeps its own contract (default
// colour, semantics, hit area); only the drawing is shared.

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat.dart';
import 'package:flutter/widgets.dart';

/// An icon at [size], hidden from semantics (the button around it
/// speaks). [color] defaults to the secondary icon colour.
class KitIcon extends StatelessWidget {
  const KitIcon(this.glyph, {super.key, this.size = IconSize.xs, this.color});

  final Ico glyph;
  final IconSize size;

  /// Defaults to the secondary icon colour.
  final Color? color;

  @override
  Widget build(BuildContext context) => Icon20(
    glyph,
    size: size,
    color: color ?? context.bb.colors.iconSecondary,
  );
}
