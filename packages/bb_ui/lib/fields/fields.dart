// Text inputs: a single-line field with a placeholder, and the search pill.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../icons/icons.dart';
import '../foundation/selection.dart';
import '../tokens.dart';
import '../layout/layout.dart';
import 'field.dart';
import 'field_box.dart';

/// A text field with a placeholder, built on EditableText. One line by
/// default; [maxLines] above 1 wraps the text and grows the field up to that
/// many lines.
class PlainField extends StatefulWidget {
  const PlainField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.style,
    required this.placeholder,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.textInputAction,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.autocorrect = true,
    this.keyboardType,
    this.semanticLabel,
    this.leading,
    this.minLines,
    this.maxLines = 1,
    this.readOnly = false,
    this.enabled = true,
    this.obscured = false,
    this.revealed = false,
  }) : assert(minLines == null || minLines <= maxLines),
       assert(!obscured || maxLines == 1);
  final TextEditingController controller;
  final FocusNode focusNode;
  final TextStyle style;
  final String placeholder;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  /// The keyboard's action key. Search on one line, a new line on several.
  final TextInputAction? textInputAction;

  /// Rewrites each edit, for example to upper-case or group a code.
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;

  /// False for identifiers and codes: no suggestions or corrections.
  final bool autocorrect;
  final TextInputType? keyboardType;

  /// The field's name for screen readers and the semantics tree; defaults to
  /// [placeholder].
  final String? semanticLabel;

  /// A glyph before the text, for example a magnifier on a search field.
  final Ico? leading;

  /// The lines the field takes while the text is shorter. Defaults to one.
  final int? minLines;

  /// The most lines the field grows to; the text scrolls beyond that.
  final int maxLines;

  /// The text can be focused and copied but not changed.
  final bool readOnly;

  /// False takes the field out of the focus order; its text does not change.
  final bool enabled;

  /// The text is secret: hidden, not copied, and never learned from by the
  /// keyboard.
  final bool obscured;

  /// Shows the text of an [obscured] field for now.
  final bool revealed;

  @override
  State<PlainField> createState() => _PlainFieldState();
}

class _PlainFieldState extends State<PlainField> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(PlainField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final multiline = widget.maxLines != 1;
    final hidden = widget.obscured && !widget.revealed;
    final learns = widget.autocorrect && !widget.obscured;
    // One node: the field's own text-field node merges the label with tap and
    // focus, so an unfocused field can be found and focused.
    final field = Stack(
      children: [
        if (widget.controller.text.isEmpty)
          Positioned.fill(
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: Align(
                  alignment: multiline
                      ? Alignment.topLeft
                      : Alignment.centerLeft,
                  child: Text(
                    widget.placeholder,
                    maxLines: widget.maxLines,
                    overflow: TextOverflow.clip,
                    style: widget.style.copyWith(color: c.textTertiary),
                  ),
                ),
              ),
            ),
          ),
        // Rebuilt on focus: EditableText tells semantics whether it is
        // focused only when it builds.
        ListenableBuilder(
          listenable: widget.focusNode,
          builder: (context, _) => EditableText(
            scrollBehavior: ScrollConfiguration.of(context)
                .copyWith(scrollbars: false),
            controller: widget.controller,
            focusNode: widget.focusNode,
            style: widget.style,
            cursorColor: c.textPrimary,
            backgroundCursorColor: c.textTertiary,
            selectionColor: c.textSelection,
            cursorWidth: Stroke.regular,
            autofocus: widget.autofocus,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            selectionControls: noteSelectionControls,
            textInputAction:
                widget.textInputAction ??
                (multiline ? TextInputAction.newline : TextInputAction.search),
            inputFormatters: widget.inputFormatters,
            textCapitalization: widget.textCapitalization,
            autocorrect: learns,
            enableSuggestions: learns,
            obscureText: hidden,
            enableInteractiveSelection: !hidden,
            keyboardType:
                widget.keyboardType ??
                (widget.obscured
                    ? TextInputType.visiblePassword
                    : multiline
                    ? TextInputType.multiline
                    : null),
            // Without one EditableText starts at maxLines and never grows.
            minLines: widget.minLines ?? 1,
            maxLines: widget.maxLines,
            readOnly: widget.readOnly || !widget.enabled,
          ),
        ),
      ],
    );
    final leading = widget.leading;
    return Semantics(
      label: widget.semanticLabel ?? widget.placeholder,
      enabled: widget.enabled,
      onTap: widget.enabled ? widget.focusNode.requestFocus : null,
      onFocus: widget.enabled ? widget.focusNode.requestFocus : null,
      child: ExcludeFocus(
        excluding: !widget.enabled,
        child: leading == null
            ? field
            : Row(
                children: [
                  ExcludeSemantics(
                    child: Icon20(
                      leading,
                      size: IconSize.sm,
                      color: c.iconTertiary,
                    ),
                  ),
                  const Gap(Space.sm),
                  Expanded(child: field),
                ],
              ),
      ),
    );
  }
}

/// The search pill: magnifier, field, clear button.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    this.placeholder,
    this.fieldKey,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final String? placeholder;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final m = context.metrics;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => FieldBox(
        height: m.field.height,
        padding: EdgeInsets.symmetric(horizontal: m.padX),
        gap: m.iconGap,
        focusNode: focusNode,
        leading: Icon20(Ico.search, size: m.iconSmall, color: c.iconTertiary),
        input: PlainField(
          key: fieldKey,
          controller: controller,
          focusNode: focusNode,
          style: ts(ty.item, c.textPrimary, weight: Weight.regular),
          placeholder:
              placeholder ??
              (context.sizeClass.isCompact ? 'Search' : 'Search pages…'),
          onChanged: onChanged,
        ),
        trailing: controller.text.isEmpty
            ? null
            : IconBtn(
                Ico.close,
                intent: Run(() {
                  controller.clear();
                  onChanged('');
                }),
                size: ControlSize.xs,
                glyph: IconSize.xs,
                color: c.iconTertiary,
                semanticLabel: 'Clear search',
              ),
      ),
    );
  }
}

/// Border and offset focus ring for a field, without changing its contents.
class FieldFrame extends StatefulWidget {
  const FieldFrame({
    super.key,
    required this.child,
    this.height,
    this.minHeight,
    this.danger = false,
    this.padding = const EdgeInsets.symmetric(horizontal: Space.sm),
  });
  final Widget child;
  final double? height;

  /// The least height of a frame that grows with its content; without it, and
  /// without a [height], the frame fills the room it has.
  final double? minHeight;

  /// Draws the border in the danger colour: the text is not right.
  final bool danger;
  final EdgeInsetsGeometry padding;
  @override
  State<FieldFrame> createState() => _FieldFrameState();
}

class _FieldFrameState extends State<FieldFrame> {
  bool _hover = false, _focus = false;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Focus(
      // Only watches focus for the ring; the text field is the one node, and
      // the one Tab stop.
      includeSemantics: false,
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (value) => setState(() => _focus = value),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: CustomPaint(
          foregroundPainter: _focus
              ? _FieldFocusRing(c.focus, context.shape.field)
              : null,
          child: AnimatedContainer(
            duration: Motion.of(context).fast,
            curve: Motion.ease,
            height: widget.height,
            padding: widget.padding,
            constraints: BoxConstraints(minHeight: widget.minHeight ?? 0),
            alignment: widget.minHeight == null ? Alignment.centerLeft : null,
            decoration: BlockDecoration(
              color: c.bgSecondary,
              borderRadius: context.shape.field,
              border: Border.all(
                color: widget.danger
                    ? c.palette.dangerInk
                    : _hover
                    ? c.threadStrong
                    : c.thread,
                width: Stroke.bold,
              ),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _FieldFocusRing extends CustomPainter {
  const _FieldFocusRing(this.color, this.radius);
  final Color color;
  final BorderRadius radius;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).inflate(Sizes.focusGap);
    canvas.drawBlock(
      radius.toRRect(rect),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = Stroke.bold,
    );
  }

  @override
  bool shouldRepaint(_FieldFocusRing old) =>
      old.color != color || old.radius != radius;
}

/// A [Field] for a passphrase; kept until apps have moved to
/// `Field(obscured: true)`.
class ObscuredField extends StatelessWidget {
  const ObscuredField({
    super.key,
    required this.controller,
    this.focusNode,
    this.placeholder = 'Passphrase',
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction = TextInputAction.done,
    this.semanticLabel,
  });
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String placeholder;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction textInputAction;

  /// Read out by screen readers; defaults to [placeholder].
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Field(
    controller: controller,
    focusNode: focusNode,
    placeholder: placeholder,
    autofocus: autofocus,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
    textInputAction: textInputAction,
    semanticLabel: semanticLabel,
    obscured: true,
    size: context.metrics.listRow,
  );
}
