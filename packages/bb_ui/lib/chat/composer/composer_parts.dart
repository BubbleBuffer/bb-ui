// Small pieces the composer widgets share: Lucide glyphs, the kit's buttons
// (the mockup's .btn, .btn-text and .btn-icon), the key hint, a dashed outline
// and the "waiting 12m" label.
//
// Everything reads BbTheme roles; sizes follow the mockup's app.css. Touch
// sizing follows the form factor (NOTES.md, departure 5): 40 px controls and
// no key hints on a phone-sized window.

import 'dart:async';
import 'dart:math' as math;

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat.dart';
import 'package:flutter/widgets.dart';

import '../../foundation/local_intent.dart';
import '../shared/format.dart';
import '../shared/kit_icon.dart';
import '../shared/path_segments.dart';

export '../shared/kit_icon.dart' show KitIcon;

const _waitRefresh = Duration(seconds: 30);

/// The Lucide glyphs the composer widgets draw (all three stroke weights): bb_ui's
/// [Ico] glyphs where it has them.
abstract final class ComposerGlyphs {
  static final LucideGlyph square = icoGlyphs[Ico.square]!;
  static final LucideGlyph arrowUp = icoGlyphs[Ico.arrowUp]!;
  static final LucideGlyph arrowDown = icoGlyphs[Ico.arrowDown]!;
  static final LucideGlyph chevronDown = icoGlyphs[Ico.chevronDown]!;
  static final LucideGlyph clock = icoGlyphs[Ico.clock]!;
  static final LucideGlyph fileText = icoGlyphs[Ico.page]!;
  static final LucideGlyph filePen = icoGlyphs[Ico.filePen]!;
  static final LucideGlyph terminal = icoGlyphs[Ico.terminal]!;
  static final LucideGlyph globe = icoGlyphs[Ico.globe]!;
  static final LucideGlyph search = icoGlyphs[Ico.search]!;
  static final LucideGlyph wrench = icoGlyphs[Ico.wrench]!;
  static final LucideGlyph check = icoGlyphs[Ico.check]!;
  static final LucideGlyph messageSquare = icoGlyphs[Ico.comment]!;
  static final LucideGlyph messageCircleQuestion =
      icoGlyphs[Ico.messageCircleQuestion]!;
}

/// Whether the user points by touch: touch controls, no key hints.
bool isTouch(BbTheme t) => t.touch;

/// The height of the agent's buttons (`--ctl-h`: 32 with a pointer, 48 by
/// touch: bb-ui's mobile control, the smallest comfortable touch target).
double controlHeight(BbTheme t) =>
    isTouch(t) ? ControlSize.xxl.height : t.layout.controlHeight;

/// How a [KitButton] looks.
enum KitButtonKind {
  /// The solid accent button (Approve, Send).
  primary,

  /// The surface button with a thread outline (For session, Stop).
  secondary,

  /// Text on a hover surface (Review diff, Edit, Back).
  quiet,

  /// A secondary button in the danger ink (Deny in the reason state).
  danger,
}

/// The kit's button. [iconOnly] uses the kit's icon-only button with the label
/// as its semantics label.
class KitButton extends StatelessWidget {
  const KitButton({
    super.key,
    required this.label,
    required this.onTap,
    this.kind = KitButtonKind.secondary,
    this.icon,
    this.keyHint,
    this.iconOnly = false,
    this.height,
    this.expand = false,
    this.semanticLabel,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onTap;
  final KitButtonKind kind;
  final Ico? icon;

  /// A key hint such as `1`; hidden on touch.
  final String? keyHint;
  final bool iconOnly;

  /// Defaults to [ControlSize.md] for bordered and filled buttons and
  /// [ControlSize.sm] for quiet and icon-only ones; [ControlSize.xxl] and
  /// [ControlSize.xl] on touch.
  final ControlSize? height;

  /// Whether the button fills the width its parent gives it.
  final bool expand;

  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final touch = context.bb.touch;
    final quiet = kind == KitButtonKind.quiet;
    final intent = LocalIntent(onTap ?? () {});
    final hint = touch ? null : keyHint;
    final Widget button;
    if (iconOnly && icon != null) {
      button = Button.icon(
        icon!,
        intent: intent,
        size: height ?? (touch ? ControlSize.xl : ControlSize.sm),
        glyph: IconSize.xs,
        semanticLabel: semanticLabel ?? label,
      );
    } else {
      final size =
          height ??
          switch ((touch, quiet)) {
            (true, true) => ControlSize.xl,
            (true, false) => ControlSize.xxl,
            (false, true) => ControlSize.sm,
            (false, false) => ControlSize.md,
          };
      button = switch (kind) {
        KitButtonKind.primary => Button.primary(
          label: label,
          intent: intent,
          size: size,
          expand: expand,
          icon: icon,
          keyHint: hint,
          semanticLabel: semanticLabel,
        ),
        KitButtonKind.secondary => Button.secondary(
          label: label,
          intent: intent,
          size: size,
          expand: expand,
          icon: icon,
          keyHint: hint,
          semanticLabel: semanticLabel,
        ),
        KitButtonKind.quiet => Button.quiet(
          label: label,
          intent: intent,
          size: size,
          expand: expand,
          icon: icon,
          keyHint: hint,
          semanticLabel: semanticLabel,
        ),
        KitButtonKind.danger => Button.danger(
          label: label,
          intent: intent,
          size: size,
          expand: expand,
          icon: icon,
          keyHint: hint,
          semanticLabel: semanticLabel,
        ),
      };
    }
    return LocalActions(enabled: onTap != null, child: button);
  }
}

/// A small square icon button (`.btn-icon`).
class KitIconButton extends StatelessWidget {
  const KitIconButton(
    this.glyph, {
    super.key,
    required this.label,
    required this.onTap,
    this.size,
  });

  final Ico glyph;

  /// The semantics label.
  final String label;
  final VoidCallback? onTap;

  /// Defaults to [ControlSize.sm], or [ControlSize.xl] on touch.
  final ControlSize? size;

  @override
  Widget build(BuildContext context) {
    final touch = context.bb.touch;
    return LocalActions(
      enabled: onTap != null,
      child: Button.icon(
        glyph,
        intent: LocalIntent(onTap ?? () {}),
        size: size ?? (touch ? ControlSize.xl : ControlSize.sm),
        glyph: IconSize.xs,
        semanticLabel: label,
      ),
    );
  }
}

/// The surface of the approval and question bars: the `ApprovalCard` look
/// (surface, thread outline, panel radius, hairline shadow).
class BarSurface extends StatelessWidget {
  const BarSurface({super.key, required this.padding, required this.child});

  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: Radii.panel,
        border: Border.all(color: t.thread),
        boxShadow: t.colors.seam,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// A dashed rounded outline around [child] (the queued row).
class DashedOutline extends StatelessWidget {
  const DashedOutline({
    super.key,
    required this.color,
    required this.radius,
    required this.child,
  });

  final Color color;
  final BorderRadius radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _DashedPainter(color, radius),
    child: child,
  );
}

class _DashedPainter extends CustomPainter {
  const _DashedPainter(this.color, this.radius);

  final Color color;
  final BorderRadius radius;

  static const _dash = 4.0, _gap = 3.0, _inset = .5;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(radius.toRRect((Offset.zero & size).deflate(_inset)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = Stroke.hair;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(
          metric.extractPath(d, math.min(d + _dash, metric.length)),
          paint,
        );
        d += _dash + _gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPainter old) =>
      old.color != color || old.radius != radius;
}

/// "waiting 12m": how long a request has waited. Approvals and questions
/// never expire, so this is an age, never a countdown.
String formatWaiting(DateTime requestedAt, DateTime now) {
  final d = now.difference(requestedAt);
  if (d.inMinutes < 1) return 'waiting <1m';
  if (d.inMinutes < minutesPerHour) return 'waiting ${d.inMinutes}m';
  if (d.inHours < hoursPerDay) {
    final m = d.inMinutes % minutesPerHour;
    return m == 0 ? 'waiting ${d.inHours}h' : 'waiting ${d.inHours}h ${m}m';
  }
  return 'waiting ${d.inDays}d';
}

/// The tail of [path] for the action line: `…/usage/mod.rs`. Leading `./` and
/// `../` are dropped; a path of one or two segments is kept whole.
String shortenPath(String path) {
  final segments = [
    for (final s in pathSegments(path))
      if (s != '.' && s != '..') s,
  ];
  if (segments.length <= 2) return segments.join('/');
  return '…/${segments.sublist(segments.length - 2).join('/')}';
}

/// A clock icon with "waiting 12m", refreshed every 30 s. [now] replaces the
/// wall clock (tests, the gallery).
class WaitingLabel extends StatefulWidget {
  const WaitingLabel({super.key, required this.requestedAt, this.now});

  final DateTime requestedAt;
  final DateTime? now;

  @override
  State<WaitingLabel> createState() => _WaitingLabelState();
}

class _WaitingLabelState extends State<WaitingLabel> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(WaitingLabel old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.now == null && _timer == null) {
      _timer = Timer.periodic(_waitRefresh, (_) {
        if (mounted) setState(() {});
      });
    } else if (widget.now != null) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    final now = widget.now ?? DateTime.now();
    final text = formatWaiting(widget.requestedAt, now);
    return AppTooltip(
      label: 'Requested ${text.substring('waiting '.length)} ago',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          KitIcon(ComposerGlyphs.clock, size: IconSize.xs, color: t.muted),
          const Gap(Space.xxs),
          Text(
            text,
            maxLines: 1,
            softWrap: false,
            style: ts(t.typeScale.uiSmall, t.muted),
          ),
        ],
      ),
    );
  }
}
