// Buttons: the one button widget, its forwards and the shared task box.

import 'package:flutter/widgets.dart';

import 'actions.dart';
import 'hover.dart';
import 'icons.dart';
import 'tokens.dart';
import 'layout.dart';
import 'modal.dart' show Spinner;
import 'palette/command_palette.dart' show Keycap;
import 'pressable.dart';

/// The look a [Button] draws.
enum ButtonKind {
  /// The accent-filled primary action on a view.
  primary,

  /// A sheet-filled, bordered action; [Button.danger] colours it for a
  /// destructive step.
  secondary,

  /// Text only on a hover surface.
  quiet,
}

/// The one button widget, built on `Pressable`. [kind] picks the look:
/// [ButtonKind.primary], [ButtonKind.secondary] or [ButtonKind.quiet];
/// [Button.icon] is the icon-only form. [size] defaults to `ControlSize.xl`
/// for primary and secondary, `ControlSize.sm` for quiet and icon-only.
///
/// [icon] is a leading icon, [keyHint] a trailing key cap and [expand] fills
/// the available width. [danger] colours the label and border on secondary
/// and the label on quiet; it is not supported on primary, which asserts.
/// [color] overrides the ink on quiet and icon-only buttons only. [busy] shows
/// a `Spinner` in place of the leading icon (or in a leading slot) and keeps
/// the enabled colours while the control is disabled.
///
/// An icon-only button takes its semantics label as
/// `semanticLabel ?? tooltip ?? icon.name` and shows `tooltip ?? semanticLabel`
/// in its tooltip. [markAs] is for the kit's forwards only: it sets the type
/// the control inventory sees, so `PrimaryButton`, `SecondaryButton`,
/// `TextBtn` and `IconBtn` keep their old names. A direct [Button] marks as
/// [Button].
class Button extends StatelessWidget {
  const Button({
    super.key,
    required String this.label,
    required this.intent,
    this.kind = ButtonKind.secondary,
    this.size,
    this.icon,
    this.danger = false,
    this.expand = false,
    this.keyHint,
    this.color,
    this.tooltip,
    this.busy = false,
    this.selected = false,
    this.touchTarget = true,
    this.markAs,
    this.controlKey,
  }) : glyph = null,
       radius = null,
       width = null,
       semanticLabel = null,
       command = null,
       assert(
         kind != ButtonKind.primary || !danger,
         'Primary buttons do not take danger.',
       );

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
       kind = ButtonKind.quiet,
       danger = false,
       expand = false,
       keyHint = null;

  /// Visible label; null for an icon-only [Button.icon].
  final String? label;

  /// What a tap does. With no enabled Action for it the button is disabled.
  final Intent intent;

  /// The look; [Button.icon] is always [ButtonKind.quiet].
  final ButtonKind kind;

  /// The minimum height; null uses the kind's default.
  final ControlSize? size;

  /// A leading icon.
  final Ico? icon;

  /// Whether a destructive step colours the secondary or quiet look.
  final bool danger;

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

  /// Replaces the icon-only semantics label; null falls back to [tooltip] or
  /// the icon name.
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
    final needsLook =
        kind == ButtonKind.primary ||
        (kind == ButtonKind.secondary && danger);
    final live = busy || (needsLook && intentHandler(context, intent) != null);
    return Pressable(
      intent: intent,
      control: markAs ?? Button,
      controlKey: controlKey ?? key,
      label: label,
      semanticLabel: iconOnly
          ? semanticLabel ?? tooltip ?? icon!.name
          : null,
      tooltip: iconOnly ? tooltip ?? semanticLabel : tooltip,
      command: command,
      icon: icon,
      selected: selected,
      busy: busy,
      touchTarget: touchTarget,
      radius: radius ?? Radii.md,
      padding: iconOnly
          ? EdgeInsets.zero
          : EdgeInsets.symmetric(
              horizontal: kind == ButtonKind.quiet ? Space.sm : Space.md,
            ),
      selectedColor: iconOnly ? c.bgPressed : null,
      background: kind == ButtonKind.primary
          ? (live ? c.accent : c.bgTertiary)
          : kind == ButtonKind.secondary
          ? c.bgPrimary
          : null,
      hoverBackground: kind == ButtonKind.primary ? c.accentHover : null,
      pressedBackground: kind == ButtonKind.primary ? c.accentHover : null,
      border: kind == ButtonKind.secondary
          ? Border.all(
              color: danger && live
                  ? c.inlineCodeText.withValues(alpha: Alpha.muted)
                  : c.thread,
            )
          : null,
      builder: (lookContext, state) => _look(lookContext, state),
    );
  }

  Widget _look(BuildContext context, PressableState state) {
    final on = state.enabled || state.busy;
    return label == null ? _iconLook(context, on) : _labelLook(context, on);
  }

  Widget _iconLook(BuildContext context, bool on) {
    final c = context.colors;
    final ink = on ? (color ?? c.iconSecondary) : c.textDisabled;
    final glyph = this.glyph ?? IconSize.lg;
    final controlSize = size ?? ControlSize.sm;
    return SizedBox(
      width: width ?? controlSize.height,
      height: controlSize.height,
      child: Center(
        child: busy
            ? Spinner(size: glyph, color: ink)
            : Icon20(icon!, size: glyph, color: ink),
      ),
    );
  }

  Widget _leading(Color ink, IconSize size) => busy
      ? Spinner(size: size, color: ink)
      : Icon20(icon!, size: size, color: ink);

  Widget _labelLook(BuildContext context, bool on) {
    final c = context.colors;
    final controlSize =
        size ?? (kind == ButtonKind.quiet ? ControlSize.sm : ControlSize.xl);
    switch (kind) {
      case ButtonKind.primary:
        final ink = on ? c.accentInk : c.textDisabled;
        return _standardRow(context, ink, controlSize);
      case ButtonKind.secondary:
        final ink = !on
            ? c.textDisabled
            : danger
            ? c.inlineCodeText
            : c.textPrimary;
        return _standardRow(context, ink, controlSize);
      case ButtonKind.quiet:
        final compact = controlSize == ControlSize.xs;
        final labelStyle = compact ? context.type.uiSmall : context.type.ui;
        final ink = !on
            ? c.textDisabled
            : color == c.accent
            ? c.accentText
            : (color ?? (danger ? c.inlineCodeText : c.textPrimary));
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
                    mainAxisAlignment: expand
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.start,
                    mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                    children: [
                      if (icon != null || busy) ...[
                        _leading(ink, leadingSize),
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
                        Keycap(keyHint!, color: ink),
                      ],
                    ],
                  ),
          ),
        );
    }
  }

  Widget _standardRow(
    BuildContext context,
    Color ink,
    ControlSize controlSize,
  ) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: controlSize.height),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (icon != null || busy) ...[
          _leading(ink, IconSize.md),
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
          Keycap(keyHint!, color: ink),
        ],
      ],
    ),
  );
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
  Widget build(BuildContext context) => Button(
    label: label,
    intent: intent,
    markAs: PrimaryButton,
    controlKey: key,
    kind: ButtonKind.primary,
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
  Widget build(BuildContext context) => Button(
    label: label,
    intent: intent,
    markAs: SecondaryButton,
    controlKey: key,
    kind: ButtonKind.secondary,
    size: size,
    icon: icon,
    danger: danger,
    expand: expand,
    keyHint: keyHint,
    touchTarget: false,
  );
}

/// The shared task box used by Today, the editor and database cells.
class StacksCheckbox extends StatelessWidget {
  const StacksCheckbox({
    super.key,
    required this.checked,
    this.size = Sizes.checkbox,
    this.intent,
    this.fill,
    this.ink,
  });
  final bool checked;
  final double size;

  /// The Intent for the new checked state; null draws a read-only box, in its
  /// normal look. With no enabled Action for it the box is inert and drawn
  /// disabled (half strength, checked or not still readable).
  final Intent Function(bool checked)? intent;
  final Color? fill, ink;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final change = valueHandler<bool>(context, intent, !checked);
    return ControlMark(
      intent: intent?.call(!checked),
      control: runtimeType,
      controlKey: key,
      isValue: true,
      enabled: change != null,
      child: Semantics(
        checked: checked,
        child: Opacity(
          opacity: intent != null && change == null ? Alpha.muted : 1,
          child: Hover(
            onTap: change == null ? null : () => change(!checked),
            borderRadius: context.shape.ctl,
            child: AnimatedContainer(
              duration: Motion.of(context).fast,
              curve: Motion.settle,
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: checked ? (fill ?? c.accent) : null,
                borderRadius: context.shape.ctl,
                border: Border.all(
                  color: checked ? (fill ?? c.accent) : c.threadStrong,
                  width: Stroke.regular,
                ),
              ),
              child: checked
                  ? Icon20(
                      Ico.check,
                      size: IconSize.sm,
                      color: ink ?? c.accentInk,
                    )
                  : null,
            ),
          ),
        ),
      ),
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
  Widget build(BuildContext context) => Button(
    label: label,
    intent: intent,
    markAs: TextBtn,
    controlKey: key,
    kind: ButtonKind.quiet,
    size: size,
    icon: icon,
    keyHint: keyHint,
    color: color,
    touchTarget: false,
  );
}
