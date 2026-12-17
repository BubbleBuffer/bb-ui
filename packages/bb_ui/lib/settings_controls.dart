// Building blocks of the settings screens:
// section titles with a divider, rows with a label, a description and a
// control on the right, a toggle, a select button, a segmented control, a
// bordered text field and a secondary button. Built from the UI kit's tokens
// and parts.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'bb_ui.dart';
import 'src/local_intent.dart';

/// A section title ("Sync") with a hairline below. A [primary] heading
/// names the whole section; on a compact screen the top bar shows that
/// instead. An [action] (a button such as "Add") sits at the right end of the
/// title line, which grows to the action's height.
class SettingsHeading extends StatelessWidget {
  const SettingsHeading(
    this.text, {
    super.key,
    this.top = 0,
    this.primary = false,
    this.action,
  });
  final String text;
  final double top;
  final bool primary;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (primary && context.windowSizeClass.isCompact) {
      return const SizedBox(height: Space.xxs);
    }
    final title = Text(
      text,
      style: primary
          ? tsDisplay(context.type.h3, c.textPrimary)
          : ts(context.type.body, c.textPrimary, weight: Weight.strong),
    );
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (action == null)
            title
          else
            Row(
              children: [
                Expanded(child: title),
                const Gap(Space.md),
                action!,
              ],
            ),
          const Gap(Space.md),
          HLine(color: c.border),
          const Gap(Space.lg),
        ],
      ),
    );
  }
}

/// One setting: label and description on the left, [trailing] on the right.
/// On mobile the trailing control goes below when [stack] is set.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.label,
    this.description,
    this.trailing,
    this.stack = false,
  });
  final String label;
  final String? description;
  final Widget? trailing;
  final bool stack;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: ts(ty.item, c.textPrimary, weight: Weight.regular)),
        if (description != null) ...[
          const Gap(Space.hair),
          Text(
            description!,
            style: ts(ty.uiSmall, c.textSecondary, weight: Weight.regular),
          ),
        ],
      ],
    );
    if (trailing == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.sm),
        child: text,
      );
    }
    if (stack) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [text, const Gap(Space.md), trailing!],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.sm),
      // The control keeps its own width at the right edge while the label
      // still fits beside it; on a narrow row or with large text it moves
      // under the label instead of squeezing it or overflowing.
      child: InlineOrStacked(
        main: text,
        trailing: trailing!,
        gap: Space.lg,
        runGap: Space.md,
      ),
    );
  }
}

/// Switch: a 30x18 pill, accent when on. A [label] is drawn after it (an
/// "On" or "Off", or the setting's name); [pending] holds the switch while the
/// new state is being applied.
class Toggle extends StatelessWidget {
  const Toggle({
    super.key,
    required this.value,
    required this.intent,
    this.semanticLabel,
    this.label,
    this.pending = false,
  });
  final bool value;

  /// Text after the switch, in the quiet label style. It names the switch for
  /// screen readers unless [semanticLabel] is given.
  final String? label;

  /// The new state is on its way: the thumb shows a spinner and a tap does
  /// nothing until it arrives. The switch keeps showing [value].
  final bool pending;

  /// What the switch is for, read by a screen reader ("Wi-Fi"). Without it
  /// the switch reads only as on or off.
  final String? semanticLabel;

  /// The Intent for the new state; with no enabled Action for it the switch
  /// is inert and drawn disabled (half strength, on or off still readable).
  final Intent Function(bool value) intent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final answered = valueHandler<bool>(context, intent, !value);
    final change = pending ? null : answered;
    final off = c.palette.switchOff;
    final label = this.label;
    final switchBox = AnimatedContainer(
      duration: Motion.of(context).fast,
      width: Sizes.switchWidth,
      height: Sizes.switchHeight,
      padding: const EdgeInsets.all(Space.hair),
      decoration: BoxDecoration(
        color: value ? c.accent : off,
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: AnimatedAlign(
        duration: Motion.of(context).fast,
        curve: Motion.easing,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: Sizes.switchThumb,
          height: Sizes.switchThumb,
          decoration: BoxDecoration(
            color: c.palette.knob,
            shape: BoxShape.circle,
          ),
          child: pending
              ? Spinner(size: IconSize.xs, color: c.iconTertiary)
              : null,
        ),
      ),
    );
    return ControlMark(
      intent: intent(!value),
      control: runtimeType,
      controlKey: key,
      isValue: true,
      enabled: change != null,
      child: Semantics(
        toggled: value,
        button: true,
        enabled: pending ? false : null,
        label: semanticLabel ?? label,
        excludeSemantics: label != null,
        child: MouseRegion(
          cursor: change == null ? MouseCursor.defer : SystemMouseCursors.click,
          child: GestureDetector(
            onTap: change == null ? null : () => change(!value),
            child: Opacity(
              opacity: answered == null ? Alpha.muted : 1,
              child: label == null
                  ? switchBox
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        switchBox,
                        const Gap(Space.sm),
                        Text(
                          label,
                          style: ts(
                            context.type.uiSmall,
                            c.textSecondary,
                            weight: Weight.strong,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A value with a chevron that opens a menu of [options] (a popover, or a
/// sheet on a compact screen). Without a [value] it shows [placeholder] in the
/// quiet colour, and no option is marked.
class SelectButton<T> extends StatelessWidget {
  const SelectButton({
    super.key,
    this.value,
    required this.options,
    required this.labelOf,
    required this.intent,
    this.title,
    this.placeholder = '',
    this.menuHeader,
    this.detailOf,
  });

  /// The chosen option; null while nothing is chosen.
  final T? value;

  /// What shows while [value] is null.
  final String placeholder;
  final List<T> options;
  final String Function(T) labelOf;

  /// The Intent for a picked option; with no enabled Action for it the
  /// button is disabled.
  final Intent Function(T value) intent;
  final String? title;

  /// A quiet line above the options in the popover. On a compact screen the
  /// sheet shows it in place of [title].
  final String? menuHeader;

  /// A second, quieter line under an option's label; null or empty for none.
  final String? Function(T option)? detailOf;

  String? _detail(T option) {
    final d = detailOf?.call(option);
    return d == null || d.isEmpty ? null : d;
  }

  Future<void> _open(BuildContext context, ValueChanged<T> change) async {
    T? picked;
    // A sheet on a phone-sized window, even from inside a narrow pane or
    // dialog; a popover elsewhere.
    if (context.windowSizeClass.isCompact) {
      picked = await showSheet<T>(
        context,
        (ctx) => LocalActions(
          child: SheetSurface(
            children: [
              if ((menuHeader ?? title) != null)
                SheetHeader((menuHeader ?? title)!),
              for (final o in options)
                SheetItem(
                  key: ValueKey('option-${labelOf(o)}'),
                  label: labelOf(o),
                  detail: _detail(o),
                  selected: o == value,
                  intent: LocalIntent(() => Navigator.of(ctx).pop(o)),
                ),
            ],
          ),
        ),
      );
    } else {
      picked = await showPopover<T>(
        context,
        globalRectOf(context),
        (ctx) => LocalActions(
          child: MenuList(
            width: Widths.popover,
            header: menuHeader,
            children: [
              for (final o in options)
                MenuItem(
                  key: ValueKey('option-${labelOf(o)}'),
                  label: labelOf(o),
                  detail: _detail(o),
                  intent: LocalIntent(() => Navigator.of(ctx).pop(o)),
                  trailing: o == value
                      ? Icon20(
                          Ico.check,
                          size: IconSize.sm,
                          color: ctx.colors.iconPrimary,
                        )
                      : null,
                ),
            ],
          ),
        ),
      );
    }
    if (picked != null && picked != value && context.mounted) change(picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final current = value;
    // Which option the Intent is asked about while nothing is chosen.
    final probe = current ?? (options.isEmpty ? null : options.first);
    final change = probe == null
        ? null
        : valueHandler<T>(context, intent, probe);
    final text = current == null ? placeholder : labelOf(current);
    return ControlMark(
      intent: probe == null ? null : intent(probe),
      control: runtimeType,
      controlKey: key,
      isValue: true,
      enabled: change != null,
      label: text,
      child: Semantics(
        button: true,
        enabled: change != null,
        child: Builder(
          builder: (b) => Hover(
            onTap: change == null ? null : () => _open(b, change),
            hoverColor: change == null ? kTransparent : null,
            radius: Radii.md,
            padding: const EdgeInsets.fromLTRB(Space.sm, 0, Space.xxs, 0),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: ControlSize.sm.height),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(
                        context.type.ui,
                        change == null
                            ? c.textDisabled
                            : current == null
                            ? c.textTertiary
                            : c.textSecondary,
                        weight: Weight.regular,
                      ),
                    ),
                  ),
                  const Gap(Space.hair),
                  Icon20(
                    Ico.chevronDown,
                    size: IconSize.xs,
                    color: change == null ? c.textDisabled : c.iconTertiary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One option in a [Segmented] control. At least one of [label] or [icon]
/// must be provided.
class SegmentOption<T> {
  const SegmentOption({
    required this.value,
    this.label,
    this.icon,
    this.tooltip,
    this.semanticLabel,
    this.key,
  }) : assert(label != null || icon != null);

  /// The value represented by this segment.
  final T value;

  /// Optional text label shown inside the segment.
  final String? label;

  /// Optional icon shown before [label], or alone for icon-only segments.
  final Ico? icon;

  /// Optional tooltip shown on hover, focus, or long-press.
  final String? tooltip;

  /// Accessible label for screen readers; defaults to [label], [tooltip], or
  /// the icon name.
  final String? semanticLabel;

  /// Optional key placed on the segment's interactive surface.
  final Key? key;
}

/// A row of mutually exclusive segments, lifted from Scratch's segmented
/// control and styled with `bb_tokens`.
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    this.value,
    required this.options,
    required this.intent,
    this.expand = false,
    this.reselect = false,
  });

  /// Currently selected value; null when nothing is selected (a value that is
  /// not known yet). Every segment then answers a tap.
  final T? value;

  /// Ordered options rendered left to right.
  final List<SegmentOption<T>> options;

  /// The Intent for an unselected segment that is activated; with no
  /// enabled Action for it every segment is disabled.
  final Intent Function(T value) intent;

  /// When true, segments share the available width equally.
  final bool expand;

  /// When true the selected segment answers a tap too (it sends its own
  /// Intent again), for a choice that opens something each time.
  final bool reselect;

  KeyEventResult _handleKey(ValueChanged<T>? change, KeyEvent event) {
    if (change == null || options.length < 2) {
      return KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.arrowLeft &&
        key != LogicalKeyboardKey.arrowRight) {
      return KeyEventResult.ignored;
    }
    final index = options.indexWhere((o) => o.value == value);
    final right = key == LogicalKeyboardKey.arrowRight;
    // With nothing selected the arrows start at an end.
    final next = index < 0
        ? (right ? 0 : options.length - 1)
        : right
        ? (index + 1) % options.length
        : (index - 1 + options.length) % options.length;
    change(options[next].value);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final change = options.isEmpty
        ? null
        : valueHandler<T>(context, intent, value ?? options.first.value);
    final enabled = change != null;
    final iconSize = context.touch ? IconSize.md : IconSize.sm;
    final padY = context.touch ? Space.sm : Space.xs;

    Widget buildOption(SegmentOption<T> option) {
      final selected = option.value == value;
      final fg = !enabled
          ? c.textDisabled
          : selected
          ? c.textPrimary
          : c.textSecondary;
      final tip = option.tooltip;
      final label =
          option.semanticLabel ?? option.label ?? tip ?? option.icon?.name;
      final textWidget = option.label == null
          ? null
          : Text(
              option.label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(
                context.type.uiSmall,
                fg,
                weight: selected ? Weight.strong : Weight.regular,
              ),
            );

      Widget segment = Semantics(
        button: true,
        selected: selected,
        enabled: enabled,
        label: label,
        excludeSemantics: true,
        onTap: enabled && (reselect || !selected)
            ? () => change(option.value)
            : null,
        child: Hover(
          key: option.key,
          onTap: enabled && (reselect || !selected)
              ? () => change(option.value)
              : null,
          borderRadius: context.shape.ctl,
          lift: 0,
          background: selected ? c.bgPrimary : null,
          border: selected
              ? Border(
                  bottom: BorderSide(
                    color: enabled ? c.accent : c.borderStrong,
                    width: Stroke.bold,
                  ),
                )
              : null,
          padding: EdgeInsets.symmetric(
            horizontal: option.label == null ? Space.sm : Space.md,
            vertical: padY,
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (option.icon != null)
                Icon20(option.icon!, size: iconSize, color: fg),
              if (option.icon != null && textWidget != null)
                const Gap(Space.xs),
              if (textWidget != null)
                expand ? Flexible(child: textWidget) : textWidget,
            ],
          ),
        ),
      );

      if (tip != null) {
        segment = AppTooltip(label: tip, child: segment);
      }
      segment = ControlMark(
        intent: intent(option.value),
        control: runtimeType,
        controlKey: option.key,
        isValue: true,
        enabled: enabled && (reselect || !selected),
        label: option.label,
        tooltip: tip,
        semanticLabel: option.semanticLabel,
        icon: option.icon,
        child: segment,
      );
      return expand ? Expanded(child: segment) : segment;
    }

    return Focus(
      skipTraversal: true,
      onKeyEvent: (node, event) => _handleKey(change, event),
      child: Container(
        padding: const EdgeInsets.all(Space.hair),
        decoration: BoxDecoration(
          color: c.bgSecondary,
          borderRadius: context.shape.ctl,
          border: Border.all(color: enabled ? c.borderStrong : c.border),
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: [for (final option in options) buildOption(option)],
        ),
      ),
    );
  }
}

/// A bordered single-line text field (light fill, 1 px border, radius 6).
///
/// With a [label] the field gets its name above it, and an [error] adds a
/// line below in the danger colour and a danger border. A [trailing] widget
/// sits inside the frame after the text (a button, or fixed text such as a
/// domain). A [readOnly] field is dimmed and cannot be edited.
class SettingsField extends StatefulWidget {
  const SettingsField({
    super.key,
    required this.controller,
    this.placeholder = '',
    this.onSubmitted,
    this.onChanged,
    this.mono = false,
    this.fieldKey,
    this.autofocus = false,
    this.label,
    this.error,
    this.trailing,
    this.readOnly = false,
  });
  final TextEditingController controller;
  final String placeholder;
  final String? label;

  /// What is wrong with the text; null when nothing is.
  final String? error;
  final Widget? trailing;
  final bool readOnly;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool mono;
  final Key? fieldKey;
  final bool autofocus;

  @override
  State<SettingsField> createState() => _SettingsFieldState();
}

class _SettingsFieldState extends State<SettingsField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final style = widget.mono
        ? ts(ty.code, c.textPrimary, mono: true)
        : ts(ty.item, c.textPrimary, weight: Weight.regular);
    final label = widget.label;
    final error = widget.error;
    final trailing = widget.trailing;
    final input = PlainField(
      key: widget.fieldKey,
      controller: widget.controller,
      focusNode: _focus,
      style: style,
      placeholder: widget.placeholder,
      semanticLabel: label,
      onSubmitted: widget.onSubmitted,
      onChanged: widget.onChanged,
      autofocus: widget.autofocus,
      textInputAction: TextInputAction.done,
      readOnly: widget.readOnly,
    );
    Widget field = GestureDetector(
      onTap: widget.readOnly ? null : _focus.requestFocus,
      child: FieldFrame(
        height: context.metrics.field.height,
        padding: const EdgeInsets.symmetric(horizontal: Space.md),
        child: trailing == null
            ? input
            : Row(
                children: [
                  Expanded(child: input),
                  const Gap(Space.sm),
                  trailing,
                ],
              ),
      ),
    );
    if (error != null) {
      field = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: context.shape.field,
          border: Border.all(color: c.palette.dangerInk),
        ),
        child: field,
      );
    }
    if (widget.readOnly) {
      field = Opacity(opacity: Alpha.muted, child: field);
    }
    if (label == null && error == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(
            label,
            style: ts(ty.uiSmall, c.textPrimary, weight: Weight.strong),
          ),
          const Gap(Space.xs),
        ],
        field,
        if (error != null) ...[
          const Gap(Space.xs),
          Text(
            error,
            style: ts(ty.uiSmall, c.palette.dangerInk, weight: Weight.regular),
          ),
        ],
      ],
    );
  }
}

/// A secondary button: 1 px border, text in the primary colour.
class OutlineButton extends StatelessWidget {
  const OutlineButton({
    super.key,
    required this.label,
    required this.intent,
    this.danger = false,
    this.icon,
    this.keyHint,
  });
  final String label;
  final Intent intent;
  final bool danger;

  /// A leading icon, drawn in the label's colour.
  final Ico? icon;

  /// The shortcut that does the same, shown after the label as a key cap.
  final String? keyHint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final onTap = intentHandler(context, intent);
    final color = onTap == null
        ? c.textDisabled
        : (danger ? c.inlineCodeText : c.textPrimary);
    return ControlMark(
      intent: intent,
      control: runtimeType,
      controlKey: key,
      enabled: onTap != null,
      label: label,
      child: Hover(
        onTap: onTap,
        radius: Radii.md,
        child: Container(
          height: ControlSize.md.height,
          padding: const EdgeInsets.symmetric(horizontal: Space.md),
          decoration: BoxDecoration(
            color: c.bgPrimary,
            borderRadius: context.shape.ctl,
            border: Border.all(
              color: danger
                  ? c.inlineCodeText.withValues(alpha: Alpha.muted)
                  : c.thread,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon20(icon!, size: IconSize.md, color: color),
                const Gap(Space.xs),
              ],
              Text(label, style: ts(context.type.ui, color)),
              if (keyHint != null) ...[
                const Gap(Space.xs),
                Keycap(keyHint!, color: color),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Monospace text that can be copied, with a "Copy" button. An [inline] one
/// has no box: the text with a small copy icon after it, for identifiers
/// in running layouts. [type] is the text's role, `context.type.code` when
/// null.
class CopyableText extends StatefulWidget {
  const CopyableText(
    this.text, {
    super.key,
    this.textKey,
    this.inline = false,
    this.type,
    this.color,
  });
  final String text;
  final Key? textKey;
  final bool inline;
  final TypeSpec? type;
  final Color? color;

  @override
  State<CopyableText> createState() => _CopyableTextState();
}

class _CopyableTextState extends State<CopyableText> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(Motion.confirm);
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = ts(
      widget.type ?? context.type.code,
      widget.color ?? c.textPrimary,
      mono: true,
    );
    if (widget.inline) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(widget.text, key: widget.textKey, style: style),
          ),
          const Gap(Space.xxs),
          CopyButton(widget.text),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(
        Space.md,
        Space.xs,
        Space.xxs,
        Space.xs,
      ),
      decoration: BoxDecoration(
        color: c.bgSecondary,
        borderRadius: context.shape.field,
        border: Border.all(color: c.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(widget.text, key: widget.textKey, style: style),
          ),
          const Gap(Space.sm),
          LocalActions(
            child: TextBtn(
              _copied ? 'Copied' : 'Copy',
              intent: LocalIntent(_copy),
              color: c.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// A small icon button that copies [text] to the clipboard and shows a check
/// for two seconds.
class CopyButton extends StatefulWidget {
  const CopyButton(
    this.text, {
    super.key,
    this.size = ControlSize.xs,
    this.glyph = IconSize.sm,
  });
  final String text;
  final ControlSize size;
  final IconSize glyph;

  @override
  State<CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<CopyButton> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(Motion.confirm);
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) => LocalActions(
    child: IconBtn(
      _copied ? Ico.check : Ico.copy,
      size: widget.size,
      glyph: widget.glyph,
      semanticLabel: _copied ? 'Copied' : 'Copy',
      intent: LocalIntent(_copy),
    ),
  );
}
