// The kit's icons: BubbleBuffer's own drawings (bubble_icons.dart) behind the
// kit's own names. New UI uses this enum, never another set.

import 'package:flutter/widgets.dart';

import '../motion/motion_data.dart';
import '../tokens.dart';
import 'bubble_icons.dart';
import 'bubble_paths.g.dart' as drawn;
import 'bubble_paths.g.dart' show BubbleDrawing;
import 'icon_motion.dart' as motion;
import 'icon_motion.dart' show MovingIcon;

/// Every icon holds its own drawing and motion, so an app's build carries only
/// the icons it names. Going through [values] in an app brings all of them.
enum Ico {
  plus(drawn.add, art: motion.add, action: 'turn'),
  grip(drawn.grip),
  chevronLeft(drawn.chevronLeft),
  chevronRight(drawn.chevronRight),
  chevronDown(drawn.chevronDown),
  search(drawn.search, art: motion.search, action: 'look'),
  page(drawn.file, art: motion.file, action: 'write'),
  compose(drawn.compose, art: motion.compose, action: 'write'),
  home(drawn.home, art: motion.home, action: 'peek'),
  inbox(drawn.inbox, art: motion.inbox, action: 'drop'),
  more(drawn.more),
  trash(drawn.trash, art: motion.trash, action: 'toss'),
  arrowUp(drawn.arrowUp, art: motion.arrowUp, action: 'nudge'),
  arrowDown(drawn.arrowDown, art: motion.arrowDown, action: 'nudge'),
  turnInto(drawn.refresh),
  duplicate(drawn.copy),
  link(drawn.link, art: motion.link, action: 'join'),
  indent(drawn.indent),
  outdent(drawn.outdent),
  keyboardHide(drawn.keyboardHide),
  undo(drawn.undo, art: motion.undo, action: 'swing'),
  bullets(drawn.list, art: motion.list, action: 'ripple'),
  numbers(drawn.numbers),
  todo(drawn.todo, art: motion.todo, action: 'draw'),
  quote(drawn.quote),
  code(drawn.code, art: motion.code, action: 'spread'),
  divider(drawn.divider),
  text(drawn.text),
  check(drawn.check, art: motion.copyCheck, state: 'done'),
  comment(drawn.message, art: motion.message, action: 'type'),
  star(drawn.star, art: motion.star, action: 'pop'),
  clock(drawn.clock, art: motion.clock, action: 'turn'),
  settings(drawn.settings, art: motion.settings, action: 'turn'),
  sidebar(drawn.sidebar),
  close(drawn.close, art: motion.close, action: 'turn'),
  sendHorizontal(drawn.send, art: motion.send, action: 'fly'),
  hourglass(drawn.hourglass, art: motion.hourglass, action: 'turn'),
  terminal(drawn.terminal, art: motion.terminal, action: 'blink'),
  folder(drawn.folder, art: motion.folder, action: 'hop'),
  chevronUp(drawn.chevronUp),
  monitor(drawn.monitor),
  monitorPlay(drawn.monitorPlay),
  laptop(drawn.laptop),
  server(drawn.server),
  copy(drawn.copy, art: motion.copyCheck),
  pencil(drawn.edit, art: motion.edit, action: 'write'),
  refresh(drawn.refresh, art: motion.refresh, action: 'turn'),
  info(drawn.info, art: motion.info, action: 'hop'),
  circleCheck(drawn.success, art: motion.success, action: 'draw'),
  circleAlert(drawn.error, art: motion.error, action: 'shake'),
  triangleAlert(drawn.warning, art: motion.warning, action: 'shake'),
  pointer(drawn.cursor),
  pointerClick(drawn.cursorClick, art: motion.cursorClick, action: 'click'),
  activity(drawn.activity, art: motion.activity, action: 'draw'),
  gauge(drawn.gauge, art: motion.gauge, action: 'swing'),
  volume(drawn.volume, art: motion.volume, action: 'pulse'),
  logOut(drawn.logOut, art: motion.logOut, action: 'leave'),
  gamepad(drawn.gamepad, art: motion.gamepad, action: 'tilt'),
  qrCode(drawn.qrCode),
  globe(drawn.globe, art: motion.globe, action: 'spin'),
  radio(drawn.broadcast),
  arrowRight(drawn.forward, art: motion.forward, action: 'nudge'),
  lock(drawn.lock, art: motion.lock, action: 'snap'),
  userCheck(drawn.userCheck),
  keyboard(drawn.keyboard, art: motion.keyboard, action: 'type'),
  minus(drawn.minus),
  maximize(drawn.maximize, art: motion.maximize, action: 'spread'),
  eye(drawn.eye, art: motion.eye, action: 'blink'),
  eyeOff(drawn.eyeOff, art: motion.eyeOff, action: 'flutter'),
  square(drawn.square),
  circle(drawn.circle),
  hand(drawn.hand, art: motion.hand, action: 'wave'),
  slash(drawn.slash),
  pentagon(drawn.pentagon),
  redo(drawn.redo, art: motion.redo, action: 'swing'),
  folderOpen(drawn.folderOpen),
  save(drawn.save, art: motion.save, action: 'press'),
  sun(drawn.sun, art: motion.sun, action: 'turn'),
  moon(drawn.moon, art: motion.moon, action: 'rock'),
  upload(drawn.upload, art: motion.upload, action: 'lift'),
  download(drawn.download, art: motion.download, action: 'drop'),
  fileCode(drawn.fileCode),
  rotateCw(drawn.rotateCw, art: motion.rotateCw, action: 'turn'),
  rotateCcw(drawn.rotateCcw, art: motion.rotateCcw, action: 'turn'),
  flipHorizontal(drawn.flipHorizontal),
  flipVertical(drawn.flipVertical),
  grid(drawn.gridLines),
  group(drawn.group),
  ungroup(drawn.ungroup),
  magnet(drawn.magnet),
  crop(drawn.crop),
  zoomIn(drawn.zoomIn, art: motion.zoomIn, action: 'grow'),
  zoomOut(drawn.zoomOut, art: motion.zoomOut, action: 'shrink'),
  gitCommit(drawn.gitCommit),
  rectangleHorizontal(drawn.rectangle),
  layers(drawn.layers, art: motion.layers, action: 'spread'),
  panelRight(drawn.panelRight),
  timerReset(drawn.timerReset),
  shapes(drawn.shapes),
  library(drawn.library),
  smartphone(drawn.phone, art: motion.phone, action: 'buzz'),
  spline(drawn.spline),
  filePlus(drawn.filePlus),
  link2(drawn.linkLine),
  unlink2(drawn.unlink),
  scissors(drawn.scissors, art: motion.scissors, action: 'snip'),
  squareDashed(drawn.selectArea),
  play(drawn.play, art: motion.play, action: 'nudge'),
  pause(drawn.pause, art: motion.pause, action: 'bounce'),
  stop(drawn.stop),
  arrowLeftRight(drawn.swap, art: motion.swap, action: 'slide'),
  pipette(drawn.pipette),
  slidersHorizontal(drawn.filter, art: motion.filter, action: 'slide'),
  palette(drawn.palette, art: motion.palette, action: 'ripple'),
  folderPlus(drawn.folderPlus),
  sparkles(drawn.sparkles, art: motion.sparkles, action: 'twinkle'),
  scanLine(drawn.scanLine, art: motion.scanLine, action: 'scan'),
  scanEye(drawn.scanEye),
  scan(drawn.scan),
  camera(drawn.camera, art: motion.camera, action: 'snap'),
  power(drawn.power, art: motion.power, action: 'press'),
  split(drawn.split),
  crosshair(drawn.crosshair),
  minimize2(drawn.minimize, art: motion.minimize, action: 'close-in'),
  wifiOff(drawn.wifiOff),
  unplug(drawn.unplug),
  tv(drawn.tv),
  clipboardPaste(drawn.paste),
  ban(drawn.ban),
  penTool(drawn.penTool),
  hexagon(drawn.hexagon),
  focus(drawn.focus),
  pin(drawn.tack, art: motion.tack, action: 'pin'),
  pinOff(drawn.tackOff),
  cpu(drawn.cpu),
  wrench(drawn.wrench, art: motion.wrench, action: 'turn'),
  bookOpen(drawn.book),
  plug(drawn.plug),
  externalLink(drawn.openExternal, art: motion.openExternal, action: 'leave'),
  keyRound(drawn.key, art: motion.key, action: 'turn'),
  loader(drawn.loader),
  shieldCheck(drawn.shieldCheck, art: motion.shieldCheck, action: 'draw'),
  cloud(drawn.cloud, art: motion.cloud, action: 'drift'),
  tablet(drawn.tablet),
  panelLeftClose(drawn.sidebarClose),
  messageSquareText(drawn.messageText),
  messagesSquare(drawn.messages),
  image(drawn.image, art: motion.image, action: 'rise'),
  panelLeftOpen(drawn.sidebarOpen),
  folderPen(drawn.folderEdit),
  gitBranch(drawn.gitBranch),
  layoutPanelLeft(drawn.layoutPanel),
  menu(drawn.menu, art: motion.menu, action: 'slide'),
  bot(drawn.bot, art: motion.bot, action: 'blink'),
  filePen(drawn.fileEdit),
  messageCircleQuestion(drawn.messageQuestion),
  reply(drawn.reply, art: motion.reply, action: 'swing'),
  arrowLeft(drawn.back, art: motion.back, action: 'nudge'),
  circleX(drawn.cancel),
  listChecks(drawn.checklist, art: motion.checklist, action: 'draw'),
  history(drawn.history, art: motion.history, action: 'rewind'),
  foldVertical(drawn.fold),
  atSign(drawn.mention),
  attach(drawn.attach, art: motion.attach, action: 'swing'),
  bell(drawn.bell, art: motion.bell, action: 'ring'),
  bellOff(drawn.bellOff),
  bookmark(drawn.bookmark, art: motion.bookmark, action: 'pull'),
  calendar(drawn.calendar, art: motion.calendar, action: 'pop'),
  heart(drawn.heart, art: motion.heart, action: 'beat'),
  help(drawn.help, art: motion.help, action: 'tilt'),
  layoutGrid(drawn.grid, art: motion.grid, action: 'ripple'),
  mail(drawn.mail, art: motion.mail, action: 'hop'),
  mapPin(drawn.pin, art: motion.pin, action: 'hop'),
  mic(drawn.mic, art: motion.mic, action: 'listen'),
  paw(drawn.paw, art: motion.paw, action: 'knead'),
  shield(drawn.shield, art: motion.shield, action: 'pulse'),
  smile(drawn.smile, art: motion.smile, action: 'tilt'),
  tag(drawn.tag, art: motion.tag, action: 'swing'),
  unlock(drawn.unlock, art: motion.unlock, action: 'open'),
  user(drawn.user, art: motion.user, action: 'nod'),
  users(drawn.users, art: motion.users, action: 'hop'),
  wifi(drawn.wifi, art: motion.wifi, action: 'pulse'),
  messageAlert(drawn.messageAlert),
  funnel(drawn.funnel),
  sort(drawn.sort),
  status(drawn.status),
  letters(drawn.letters),
  hash(drawn.hash),
  select(drawn.select),
  phone(drawn.handset),
  arrowUpRight(drawn.arrowUpRight),
  sigma(drawn.sigma),
  clockPen(drawn.clockEdit),
  bubbles(drawn.bubbles, art: motion.bubbles, action: 'tilt'),
  baron(drawn.baron, art: motion.baron, action: 'slow-blink');

  const Ico(this.drawing, {this.art, this.state = 'rest', this.action});

  /// How it looks. Some icons share a drawing.
  final BubbleDrawing drawing;

  /// The moving drawing the icon is a [state] of, when it can move.
  final MotionData? art;
  final String state;

  /// What a press plays.
  final String? action;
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
    final art = filled ? null : icon.art;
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
