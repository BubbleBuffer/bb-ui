// Buttons: the one button widget, its forwards and the shared task box.

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/control_size.dart';
import '../foundation/pressable.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../menus/keycap.dart';
import '../status/spinner.dart';
import '../tokens.dart';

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
/// `sm`, and `lg` on a touch device.
///
/// [icon] is a leading icon, [keyHint] a trailing key cap and [expand] fills
/// the available width. [color] overrides the ink on quiet and icon-only
/// buttons only. [busy] shows a `Spinner` in place of the leading icon (or in
/// a leading slot) and keeps the enabled colours while the control is
/// disabled.
///
/// An icon-only button takes its semantics label as
/// `semanticLabel ?? tooltip ?? icon.name` and shows `tooltip ?? semanticLabel`
/// in its tooltip. On a labelled button [semanticLabel] is read instead of the
/// label. [markAs] is for the kit's forwards only: it sets the type the control
/// inventory sees, so `PrimaryButton`, `SecondaryButton`, `TextBtn`, `IconBtn`,
/// `OutlineButton` and `DialogButton` keep their old names. A direct [Button]
/// marks as [Button].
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
    this.markAs,
    this.controlKey,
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
    this.markAs,
    this.controlKey,
  }) : tone = ButtonTone.accent,
       fill = true,
       outline = false,
       color = null,
       glyph = null,
       radius = null,
       width = null,
       command = null;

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
    this.markAs,
    this.controlKey,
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
    this.markAs,
    this.controlKey,
  }) : tone = ButtonTone.neutral,
       fill = false,
       outline = false,
       glyph = null,
       radius = null,
       width = null,
       command = null;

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
    this.markAs,
    this.controlKey,
  }) : tone = ButtonTone.danger,
       fill = false,
       outline = true,
       color = null,
       glyph = null,
       radius = null,
       width = null,
       command = null;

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
    this.markAs,
    this.controlKey,
  }) : tone = ButtonTone.danger,
       fill = true,
       outline = false,
       color = null,
       glyph = null,
       radius = null,
       width = null,
       command = null;

  /// Icon-only.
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
    this.markAs,
    this.controlKey,
  }) : label = null,
       tone = ButtonTone.neutral,
       fill = false,
       outline = false,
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

  /// Whether the button fills the available width.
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

  /// The type `ControlMark.control` reports. For the kit's forwards only.
  final Type? markAs;

  /// The key `ControlMark` reports; defaults to the widget's [key]. For the
  /// kit's forwards only, so a forward's key is not duplicated on its child.
  final Key? controlKey;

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
    final background = fill
        ? (live ? _fill(c) : c.bgTertiary)
        : (outline ? c.bgPrimary : null);
    final hoverBackground = fill ? _hover(c) : null;
    final pressedBackground = fill ? _pressed(c) : null;
    final block = fill || outline;
    final border = block
        ? Border.all(color: live ? _edge(c) : c.thread, width: Stroke.bold)
        : null;
    return Pressable(
      intent: intent,
      control: markAs ?? Button,
      controlKey: controlKey ?? key,
      label: label,
      semanticLabel: iconOnly
          ? semanticLabel ?? tooltip ?? icon!.name
          : semanticLabel,
      tooltip: iconOnly ? tooltip ?? semanticLabel : tooltip,
      command: command,
      icon: icon,
      selected: selected,
      busy: busy,
      touchTarget: touchTarget,
      radius: radius ?? Radii.md,
      padding: iconOnly
          ? EdgeInsets.zero
          : EdgeInsets.symmetric(horizontal: quiet ? Space.sm : Space.md),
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
        ButtonTone.accent => c.accentInk,
        ButtonTone.danger => c.dark ? c.accentInk : c.bgPrimary,
      };
    }
    return switch (tone) {
      ButtonTone.neutral => c.textPrimary,
      ButtonTone.accent => c.accentText,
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
    final ink = on ? (color ?? c.iconSecondary) : c.textDisabled;
    final glyph = this.glyph ?? IconSize.lg;
    final controlSize = size ?? context.quietSize;
    return SizedBox(
      width: (width ?? controlSize.height) - (_frame > 0 ? 2 * Stroke.bold : 0),
      height: controlSize.height - _frame,
      child: Center(
        child: busy
            ? Spinner(size: glyph, color: ink)
            : Icon20(icon!, size: glyph, color: ink, mono: _tinted),
      ),
    );
  }

  Widget _leading(Color ink, IconSize size, {required bool busy}) => busy
      ? Spinner(size: size, color: ink)
      : Icon20(icon!, size: size, color: ink, mono: _tinted);

  Widget _labelLook(BuildContext context, bool on, bool busy) {
    final c = context.colors;
    final controlSize =
        size ?? (fill || outline ? context.blockSize : context.quietSize);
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
      ink = inkOverride == c.accent ? c.accentText : inkOverride;
    } else {
      ink = _ink(c, filled: false);
    }
    final leadingSize = compact ? IconSize.xs : IconSize.md;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: controlSize.height),
      child: Center(
        widthFactor: expand ? null : 1,
        heightFactor: 1,
        child: icon == null && keyHint == null && !busy
            ? Text(
                label!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ts(labelStyle, ink),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null || busy) ...[
                    _leading(ink, leadingSize, busy: busy),
                    Gap(compact ? Space.xxs : Space.xs),
                  ],
                  Flexible(
                    child: Text(
                      label!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(labelStyle, ink),
                    ),
                  ),
                  if (keyHint != null) ...[
                    const Gap(Space.xs),
                    ExcludeSemantics(child: Keycap(keyHint!, color: ink)),
                  ],
                ],
              ),
      ),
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
          child: Text(
            label!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ts(context.type.ui, ink, weight: Weight.strong),
          ),
        ),
        if (keyHint != null) ...[
          const Gap(Space.xs),
          ExcludeSemantics(child: Keycap(keyHint!, color: ink)),
        ],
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

/// A square icon button: a [size] hit area with a [glyph]-sized icon.
/// Forwards to [Button]; kept until apps have moved.
class IconBtn extends StatelessWidget {
  const IconBtn(
    this.icon, {
    super.key,
    required this.intent,
    this.size = ControlSize.sm,
    this.glyph = IconSize.lg,
    this.color,
    this.radius = Radii.md,
    this.selected = false,
    this.width,
    this.semanticLabel,
    this.tooltip,
    this.command,
  });
  final Ico icon;

  /// What a tap does. With no enabled Action for it the button is disabled.
  final Intent intent;
  final ControlSize size;
  final IconSize glyph;
  final double radius;

  /// A wider hit area than [size], for a button with a label beside it.
  final double? width;
  final Color? color;
  final bool selected;
  final String? semanticLabel;

  /// Tooltip text; defaults to [semanticLabel]. Buttons without either
  /// get no tooltip.
  final String? tooltip;

  /// The registered command this button runs; the tooltip shows its shortcut.
  final String? command;

  @override
  Widget build(BuildContext context) => Button.icon(
    icon,
    intent: intent,
    markAs: IconBtn,
    controlKey: key,
    size: size,
    glyph: glyph,
    color: color,
    radius: radius,
    selected: selected,
    width: width,
    semanticLabel: semanticLabel,
    tooltip: tooltip,
    command: command,
    touchTarget: false,
  );
}

/// The accent-coloured button (for example "New page" on desktop home). With
/// no enabled Action for [intent] it is drawn disabled. [expand] fills the
/// available width.
/// Forwards to [Button]; kept until apps have moved.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.intent,
    this.size = ControlSize.xl,
    this.icon,
    this.expand = false,
    this.keyHint,
  });
  final String label;
  final Intent intent;
  final ControlSize size;
  final Ico? icon;
  final bool expand;

  /// The shortcut that does the same, shown after the label as a key cap.
  final String? keyHint;
  @override
  Widget build(BuildContext context) => Button.primary(
    label: label,
    intent: intent,
    markAs: PrimaryButton,
    controlKey: key,
    size: size,
    icon: icon,
    expand: expand,
    keyHint: keyHint,
    touchTarget: false,
  );
}

/// A sheet-coloured, thread-bordered secondary action. With no enabled Action
/// for [intent] it is drawn disabled; [danger] colours the label and border for a destructive step.
/// It is as wide as its content unless the parent forces a width; [expand]
/// fills the available width.
/// Forwards to [Button]; kept until apps have moved.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.intent,
    this.size = ControlSize.xl,
    this.icon,
    this.danger = false,
    this.expand = false,
    this.keyHint,
  });
  final String label;
  final Intent intent;
  final ControlSize size;
  final Ico? icon;
  final bool danger;
  final bool expand;

  /// The shortcut that does the same, shown after the label as a key cap.
  final String? keyHint;
  @override
  Widget build(BuildContext context) {
    if (danger) {
      return Button.danger(
        label: label,
        intent: intent,
        markAs: SecondaryButton,
        controlKey: key,
        size: size,
        icon: icon,
        expand: expand,
        keyHint: keyHint,
        touchTarget: false,
      );
    }
    return Button.secondary(
      label: label,
      intent: intent,
      markAs: SecondaryButton,
      controlKey: key,
      size: size,
      icon: icon,
      expand: expand,
      keyHint: keyHint,
      touchTarget: false,
    );
  }
}

/// A text-only button on a hover surface (for example "Share").
///
/// [size] `ControlSize.xs` is the compact form for a button in a row of small
/// text: the label is set in the small type and the icon is 14 px. The label
/// ends in an ellipsis when the button is narrower than it.
/// Forwards to [Button]; kept until apps have moved.
class TextBtn extends StatelessWidget {
  const TextBtn(
    this.label, {
    super.key,
    required this.intent,
    this.size = ControlSize.sm,
    this.color,
    this.icon,
    this.keyHint,
  });
  final String label;
  final Intent intent;
  final ControlSize size;
  final Color? color;

  /// A leading icon, drawn in the label's colour.
  final Ico? icon;

  /// The shortcut that does the same, shown after the label as a key cap.
  final String? keyHint;

  @override
  Widget build(BuildContext context) => Button.quiet(
    label: label,
    intent: intent,
    markAs: TextBtn,
    controlKey: key,
    size: size,
    icon: icon,
    keyHint: keyHint,
    color: color,
    touchTarget: false,
  );
}
