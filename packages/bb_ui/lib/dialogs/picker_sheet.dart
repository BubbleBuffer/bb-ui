// A picker's content: an optional header, an optional search field, a list
// that scrolls, and an optional foot. showPickerSheet shows it as a bottom
// sheet on a phone and a centred panel elsewhere.

import 'package:flutter/widgets.dart';

import '../fields/fields.dart';
import 'dialog_frame.dart';
import 'dialog_stack.dart';
import 'modal.dart';
import 'sheet.dart';
import '../tokens.dart';
import '../layout/layout.dart';

/// The search field of a [PickerSheet]: the caller keeps the controller and
/// focus node and filters the list in [onChanged].
class PickerSearch {
  const PickerSearch({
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
}

/// A group of sheet rows under a grey label, as the pickers lay them out.
class PickerGroup extends StatelessWidget {
  const PickerGroup({super.key, required this.label, required this.children});
  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [SheetHeader(label), ...children],
  );
}

/// The picker: [header] (a title or a SheetHeader), [above] (for example a
/// group of options), the optional [search], then [list] in a scrolling area,
/// then [footer] on a hairline. [listHeight] caps the list; null lets it fill
/// the height the surface gives it.
class PickerSheet extends StatelessWidget {
  const PickerSheet({
    super.key,
    required this.list,
    this.header,
    this.above,
    this.search,
    this.listHeight = Heights.list,
    this.listPadding = const EdgeInsets.fromLTRB(
      Space.sm,
      0,
      Space.sm,
      Space.md,
    ),
    this.listKey,
    this.footer,
  });
  final Widget? header;
  final Widget? above;
  final PickerSearch? search;
  final Widget list;

  /// The list's largest height, or null to fill the space given.
  final double? listHeight;
  final EdgeInsetsGeometry listPadding;

  /// Key on the scrolling list, for tests.
  final Key? listKey;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scroll = SingleChildScrollView(
      key: listKey,
      padding: listPadding,
      child: list,
    );
    final s = search;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: DialogRoom.of(context)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?header,
          ?above,
          if (s != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Layout.gutter),
              child: SearchField(
                controller: s.controller,
                focusNode: s.focusNode,
                onChanged: s.onChanged,
                placeholder: s.placeholder,
                fieldKey: s.fieldKey,
              ),
            ),
            const Gap(Space.xxs),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: listHeight ?? double.infinity,
              ),
              child: scroll,
            ),
          ),
          if (footer != null)
            Container(
              padding: const EdgeInsets.fromLTRB(
                Layout.gutter,
                Space.md,
                Layout.gutter,
                Space.lg,
              ),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.divider)),
              ),
              child: footer,
            ),
        ],
      ),
    );
  }
}

/// Shows [builder]'s picker: a bottom sheet on a compact screen (the list area
/// is [sheetHeightFactor] of the screen when set), a centred panel elsewhere
/// ([desktopWidth], [desktopHeight]; [shrink] fits the panel to its content).
/// [desktopScroll] scrolls the content inside the panel. Completes with what
/// the picker pops.
///
/// With a [title], [builder] returns only the content: the sheet, or a
/// `DialogFrame` in the panel, has the title and the close button, scrolls the
/// content and pads it, so [desktopScroll] has nothing to do.
Future<T?> showPickerSheet<T>(
  BuildContext context,
  WidgetBuilder builder, {
  double desktopWidth = Widths.sheet,
  double desktopHeight = Heights.dialog,
  bool shrink = true,
  bool desktopScroll = false,
  double? sheetHeightFactor,
  String? title,
}) {
  if (context.windowSizeClass.isCompact) {
    return showSheet<T>(
      context,
      (ctx) => SheetSurface(
        title: title,
        children: [
          sheetHeightFactor == null
              ? builder(ctx)
              : SizedBox(
                  // A share of the screen the sheet rises from.
                  // ignore: bb_lints/no_window_size
                  height: MediaQuery.sizeOf(ctx).height * sheetHeightFactor,
                  child: builder(ctx),
                ),
        ],
      ),
    );
  }
  return showModalPanel<T>(
    context,
    title != null
        ? (ctx) => DialogFrame(title: title, body: [builder(ctx)])
        : desktopScroll
        ? (ctx) => SingleChildScrollView(child: builder(ctx))
        : builder,
    width: desktopWidth,
    height: desktopHeight,
    shrink: shrink,
  );
}
