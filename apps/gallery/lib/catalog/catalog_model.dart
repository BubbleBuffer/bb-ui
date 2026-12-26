// What the catalog is made of: sections of entries, and the small helpers
// the examples share.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

/// Builds an entry's examples. [query] is what the sidebar search holds, for
/// the entries that filter their own contents (the icons).
typedef EntryBuilder = Widget Function(BuildContext context, String query);

/// One component (or a few that only make sense together): a heading with its
/// class name, then live examples.
class CatalogEntry {
  const CatalogEntry(
    this.name,
    this.builder, {
    this.also = const [],
    this.searchNames,
    this.summary,
    this.noPicture,
  });

  /// The class name shown as the heading.
  final String name;

  /// Further classes the entry shows, listed under the heading.
  final List<String> also;
  final EntryBuilder builder;

  /// More names a search matches (the icons' names), asked on demand.
  final Iterable<String> Function()? searchNames;

  /// One sentence saying what the component is for. An entry with a summary
  /// is a component record: the golden test pictures its examples and the
  /// generated docs page lists it.
  final String? summary;

  /// Why a component record has no pictures, when its examples cannot be
  /// rendered as stills. Records with pictures leave this null.
  final String? noPicture;

  /// Every class this entry covers.
  Iterable<String> get names => [name, ...also];

  /// The deep link of this entry: `#/<name>`.
  String get link => '/$name';

  /// Whether [query] (lower case, trimmed) finds this entry.
  bool matches(String query) =>
      query.isEmpty ||
      names.any((n) => n.toLowerCase().contains(query)) ||
      (searchNames?.call().any((n) => n.toLowerCase().contains(query)) ??
          false);
}

/// A group of entries by purpose.
class CatalogSection {
  const CatalogSection(this.id, this.title, this.entries);

  /// The deep link of the section: `#/<id>`.
  final String id;
  final String title;
  final List<CatalogEntry> entries;

  String get link => '/$id';

  /// The entries [query] finds; all of them when the section's own title
  /// matches.
  List<CatalogEntry> find(String query) => title.toLowerCase().contains(query)
      ? entries
      : [
          for (final entry in entries)
            if (entry.matches(query)) entry,
        ];
}

/// Text inside a component, in the kit's type and colour.
Widget sample(BuildContext context, String text) =>
    Text(text, style: ts(context.type.ui, context.colors.textPrimary));

/// Runs a closure from the control that sent it. The catalog answers it
/// above everything, so examples can open a menu, a dialog or a toast without
/// an Action class each. The closure gets the context of the Actions widget
/// that owns it (the root); an example that opens a popover, dialog or sheet
/// from its own button takes the button's context from a Builder.
class RunIntent extends Intent {
  const RunIntent(this.run);
  final void Function(BuildContext context) run;
}

void _nothing(BuildContext context) {}

/// A command that does nothing, for a control shown enabled.
RunIntent get pressed => const RunIntent(_nothing);

/// Carries a value a control picked, to the [Live] above it.
class PutIntent<T> extends Intent {
  const PutIntent(this.value);
  final T value;
}

/// Holds one value for the examples below it and answers the [PutIntent]s
/// that change it, so a toggle, a segmented control or a slider really works.
class Live<T> extends StatefulWidget {
  const Live({super.key, required this.initial, required this.builder});

  final T initial;
  final Widget Function(
    BuildContext context,
    T value,
    Intent Function(T value) put,
  )
  builder;

  @override
  State<Live<T>> createState() => _LiveState<T>();
}

class _LiveState<T> extends State<Live<T>> {
  late T _value = widget.initial;

  late final Map<Type, Action<Intent>> _actions = {
    PutIntent<T>: CallbackAction<PutIntent<T>>(
      onInvoke: (intent) {
        setState(() => _value = intent.value);
        return null;
      },
    ),
  };

  @override
  Widget build(BuildContext context) => Actions(
    actions: _actions,
    child: Builder(
      builder: (context) => widget.builder(context, _value, PutIntent<T>.new),
    ),
  );
}

/// A labelled example: the live component, its label under it.
class Example extends StatelessWidget {
  const Example(this.label, this.child, {super.key});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ColoredBox(
      color: context.colors.bgPrimary,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.xs,
        children: [
          child,
          Text(
            label,
            style: ts(context.type.caption, context.colors.textTertiary),
          ),
        ],
      ),
    ),
  );
}

/// Examples side by side, wrapping.
class Examples extends StatelessWidget {
  const Examples(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Space.xl,
    runSpacing: Space.xl,
    crossAxisAlignment: WrapCrossAlignment.start,
    children: children,
  );
}

/// A bounded stage for something that fills its parent: a panel, a canvas, a
/// list.
class Stage extends StatelessWidget {
  const Stage({
    super.key,
    required this.width,
    this.height,
    required this.child,
  });

  final double width;
  final double? height;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: width),
    child: SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BlockDecoration(
          color: context.colors.bgSecondary,
          border: Border.all(color: context.colors.borderSubtle),
          borderRadius: Radii.field,
        ),
        child: BlockClip(borderRadius: Radii.field, child: child),
      ),
    ),
  );
}

/// Holds a text field's controller and focus node for the example below it.
class Typed extends StatefulWidget {
  const Typed({super.key, this.initial = '', required this.builder});

  final String initial;
  final Widget Function(
    BuildContext context,
    TextEditingController controller,
    FocusNode focus,
  )
  builder;

  @override
  State<Typed> createState() => _TypedState();
}

class _TypedState extends State<Typed> {
  late final _controller = TextEditingController(text: widget.initial);
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _controller, _focus);
}

/// A button that opens something (a dialog, a sheet, a picker) from its own
/// context and shows what it came back with under it.
Widget opener<T>(
  String label,
  Future<T?> Function(BuildContext context) open, {
  Ico? icon,
  String idle = 'Not opened',
  String Function(T result)? describe,
}) => Opener(
  child: Live<String>(
    initial: idle,
    builder: (context, value, put) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.sm,
      children: [
        Builder(
          builder: (anchor) => Button.secondary(
            label: label,
            icon: icon,
            intent: RunIntent((ctx) async {
              final result = await open(anchor);
              if (result != null && ctx.mounted) {
                Actions.maybeInvoke(
                  ctx,
                  put(describe == null ? '$result' : describe(result)),
                );
              }
            }),
          ),
        ),
        Text(
          value,
          style: ts(context.type.uiSmall, context.colors.textSecondary),
        ),
      ],
    ),
  ),
);

/// Marks an example whose button opens something (a dialog, menu, sheet or
/// popover). The component record test taps its button and pictures the
/// opened state.
class Opener extends StatelessWidget {
  const Opener({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
