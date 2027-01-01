// The one button widget.

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/control_size.dart';
import '../foundation/pressable.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../menus/keycap.dart';
import '../status/spinner.dart';
import '../tokens.dart';
import 'label_lines.dart';

/// The colour a [Button] draws its ink, border and fill with.
enum ButtonTone {
  /// Neutral ink and the thread border.
  neutral,

  /// The accent colour.
  accent,

  /// The danger colour.
  danger,
}

/// The one button widget, built on `Pressable`. [tone], [fill] and [outline]
/// pick the look: [tone] picks the ink, border and fill colour, [fill] turns
/// the fill on and [outline] turns the border on. The presets
/// [Button.primary], [Button.secondary], [Button.quiet], [Button.danger] and
/// [Button.destructive] cover the common looks; [Button.icon] is the
/// icon-only form. Without a [size] a filled or outlined button is
/// `ControlSize.lg`, and `xxl` on a touch device; a quiet or icon-only one is
/// `sm`, and on a touch device its press area reaches past its layout box.
///
/// [icon] is a leading icon, [keyHint] a trailing key cap and [expand] fills
/// the available width. [color] overrides the ink on quiet and icon-only
/// buttons only. [busy] shows a `Spinner` in place of the leading icon (or in
/// a leading slot) and keeps the enabled colours while the control is
/// disabled.
///
/// [open] is for a button that opens a menu or folds something: it adds a
/// chevron at the end. In every other way the button stays what it is.
///
/// An icon-only button takes its semantics label as
/// `semanticLabel ?? tooltip ?? icon.name` and shows `tooltip ?? semanticLabel`
/// in its tooltip. On a labelled button [semanticLabel] is read instead of the
/// label.
class Button extends StatelessWidget {
  const Button({
    super.key,
    required String this.label,
    required this.intent,
    this.tone = ButtonTone.neutral,
    this.fill = false,
    this.outline = true,
    this.size,
    this.icon,
    this.expand = false,
    this.keyHint,
    this.color,
    this.tooltip,
    this.busy = false,
    this.selected = false,
    this.touchTarget = true,
    this.semanticLabel,
    this.open,
    this.fillTone = Tone.neutral,
  }) : glyph = null,
       radius = null,
       width = null,
       command = null;

  /// Accent fill: the primary action on a view.
  const Button.primary({
    super.key,
    required String this.label,
    required this.intent,
    this.size,
    this.icon,
    this.expand = false,
    this.keyHint,
    this.tooltip,
    this.busy = false,
    this.selected = false,
    this.touchTarget = true,
    this.semanticLabel,
    this.open,
  }) : tone = ButtonTone.accent,
       fill = true,
       outline = false,
       color = null,
       glyph = null,
       radius = null,
       width = null,
       command = null,
       fillTone = Tone.neutral;

  /// A sheet-filled, bordered second action.
  const Button.secondary({
    super.key,
    required String this.label,
    required this.intent,
    this.size,
    this.icon,
    this.expand = false,
    this.keyHint,
    this.tooltip,
    this.busy = false,
    this.selected = false,
    this.touchTarget = true,
    this.semanticLabel,
    this.open,
    this.fillTone = Tone.neutral,
  }) : tone = ButtonTone.neutral,
       fill = false,
       outline = true,
       color = null,
       glyph = null,
       radius = null,
       width = null,
       command = null;

  /// Text only on a hover surface.
  const Button.quiet({
    super.key,
    required String this.label,
    required this.intent,
    this.size,
    this.icon,
    this.expand = false,
    this.keyHint,
    this.color,
    this.tooltip,
    this.busy = false,
    this.selected = false,
    this.touchTarget = true,
    this.semanticLabel,
    this.open,
  }) : tone = ButtonTone.neutral,
       fill = false,
       outline = false,
       glyph = null,
       radius = null,
       width = null,
       command = null,
       fillTone = Tone.neutral;

  /// A bordered action coloured for a destructive step.
  const Button.danger({
    super.key,
    required String this.label,
    required this.intent,
    this.size,
    this.icon,
    this.expand = false,
    this.keyHint,
    this.tooltip,
    this.busy = false,
    this.selected = false,
    this.touchTarget = true,
    this.semanticLabel,
    this.open,
  }) : tone = ButtonTone.danger,
       fill = false,
       outline = true,
       color = null,
       glyph = null,
       radius = null,
       width = null,
       command = null,
       fillTone = Tone.neutral;

  /// A filled action coloured for a destructive step.
  const Button.destructive({
    super.key,
    required String this.label,
    required this.intent,
    this.size,
    this.icon,
    this.expand = false,
    this.keyHint,
    this.tooltip,
    this.busy = false,
    this.selected = false,
    this.touchTarget = true,
    this.semanticLabel,
    this.open,
  }) : tone = ButtonTone.danger,
       fill = true,
       outline = false,
       color = null,
       glyph = null,
       radius = null,
       width = null,
       command = null,
       fillTone = Tone.neutral;

  /// Icon-only. With [fill] or [outline] it is a block as tall as the labelled
  /// one, for a place beside a `Field`.
  const Button.icon(
    Ico this.icon, {
    super.key,
    required this.intent,
    this.size,
    this.glyph,
    this.color,
    this.radius,
    this.selected = false,
    this.width,
    this.semanticLabel,
    this.tooltip,
    this.command,
    this.busy = false,
    this.touchTarget = true,
    this.tone = ButtonTone.neutral,
    this.fill = false,
    this.outline = false,
    this.open,
    this.fillTone = Tone.neutral,
  }) : label = null,
       expand = false,
       keyHint = null;

  /// Visible label; null for an icon-only [Button.icon].
  final String? label;

  /// What a tap does. With no enabled Action for it the button is disabled.
  final Intent intent;

  /// The colour the look draws its ink, border and fill with.
  final ButtonTone tone;

  /// Whether the button has a filled surface.
  final bool fill;

  /// Whether the button has a border.
  final bool outline;

  /// The minimum height; null fits the look and the density.
  final ControlSize? size;

  /// A leading icon.
  final Ico? icon;

  /// Whether the button fills the available width. A [label] that does not fit
  /// in it goes on in a second line, and the button grows with it.
  final bool expand;

  /// The shortcut that does the same, shown after the label as a key cap.
  final String? keyHint;

  /// Ink override for quiet and icon-only buttons; ignored otherwise.
  final Color? color;

  /// Tooltip text; icon-only buttons default to [semanticLabel].
  final String? tooltip;

  /// Whether the button shows a spinner and ignores taps.
  final bool busy;

  /// Whether the button is selected.
  final bool selected;

  /// Whether touch density gives the control a target-sized hit area.
  final bool touchTarget;

  /// The glyph box for [Button.icon]; null uses `IconSize.lg`.
  final IconSize? glyph;

  /// The icon-only hit area's corner radius; null uses `Radii.md`.
  final double? radius;

  /// A wider hit area than [size], for an icon-only button with a label
  /// beside it.
  final double? width;

  /// Read instead of the label, when the label alone is not enough. On an
  /// icon-only button, null falls back to [tooltip] or the icon name.
  final String? semanticLabel;

  /// The registered command an icon-only button runs; the tooltip shows its
  /// shortcut.
  final String? command;

  /// Adds a chevron, for a button that opens a menu of the app's own or folds
  /// something: false while that is shut, true while it is open, which turns
  /// the chevron up. A screen reader hears which one it is. Null has no
  /// chevron.
  ///
  /// ```dart
  /// Button.quiet(label: 'Sort', open: sorting, intent: Run.open(pickSort))
  /// Button.icon(Ico.slidersHorizontal, outline: true, open: shown, …)
  /// ```
  ///
  /// `SelectButton` is the control for one value out of a list.
  final bool? open;

  /// The colour of the face of a neutral button with a border or a fill. It has
  /// no meaning: the label says what the button does. An accent, danger or
  /// quiet button keeps its own colours.
  final Tone fillTone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final iconOnly = label == null;
    // Pressable takes its fill and border as widget fields rather than from
    // its builder, so the enabled look is resolved here for the parts that
    // change with it. Pressable still resolves the action a tap runs.
    final needsLook = fill || outline;
    final live = busy || (needsLook && intentHandler(context, intent) != null);
    final quiet = !fill && !outline;
    final face =
        fillTone != Tone.neutral && tone == ButtonTone.neutral && !quiet
        ? c.tone(fillTone)
        : null;
    final background = face != null && live
        ? face.fill
        : fill
        ? (live ? _fill(c) : c.bgTertiary)
        : (outline ? c.bgPrimary : null);
    final hoverBackground = face?.hover ?? (fill ? _hover(c) : null);
    final pressedBackground = face?.pressed ?? (fill ? _pressed(c) : null);
    final block = fill || outline;
    final border = block
        ? Border.all(color: live ? _edge(c) : c.thread, width: Stroke.bold)
        : null;
    return Pressable(
      intent: intent,
      control: Button,
      controlKey: key,
      label: label,
      semanticLabel: iconOnly
          ? semanticLabel ?? tooltip ?? icon!.name
          : semanticLabel,
      tooltip: iconOnly ? tooltip ?? semanticLabel : tooltip,
      command: command,
      icon: icon,
      selected: selected,
      expanded: open,
      busy: busy,
      touchTarget: touchTarget,
      reachTarget: quiet,
      radius: radius ?? Radii.md,
      padding: iconOnly
          ? EdgeInsets.zero
          : EdgeInsets.symmetric(
              horizontal: quiet ? Space.sm : context.metrics.blockPadX,
            ),
      selectedColor: iconOnly ? c.bgPressed : null,
      background: background,
      hoverBackground: hoverBackground,
      pressedBackground: pressedBackground,
      border: border,
      depth: block ? Blocks.depth : 0,
      // A busy or switched-off button stays pushed in.
      held: block && (busy || !live),
      builder: (lookContext, state) => _look(lookContext, state),
    );
  }

  Color _fill(AppColors c) => switch (tone) {
    ButtonTone.neutral => c.bgPrimary,
    ButtonTone.accent => c.accent,
    ButtonTone.danger => c.palette.dangerInk,
  };

  Color _hover(AppColors c) => switch (tone) {
    ButtonTone.neutral => c.bgHover,
    ButtonTone.accent => c.accentHover,
    ButtonTone.danger => c.palette.dangerInk.withValues(alpha: Alpha.strong),
  };

  Color _pressed(AppColors c) => switch (tone) {
    ButtonTone.neutral => c.bgPressed,
    ButtonTone.accent => c.accentHover,
    ButtonTone.danger => _hover(c),
  };

  Color _edge(AppColors c) =>
      tone == ButtonTone.danger && !fill ? c.palette.dangerInk : c.edge;

  /// What a block's outline and side take from the control's height.
  double get _frame => fill || outline ? 2 * Stroke.bold + Blocks.depth : 0;

  /// Whether the button's own colour is behind its icon.
  bool get _tinted => fill && tone != ButtonTone.neutral;

  Color _ink(AppColors c, {required bool filled}) {
    if (filled) {
      return switch (tone) {
        ButtonTone.neutral => c.textPrimary,
        ButtonTone.accent => c.onAccent,
        ButtonTone.danger => c.dark ? c.onAccent : c.bgPrimary,
      };
    }
    return switch (tone) {
      ButtonTone.neutral => c.textPrimary,
      ButtonTone.accent => c.accentInk,
      ButtonTone.danger => c.palette.dangerInk,
    };
  }

  Widget _look(BuildContext context, PressableState state) {
    final on = state.enabled || state.busy;
    return label == null
        ? _iconLook(context, on, state.busy)
        : _labelLook(context, on, state.busy);
  }

  Widget _iconLook(BuildContext context, bool on, bool busy) {
    final c = context.colors;
    final block = fill || outline;
    final ink = !on
        ? c.textDisabled
        : block || tone != ButtonTone.neutral
        ? _ink(c, filled: fill)
        : color ?? c.iconSecondary;
    final glyph = this.glyph ?? IconSize.lg;
    final controlSize = size ?? (block ? context.blockSize : ControlSize.sm);
    final mark = busy
        ? Spinner(size: glyph, color: ink)
        : Icon20(icon!, size: glyph, color: ink, mono: _tinted);
    // The chevron makes the button wider; the icon keeps its place.
    final chevron = open == null ? 0.0 : Space.xxs + _chevronSize.px;
    return SizedBox(
      width:
          (width ?? controlSize.height + chevron) -
          (block ? 2 * Stroke.bold : 0),
      height: controlSize.height - _frame,
      child: Center(
        child: open == null
            ? mark
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [mark, const Gap(Space.xxs), _chevron(context, ink)],
              ),
      ),
    );
  }

  static const _chevronSize = IconSize.xs;
  static const _halfTurn = .5;

  /// Down while shut, turned up while [open].
  Widget _chevron(BuildContext context, Color ink) => AnimatedRotation(
    turns: open! ? _halfTurn : 0,
    duration: Motion.of(context).fast,
    curve: Motion.ease,
    child: Icon20(
      Ico.chevronDown,
      size: _chevronSize,
      color: ink,
      mono: _tinted,
    ),
  );

  Widget _leading(Color ink, IconSize size, {required bool busy}) => busy
      ? Spinner(size: size, color: ink)
      : Icon20(icon!, size: size, color: ink, mono: _tinted);

  Widget _labelLook(BuildContext context, bool on, bool busy) {
    final c = context.colors;
    final controlSize =
        size ?? (fill || outline ? context.blockSize : ControlSize.sm);
    if (fill || outline) {
      final ink = on ? _ink(c, filled: fill) : c.textDisabled;
      return _standardRow(context, ink, controlSize, busy: busy);
    }
    final compact = controlSize == ControlSize.xs;
    final labelStyle = compact ? context.type.uiSmall : context.type.ui;
    final inkOverride = color;
    final Color ink;
    if (!on) {
      ink = c.textDisabled;
    } else if (inkOverride != null) {
      ink = inkOverride == c.accent ? c.accentInk : inkOverride;
    } else {
      ink = _ink(c, filled: false);
    }
    final leadingSize = compact ? IconSize.xs : IconSize.md;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: controlSize.height),
      child: Center(
        widthFactor: expand ? null : 1,
        heightFactor: 1,
        child: icon == null && keyHint == null && open == null && !busy
            ? _text(context, ts(labelStyle, ink))
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null || busy) ...[
                    _leading(ink, leadingSize, busy: busy),
                    Gap(compact ? Space.xxs : Space.xs),
                  ],
                  Flexible(child: _text(context, ts(labelStyle, ink))),
                  if (keyHint != null) ...[
                    const Gap(Space.xs),
                    ExcludeSemantics(child: Keycap(keyHint!, color: ink)),
                  ],
                  if (open != null) ...[
                    Gap(compact ? Space.xxs : Space.xs),
                    _chevron(context, ink),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _text(BuildContext context, TextStyle style) {
    final wraps = expand || TwoLineLabels.of(context);
    return Text(
      label!,
      maxLines: wraps ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      textAlign: wraps ? TextAlign.center : null,
      // An icon stays next to the longer line.
      textWidthBasis: wraps ? TextWidthBasis.longestLine : null,
      style: style,
    );
  }

  Widget _standardRow(
    BuildContext context,
    Color ink,
    ControlSize controlSize, {
    required bool busy,
  }) {
    final row = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null || busy) ...[
          _leading(ink, IconSize.md, busy: busy),
          const Gap(Space.xs),
        ],
        Flexible(
          child: _text(
            context,
            ts(context.type.ui, ink, weight: Weight.strong),
          ),
        ),
        if (keyHint != null) ...[
          const Gap(Space.xs),
          ExcludeSemantics(child: Keycap(keyHint!, color: ink)),
        ],
        if (open != null) ...[const Gap(Space.xs), _chevron(context, ink)],
      ],
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: controlSize.height - _frame),
      // Center fills a bounded width and shrinks to the row in an unbounded
      // one, so an expanded button also works in a plain Row.
      child: expand ? Center(heightFactor: 1, child: row) : row,
    );
  }
}
