// Small pieces the transcript widgets share: icons, the text button,
// mono type without ligatures, and formatting helpers.

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat.dart';
import 'package:flutter/widgets.dart';

import '../shared/format.dart';
import '../shared/path_segments.dart';

const Ico glyphChevronDown = Ico.chevronDown;
const Ico glyphChevronRight = Ico.chevronRight;
const Ico glyphCheck = Ico.check;
const Ico glyphTerminal = Ico.terminal;
const Ico glyphArrowDown = Ico.arrowDown;
const Ico glyphFileText = Ico.page;
const Ico glyphFilePen = Ico.filePen;
const Ico glyphFilePlus = Ico.filePlus;
const Ico glyphListChecks = Ico.listChecks;
const Ico glyphEye = Ico.eye;
const Ico glyphCircleCheck = Ico.circleCheck;
const Ico glyphCircleX = Ico.circleX;

/// Mono text style without ligatures (NOTES.md, departure 9).
TextStyle monoStyle(TypeSpec spec, Color color, {Weight? weight}) =>
    ts(spec, color, weight: weight, mono: true).copyWith(
      fontFeatures: const [
        FontFeature.disable('calt'),
        FontFeature.disable('liga'),
      ],
    );

/// Whether the theme asks for touch-sized controls.
bool isTouch(BuildContext context) => context.bb.touch;

const _defaultTailParts = 2;

/// The last [parts] segments of [path] ("usage/mod.rs").
String tailPath(String path, {int parts = _defaultTailParts}) {
  final list = pathSegments(path);
  if (list.length <= parts) return list.join('/');
  return list.sublist(list.length - parts).join('/');
}

/// "48s", "1m 04s", "1h 02m".
String formatDuration(int ms) {
  final s = (ms / thousand).round();
  if (s < secondsPerMinute) return '${s < 1 ? 1 : s}s';
  final m = s ~/ secondsPerMinute;
  if (m < minutesPerHour) {
    return '${m}m ${twoDigits(s % secondsPerMinute)}s';
  }
  return '${m ~/ minutesPerHour}h ${twoDigits(m % minutesPerHour)}m';
}

/// "212 B", "2.1 KB", "3.4 MB".
String formatBytes(int bytes) {
  if (bytes < bytesPerKb) return '$bytes B';
  if (bytes < bytesPerKb * bytesPerKb) {
    return '${(bytes / bytesPerKb).toStringAsFixed(1)} KB';
  }
  return '${(bytes / (bytesPerKb * bytesPerKb)).toStringAsFixed(1)} MB';
}

const _closedChevronTurns = -.25;

/// The chevron of a disclosure: down when open, right (rotated down) shut.
class DisclosureChevron extends StatelessWidget {
  const DisclosureChevron({
    super.key,
    required this.open,
    this.size = IconSize.xs,
  });

  final bool open;
  final IconSize size;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    return AnimatedRotation(
      turns: open ? 0 : _closedChevronTurns,
      duration: Motion.of(context).fast,
      curve: Motion.ease,
      child: Icon20(
        glyphChevronDown,
        size: size,
        color: t.colors.iconTertiary,
      ),
    );
  }
}
