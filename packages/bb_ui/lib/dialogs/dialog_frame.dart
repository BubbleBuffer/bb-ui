// The inside of a dialog: a title with a close button, a body that scrolls and
// the buttons.

import 'package:flutter/widgets.dart';

import '../buttons/buttons.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'dialog_stack.dart';

/// The frame of a dialog in `showModalPanel`: [title] with an optional [step]
/// and a close button, the [body], which alone scrolls, and the [footer], such
/// as `DialogButtons`. With a keyboard open the footer stays above it.
///
/// Build it in the dialog's own widget. The buttons in [footer] then follow its
/// state, and their Intents reach an `Actions` placed around the frame:
///
/// ```dart
/// @override
/// Widget build(BuildContext context) => Actions(
///   actions: {
///     SaveIntent: IntentAction<SaveIntent>(
///       (_, _) => _save(),
///       enabled: (_) => _name.isNotEmpty,
///     ),
///   },
///   child: DialogFrame(
///     title: 'New model',
///     step: 'Step 1 of 2',
///     body: [Field(label: 'Name', onChanged: _changed)],
///     footer: DialogButtons(
///       children: [
///         Button.primary(label: 'Save', intent: const SaveIntent()),
///       ],
///     ),
///   ),
/// );
/// ```
///
/// Say each thing once: the [title] has the subject and its name, a text in the
/// [body] only what the title doesn't say and the person needs, and a button
/// the verb alone, in one word, or two when one is unclear.
///
/// - Good: 'New model' with 'Save'.
/// - Bad: 'New model', 'Create a new model here.' and 'Save new model'.
///
/// The dialog is announced with its [title]. The close button sends a
/// [DismissIntent].
class DialogFrame extends StatelessWidget {
  const DialogFrame({
    super.key,
    required this.title,
    this.step = '',
    required this.body,
    this.footer,
  });
  final String title;

  /// Where the dialog is, such as "Step 2 of 3": next to the [title], or above
  /// it when both do not fit in one line. Empty shows nothing.
  final String step;

  /// Under each other, at the full width.
  final List<Widget> body;

  /// The buttons under the body; null leaves only the space below it.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    // There is only room for the title then, in one line.
    final low = DialogRoom.isLow(context);
    final name = Semantics(
      header: true,
      child: Text(
        title,
        maxLines: low ? 1 : null,
        overflow: low ? TextOverflow.ellipsis : null,
        style: tsDisplay(
          context.type.h3,
          context.colors.textPrimary,
          weight: Weight.displayStrong,
        ),
      ),
    );
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: title,
      child: DialogStack(
        head: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            Space.xl,
            low ? 0 : Space.md,
            Space.md,
            low ? 0 : Space.sm,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ConstrainedBox(
                  // One line is level with the close button.
                  constraints: BoxConstraints(
                    minHeight: context.touch
                        ? context.metrics.target.height
                        : ControlSize.sm.height,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    heightFactor: 1,
                    child: step.isEmpty || low
                        ? name
                        // Above a title that does not fit next to it.
                        : OverflowBar(
                            alignment: MainAxisAlignment.spaceBetween,
                            spacing: Space.sm,
                            overflowDirection: VerticalDirection.up,
                            children: [name, _step(context)],
                          ),
                  ),
                ),
              ),
              const Gap(Space.sm),
              const Button.icon(
                Ico.close,
                key: ValueKey('dialog-close'),
                semanticLabel: 'Close',
                intent: DismissIntent(),
              ),
            ],
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.xl,
            vertical: Space.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: body,
          ),
        ),
        foot: footer == null
            ? const Gap(Space.lg)
            : Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.xl,
                  Space.sm,
                  Space.xl,
                  Space.lg,
                ),
                child: footer,
              ),
      ),
    );
  }

  Widget _step(BuildContext context) => Text(
    step,
    key: const ValueKey('dialog-step'),
    style: ts(
      context.type.uiSmall,
      context.colors.textSecondary,
      weight: Weight.regular,
    ),
  );
}
