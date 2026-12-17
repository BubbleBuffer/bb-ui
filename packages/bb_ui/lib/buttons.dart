// Buttons: square icon buttons, the accent button and plain text buttons.

import 'package:flutter/widgets.dart';

import 'actions.dart';
import 'hover.dart';
import 'icons.dart';
import 'tokens.dart';
import 'tooltip.dart';
import 'layout.dart';
import 'palette/command_palette.dart' show Keycap;

/// A square icon button: a [size] hit area with a [glyph]-sized icon.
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
  Widget build(BuildContext context) {
    final c = context.colors;
    final tip = tooltip ?? semanticLabel;
    final button = Semantics(
      button: true,
      enabled: intentHandler(context, intent) != null,
      label: semanticLabel ?? tooltip ?? icon.name,
      child: Hover(
        onTap: intentHandler(context, intent),
        radius: radius,
        selected: selected,
        selectedColor: c.bgPressed,
        child: SizedBox(
          width: width ?? size.height,
          height: size.height,
          child: Center(
            child: Icon20(
              icon,
              size: glyph,
              color: intentHandler(context, intent) == null
                  ? c.textDisabled
                  : (color ?? c.iconSecondary),
            ),
          ),
        ),
      ),
    );
    return ControlMark(
      intent: intent,
      control: runtimeType,
      controlKey: key,
      enabled: intentHandler(context, intent) != null,
      tooltip: tip,
      semanticLabel: semanticLabel,
      icon: icon,
      child: tip == null
          ? button
          : AppTooltip(label: tip, command: command, child: button),
    );
  }
}

/// The accent-coloured button (for example "New page" on desktop home). With
/// no enabled Action for [intent] it is drawn disabled. [expand] fills the
/// available width.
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
  Widget build(BuildContext context) {
    final c = context.colors;
    final onTap = intentHandler(context, intent);
    final enabled = onTap != null;
    final ink = enabled ? c.accentInk : c.textDisabled;
    return ControlMark(
      intent: intent,
      control: runtimeType,
      controlKey: key,
      enabled: enabled,
      label: label,
      icon: icon,
      child: Semantics(
        button: true,
        enabled: enabled,
        child: Hover(
          onTap: onTap,
          borderRadius: context.shape.ctl,
          background: enabled ? c.accent : c.bgTertiary,
          hoverBackground: c.accentHover,
          pressedBackground: c.accentHover,
          padding: const EdgeInsets.symmetric(horizontal: Space.md),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: size.height),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon20(icon!, size: IconSize.md, color: ink),
                  const Gap(Space.xs),
                ],
                Flexible(
                  child: Text(
                    label,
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
          ),
        ),
      ),
    );
  }
}

/// A sheet-coloured, thread-bordered secondary action. With no enabled Action
/// for [intent] it is drawn disabled; [danger] colours the label and border for a destructive step.
/// It is as wide as its content unless the parent forces a width; [expand]
/// fills the available width.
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
    final c = context.colors;
    final onTap = intentHandler(context, intent);
    final enabled = onTap != null;
    final ink = !enabled
        ? c.textDisabled
        : danger
        ? c.inlineCodeText
        : c.textPrimary;
    return ControlMark(
      intent: intent,
      control: runtimeType,
      controlKey: key,
      enabled: enabled,
      label: label,
      icon: icon,
      child: Semantics(
        button: true,
        enabled: enabled,
        child: Hover(
          onTap: onTap,
          background: c.bgPrimary,
          border: Border.all(
            color: danger && enabled
                ? c.inlineCodeText.withValues(alpha: Alpha.muted)
                : c.thread,
          ),
          borderRadius: context.shape.ctl,
          padding: const EdgeInsets.symmetric(horizontal: Space.md),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: size.height),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon20(icon!, size: IconSize.md, color: ink),
                  const Gap(Space.xs),
                ],
                Flexible(
                  child: Text(
                    label,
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
          ),
        ),
      ),
    );
  }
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
  Widget build(BuildContext context) {
    final c = context.colors;
    final compact = size == ControlSize.xs;
    final labelStyle = compact ? context.type.uiSmall : context.type.ui;
    final ink = intentHandler(context, intent) == null
        ? c.textDisabled
        : color == c.accent
        ? c.accentText
        : (color ?? c.textPrimary);
    return ControlMark(
      intent: intent,
      control: runtimeType,
      controlKey: key,
      enabled: intentHandler(context, intent) != null,
      label: label,
      icon: icon,
      child: Semantics(
        button: true,
        enabled: intentHandler(context, intent) != null,
        child: Hover(
          radius: Radii.md,
          onTap: intentHandler(context, intent),
          padding: const EdgeInsets.symmetric(horizontal: Space.sm),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: size.height),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: icon == null && keyHint == null
                  ? Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(labelStyle, ink),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[
                          Icon20(
                            icon!,
                            size: compact ? IconSize.xs : IconSize.md,
                            color: ink,
                          ),
                          Gap(compact ? Space.xxs : Space.xs),
                        ],
                        Flexible(
                          child: Text(
                            label,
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
          ),
        ),
      ),
    );
  }
}
