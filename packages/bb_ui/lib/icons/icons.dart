// The kit's icons: BubbleBuffer's own drawings (bubble_icons.dart) behind the
// kit's own names. New UI uses this enum, never another set.

import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'bubble_icons.dart';
import 'icon_motion.dart';

enum Ico {
  plus,
  grip,
  chevronLeft,
  chevronRight,
  chevronDown,
  search,
  page,
  compose,
  home,
  inbox,
  more,
  trash,
  arrowUp,
  arrowDown,
  turnInto,
  duplicate,
  link,
  indent,
  outdent,
  keyboardHide,
  undo,
  bullets,
  numbers,
  todo,
  quote,
  code,
  divider,
  text,
  check,
  comment,
  star,
  clock,
  settings,
  sidebar,
  close,
  sendHorizontal,
  hourglass,
  terminal,
  folder,
  chevronUp,
  monitor,
  monitorPlay,
  laptop,
  server,
  copy,
  pencil,
  refresh,
  info,
  circleCheck,
  circleAlert,
  triangleAlert,
  pointer,
  pointerClick,
  activity,
  gauge,
  volume,
  logOut,
  gamepad,
  qrCode,
  globe,
  radio,
  arrowRight,
  lock,
  userCheck,
  keyboard,
  minus,
  maximize,
  eye,
  eyeOff,
  square,
  circle,
  hand,
  slash,
  pentagon,
  redo,
  folderOpen,
  save,
  sun,
  moon,
  upload,
  download,
  fileCode,
  rotateCw,
  rotateCcw,
  flipHorizontal,
  flipVertical,
  grid,
  group,
  ungroup,
  magnet,
  crop,
  zoomIn,
  zoomOut,
  gitCommit,
  rectangleHorizontal,
  layers,
  panelRight,
  timerReset,
  shapes,
  library,
  smartphone,
  spline,
  filePlus,
  link2,
  unlink2,
  scissors,
  squareDashed,
  play,
  pause,
  stop,
  arrowLeftRight,
  pipette,
  slidersHorizontal,
  palette,
  folderPlus,
  sparkles,
  scanLine,
  scanEye,
  scan,
  camera,
  power,
  split,
  crosshair,
  minimize2,
  wifiOff,
  unplug,
  tv,
  clipboardPaste,
  ban,
  penTool,
  hexagon,
  focus,
  pin,
  pinOff,
  cpu,
  wrench,
  bookOpen,
  plug,
  externalLink,
  keyRound,
  loader,
  shieldCheck,
  cloud,
  tablet,
  panelLeftClose,
  messageSquareText,
  messagesSquare,
  image,
  panelLeftOpen,
  folderPen,
  gitBranch,
  layoutPanelLeft,
  menu,
  bot,
  filePen,
  messageCircleQuestion,
  reply,
  arrowLeft,
  circleX,
  listChecks,
  history,
  foldVertical,
  atSign,
  attach,
  bell,
  bellOff,
  bookmark,
  calendar,
  heart,
  help,
  layoutGrid,
  mail,
  mapPin,
  mic,
  paw,
  shield,
  smile,
  tag,
  unlock,
  user,
  users,
  wifi,
  bubbles,
  baron,
}

/// The icon [icon], [size] square, in [color].
///
/// Its details are apricot, but only in plain ink: on an accent fill, in a
/// status colour or disabled, the colour already says something. Below
/// [IconSize.xl] it has a chunkier drawing of its own.
///
/// An icon that changes to one it has a motion for (copy to check, and back)
/// moves there.
class Icon20 extends StatelessWidget {
  const Icon20(
    this.icon, {
    super.key,
    this.size = IconSize.lg,
    required this.color,
    this.filled = false,
    this.mono = false,
    this.playOn,
  });
  final Ico icon;
  final IconSize size;
  final Color color;

  /// Fills the outline too (a filled star).
  final bool filled;

  /// Keeps the icon in one colour even in plain ink: on an accent fill, whose
  /// ink can be the same colour as text.
  final bool mono;

  /// An icon that can play something (a bell rings) does so when this changes:
  /// a count of unread messages, for one. In a control it also plays when that
  /// is pressed.
  final Object? playOn;

  @override
  Widget build(BuildContext context) {
    final bean = mono ? null : beanColor(context.colors, color);
    final art = filled ? null : icoMotions[icon]?.art;
    return ExcludeSemantics(
      child: art != null
          ? MovingIcon(
              icon,
              key: ObjectKey(art),
              art: art,
              size: size.px,
              color: color,
              bean: bean,
              playOn: playOn,
            )
          : CustomPaint(
              size: Size.square(size.px),
              painter: IcoPainter(icon, color, bean: bean, filled: filled),
            ),
    );
  }
}
