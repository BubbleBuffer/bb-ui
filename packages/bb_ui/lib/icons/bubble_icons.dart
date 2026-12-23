// BubbleBuffer's own icons: finely faceted outlines, drawn from
// bubble_paths.g.dart. A new Ico needs a drawing there first.

import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'bubble_paths.g.dart';
import 'icons.dart';
import 'stroke_path.dart';

/// The drawing behind each [Ico]. Some names share one.
const icoDrawings = <Ico, String>{
  Ico.plus: 'add',
  Ico.grip: 'grip',
  Ico.chevronLeft: 'chevron-left',
  Ico.chevronRight: 'chevron-right',
  Ico.chevronDown: 'chevron-down',
  Ico.search: 'search',
  Ico.page: 'file',
  Ico.compose: 'compose',
  Ico.home: 'home',
  Ico.inbox: 'inbox',
  Ico.more: 'more',
  Ico.trash: 'trash',
  Ico.arrowUp: 'arrow-up',
  Ico.arrowDown: 'arrow-down',
  Ico.turnInto: 'refresh',
  Ico.duplicate: 'copy',
  Ico.link: 'link',
  Ico.indent: 'indent',
  Ico.outdent: 'outdent',
  Ico.keyboardHide: 'keyboard-hide',
  Ico.undo: 'undo',
  Ico.bullets: 'list',
  Ico.numbers: 'numbers',
  Ico.todo: 'todo',
  Ico.quote: 'quote',
  Ico.code: 'code',
  Ico.divider: 'divider',
  Ico.text: 'text',
  Ico.check: 'check',
  Ico.comment: 'message',
  Ico.star: 'star',
  Ico.clock: 'clock',
  Ico.settings: 'settings',
  Ico.sidebar: 'sidebar',
  Ico.close: 'close',
  Ico.sendHorizontal: 'send',
  Ico.hourglass: 'hourglass',
  Ico.terminal: 'terminal',
  Ico.folder: 'folder',
  Ico.chevronUp: 'chevron-up',
  Ico.monitor: 'monitor',
  Ico.monitorPlay: 'monitor-play',
  Ico.laptop: 'laptop',
  Ico.server: 'server',
  Ico.copy: 'copy',
  Ico.pencil: 'edit',
  Ico.refresh: 'refresh',
  Ico.info: 'info',
  Ico.circleCheck: 'success',
  Ico.circleAlert: 'error',
  Ico.triangleAlert: 'warning',
  Ico.pointer: 'cursor',
  Ico.pointerClick: 'cursor-click',
  Ico.activity: 'activity',
  Ico.gauge: 'gauge',
  Ico.volume: 'volume',
  Ico.logOut: 'log-out',
  Ico.gamepad: 'gamepad',
  Ico.qrCode: 'qr-code',
  Ico.globe: 'globe',
  Ico.radio: 'broadcast',
  Ico.arrowRight: 'forward',
  Ico.lock: 'lock',
  Ico.userCheck: 'user-check',
  Ico.keyboard: 'keyboard',
  Ico.minus: 'minus',
  Ico.maximize: 'maximize',
  Ico.eye: 'eye',
  Ico.eyeOff: 'eye-off',
  Ico.square: 'square',
  Ico.circle: 'circle',
  Ico.hand: 'hand',
  Ico.slash: 'slash',
  Ico.pentagon: 'pentagon',
  Ico.redo: 'redo',
  Ico.folderOpen: 'folder-open',
  Ico.save: 'save',
  Ico.sun: 'sun',
  Ico.moon: 'moon',
  Ico.upload: 'upload',
  Ico.download: 'download',
  Ico.fileCode: 'file-code',
  Ico.rotateCw: 'rotate-cw',
  Ico.rotateCcw: 'rotate-ccw',
  Ico.flipHorizontal: 'flip-horizontal',
  Ico.flipVertical: 'flip-vertical',
  Ico.grid: 'grid-lines',
  Ico.group: 'group',
  Ico.ungroup: 'ungroup',
  Ico.magnet: 'magnet',
  Ico.crop: 'crop',
  Ico.zoomIn: 'zoom-in',
  Ico.zoomOut: 'zoom-out',
  Ico.gitCommit: 'git-commit',
  Ico.rectangleHorizontal: 'rectangle',
  Ico.layers: 'layers',
  Ico.panelRight: 'panel-right',
  Ico.timerReset: 'timer-reset',
  Ico.shapes: 'shapes',
  Ico.library: 'library',
  Ico.smartphone: 'phone',
  Ico.spline: 'spline',
  Ico.filePlus: 'file-plus',
  Ico.link2: 'link-line',
  Ico.unlink2: 'unlink',
  Ico.scissors: 'scissors',
  Ico.squareDashed: 'select-area',
  Ico.play: 'play',
  Ico.pause: 'pause',
  Ico.stop: 'stop',
  Ico.arrowLeftRight: 'swap',
  Ico.pipette: 'pipette',
  Ico.slidersHorizontal: 'filter',
  Ico.palette: 'palette',
  Ico.folderPlus: 'folder-plus',
  Ico.sparkles: 'sparkles',
  Ico.scanLine: 'scan-line',
  Ico.scanEye: 'scan-eye',
  Ico.scan: 'scan',
  Ico.camera: 'camera',
  Ico.power: 'power',
  Ico.split: 'split',
  Ico.crosshair: 'crosshair',
  Ico.minimize2: 'minimize',
  Ico.wifiOff: 'wifi-off',
  Ico.unplug: 'unplug',
  Ico.tv: 'tv',
  Ico.clipboardPaste: 'paste',
  Ico.ban: 'ban',
  Ico.penTool: 'pen-tool',
  Ico.hexagon: 'hexagon',
  Ico.focus: 'focus',
  Ico.pin: 'tack',
  Ico.pinOff: 'tack-off',
  Ico.cpu: 'cpu',
  Ico.wrench: 'wrench',
  Ico.bookOpen: 'book',
  Ico.plug: 'plug',
  Ico.externalLink: 'open-external',
  Ico.keyRound: 'key',
  Ico.loader: 'loader',
  Ico.shieldCheck: 'shield-check',
  Ico.cloud: 'cloud',
  Ico.tablet: 'tablet',
  Ico.panelLeftClose: 'sidebar-close',
  Ico.messageSquareText: 'message-text',
  Ico.messagesSquare: 'messages',
  Ico.image: 'image',
  Ico.panelLeftOpen: 'sidebar-open',
  Ico.folderPen: 'folder-edit',
  Ico.gitBranch: 'git-branch',
  Ico.layoutPanelLeft: 'layout-panel',
  Ico.menu: 'menu',
  Ico.bot: 'bot',
  Ico.filePen: 'file-edit',
  Ico.messageCircleQuestion: 'message-question',
  Ico.reply: 'reply',
  Ico.arrowLeft: 'back',
  Ico.circleX: 'cancel',
  Ico.listChecks: 'checklist',
  Ico.history: 'history',
  Ico.foldVertical: 'fold',
  Ico.atSign: 'mention',
  Ico.attach: 'attach',
  Ico.bell: 'bell',
  Ico.bellOff: 'bell-off',
  Ico.bookmark: 'bookmark',
  Ico.calendar: 'calendar',
  Ico.heart: 'heart',
  Ico.help: 'help',
  Ico.layoutGrid: 'grid',
  Ico.mail: 'mail',
  Ico.mapPin: 'pin',
  Ico.mic: 'mic',
  Ico.paw: 'paw',
  Ico.shield: 'shield',
  Ico.smile: 'smile',
  Ico.tag: 'tag',
  Ico.unlock: 'unlock',
  Ico.user: 'user',
  Ico.users: 'users',
  Ico.wifi: 'wifi',
  Ico.bubbles: 'bubbles',
  Ico.baron: 'baron',
};

/// The apricot of the beans for an icon drawn in [color], or null for an icon
/// in one colour. Only an icon in plain ink has apricot beans: on an accent
/// fill, in a status colour or disabled, the colour already says something.
Color? beanColor(AppColors c, Color color) =>
    [
      c.textPrimary,
      c.textSecondary,
      c.iconPrimary,
      c.iconSecondary,
    ].contains(color)
    ? c.palette.spaceApricot
    : null;

/// Whether an icon of [size] logical pixels is the small drawing.
bool isSmallIcon(double size) => size < IconSize.xl.px;

/// Paints [icon] into the square [rect], for painters that draw icons inline.
/// Below [IconSize.xl] it is the small drawing, chunkier and with fewer
/// corners. With [bean] (see [beanColor]) its details take that colour. [filled]
/// fills the outline too (a filled star).
void paintIco(
  Canvas canvas,
  Ico icon,
  Rect rect,
  Color color, {
  Color? bean,
  bool filled = false,
}) {
  final set = isSmallIcon(rect.height) ? bubbleSmall : bubbleRegular;
  final strokes = set[icoDrawings[icon]]!;
  paintInk(canvas, rect, color, (ink) {
    for (final (width, d, bean: isBean) in strokes) {
      var path = strokePath(d);
      // A filled shape has no gap in its outline.
      if (filled && width > 0) path = Path.from(path)..close();
      final color = isBean ? bean ?? ink : ink;
      if (filled || width == 0) canvas.drawPath(path, Paint()..color = color);
      if (width > 0) canvas.drawPath(path, strokePaint(color, width));
    }
  });
}

/// Paints an [Ico], as [Icon20] does.
class IcoPainter extends CustomPainter {
  const IcoPainter(
    this.icon,
    this.color, {
    this.bean,
    this.filled = false,
    super.repaint,
  });

  final Ico icon;
  final Color color;
  final Color? bean;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) => paintIco(
    canvas,
    icon,
    Offset.zero & size,
    color,
    bean: bean,
    filled: filled,
  );

  @override
  bool shouldRepaint(IcoPainter old) =>
      old.icon != icon ||
      old.color != color ||
      old.bean != bean ||
      old.filled != filled;
}
