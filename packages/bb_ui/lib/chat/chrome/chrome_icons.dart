// The icons the chrome widgets draw, behind one small widget. Not exported from
// the barrel.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

const Ico glyphPanelLeftClose = Ico.panelLeftClose;
const Ico glyphPanelLeftOpen = Ico.panelLeftOpen;
const Ico glyphSquarePen = Ico.compose;
const Ico glyphSearch = Ico.search;
const Ico glyphSettings = Ico.settings;
const Ico glyphFolderPen = Ico.folderPen;
const Ico glyphChevronDown = Ico.chevronDown;
const Ico glyphGitBranch = Ico.gitBranch;
const Ico glyphLayoutPanelLeft = Ico.layoutPanelLeft;
const Ico glyphEllipsis = Ico.more;
const Ico glyphMessageSquare = Ico.comment;
const Ico glyphMenu = Ico.menu;
const Ico glyphBot = Ico.bot;
const Ico glyphTerminal = Ico.terminal;

/// A [glyph] of the chrome at [size].
class ChromeIcon extends StatelessWidget {
  const ChromeIcon(
    this.glyph, {
    super.key,
    required this.color,
    this.size = IconSize.sm,
  });

  final Ico glyph;
  final Color color;
  final IconSize size;

  @override
  Widget build(BuildContext context) =>
      Icon20(glyph, size: size, color: color);
}
