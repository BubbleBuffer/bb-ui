import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../../gallery_actions.dart';
import '../catalog_model.dart';
import '../catalog_tokens.dart';

void _done(bool value) {}

final dialogsSection = CatalogSection('dialogs', 'Dialogs and sheets', [
  CatalogEntry(
    'ConfirmBox',
    (context, _) => Examples([
      Example(
        'Confirm',
        opener<bool>(
          'Confirm',
          (ctx) => showConfirm(
            ctx,
            title: 'Rename collection?',
            message: 'Links to it keep working.',
            confirmLabel: 'Rename',
          ),
          describe: (yes) => yes ? 'Confirmed' : 'Cancelled',
        ),
      ),
      Example(
        'Danger',
        opener<bool>(
          'Delete',
          (ctx) => showConfirm(
            ctx,
            title: 'Delete Studio PC?',
            message: 'This device forgets the PC and its key.',
            confirmLabel: 'Delete',
            cancelLabel: 'Keep',
            danger: true,
          ),
          describe: (yes) => yes ? 'Deleted' : 'Kept',
        ),
      ),
      Example(
        'Side by side',
        opener<bool>(
          'Side by side',
          (ctx) => showConfirm(
            ctx,
            title: 'Discard changes?',
            confirmLabel: 'Discard',
            sideBySide: true,
          ),
          describe: (yes) => yes ? 'Discarded' : 'Kept',
        ),
      ),
      const Example(
        'Static',
        Stage(
          width: Widths.dialog,
          child: ConfirmBox(
            title: 'Remove this item?',
            message: 'It is moved to the trash.',
            confirmLabel: 'Remove',
            onDone: _done,
          ),
        ),
      ),
      const Example(
        'Static, danger',
        Stage(
          width: Widths.dialog,
          child: ConfirmBox(
            title: 'Remove this item?',
            confirmLabel: 'Remove',
            danger: true,
            sideBySide: true,
            onDone: _done,
          ),
        ),
      ),
    ]),
    summary: 'A small dialog asking the user to confirm or cancel an action.',
    also: const ['showConfirm'],
  ),
  CatalogEntry(
    'DialogButton',
    (context, _) => Examples([
      Example(
        'Outlined',
        SizedBox(
          width: Widths.popover,
          child: DialogButton(label: 'Cancel', intent: pressed),
        ),
      ),
      Example(
        'Filled',
        SizedBox(
          width: Widths.popover,
          child: DialogButton(label: 'Save', filled: true, intent: pressed),
        ),
      ),
      Example(
        'Filled, danger colour',
        SizedBox(
          width: Widths.popover,
          child: DialogButton(
            label: 'Delete',
            filled: true,
            color: context.colors.palette.dangerInk,
            intent: pressed,
          ),
        ),
      ),
      const Example(
        'Disabled',
        SizedBox(
          width: Widths.popover,
          child: DialogButton(label: 'Save', intent: UnavailableIntent()),
        ),
      ),
    ]),
    summary: 'A wide button for the bottom of a dialog, filled or outlined.',
  ),
  CatalogEntry(
    'InputBox',
    (context, _) => Examples([
      Example(
        'Path field',
        Typed(
          initial: '~/Documents',
          builder: (context, controller, focus) => SizedBox(
            width: Widths.dialog,
            child: InputBox(
              child: PlainField(
                controller: controller,
                focusNode: focus,
                style: ts(
                  context.type.ui,
                  context.colors.textPrimary,
                  mono: true,
                ),
                placeholder: 'Folder',
              ),
            ),
          ),
        ),
      ),
    ]),
    summary:
        'A framed field that holds one line of text, such as a folder '
        'path in a dialog.',
  ),
  CatalogEntry(
    'PanelRow',
    (context, _) => Examples([
      Example(
        'Rows',
        Stage(
          width: Widths.dialog,
          child: Live<String>(
            initial: 'b',
            builder: (context, value, put) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final id in const ['a', 'b', 'c'])
                  PanelRow(
                    selected: value == id,
                    intent: put(id),
                    child: Text(
                      'Row $id',
                      style: ts(context.type.ui, context.colors.textPrimary),
                    ),
                  ),
                PanelRow(
                  intent: const UnavailableIntent(),
                  child: sample(context, 'Disabled'),
                ),
                PanelRow(child: sample(context, 'Display only')),
              ],
            ),
          ),
        ),
      ),
    ]),
    summary:
        'A tappable row inside a panel list, with selected and '
        'unavailable looks.',
  ),
  CatalogEntry(
    'ModalPanelRoute',
    (context, _) => Examples([
      Example(
        'Panel',
        opener<String>(
          'Panel',
          (ctx) => showModalPanel<String>(
            ctx,
            (c) => Padding(
              padding: const EdgeInsets.all(Space.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Space.lg,
                children: [
                  const SectionHeader('Rename'),
                  InputBox(child: sample(context, 'Sample collection')),
                  DialogButton(
                    label: 'Done',
                    filled: true,
                    intent: const PickIntent('Panel closed'),
                  ),
                ],
              ),
            ),
            width: Widths.dialog,
            shrink: true,
          ),
        ),
      ),
    ]),
    also: const ['showModalPanel'],
    summary:
        'A centred panel shown over the dimmed page, closed with Escape '
        'or a tap outside.',
  ),
  CatalogEntry(
    'ScreenScaffold',
    (context, _) => Examples([
      Example(
        'Full screen',
        opener<String>(
          'Page',
          (ctx) => pushScreen<String>(
            ctx,
            (c) => ScreenScaffold(
              title: 'Details',
              actions: [
                IconBtn(Ico.more, semanticLabel: 'More', intent: pressed),
              ],
              body: Padding(
                padding: const EdgeInsets.all(Space.lg),
                child: Text(
                  'Page',
                  style: ts(c.type.body, c.colors.textPrimary),
                ),
              ),
            ),
          ),
        ),
      ),
    ]),
    also: const ['pushScreen'],
    summary: 'A full-screen page with a back button, a title and a body.',
  ),
  CatalogEntry(
    'SheetSurface',
    (context, _) => Examples([
      Example(
        'Sheet',
        opener<String>(
          'Sheet',
          (ctx) => showSheet<String>(
            ctx,
            (_) => SheetSurface(
              children: [
                const SheetHeader('Share'),
                const SheetItem(
                  label: 'Copy link',
                  icon: Ico.link,
                  intent: PickIntent('Copied link'),
                ),
                const SheetItem(
                  label: 'Selected',
                  icon: Ico.check,
                  selected: true,
                  intent: PickIntent('Picked Selected'),
                ),
                const SheetItem(
                  label: 'Unavailable',
                  icon: Ico.ban,
                  intent: UnavailableIntent(),
                ),
                const SheetItem(
                  label: 'Delete',
                  icon: Ico.trash,
                  danger: true,
                  intent: PickIntent('Picked Delete'),
                ),
              ],
            ),
          ),
        ),
      ),
      Example(
        'Static',
        Stage(
          width: Widths.dialog,
          child: SheetSurface(
            children: [
              const SheetHeader('Share'),
              SheetItem(label: 'Copy link', icon: Ico.link, intent: pressed),
              SheetItem(
                label: 'Delete',
                icon: Ico.trash,
                danger: true,
                intent: pressed,
              ),
            ],
          ),
        ),
      ),
    ]),
    also: const ['SheetHeader', 'SheetItem', 'showSheet'],
    summary:
        'The rounded bottom sheet that rises from the lower edge and '
        'closes when dragged down.',
  ),
  CatalogEntry(
    'PickerSheet',
    (context, _) => Examples([
      Example(
        'Picker',
        opener<String>(
          'Picker',
          (ctx) => showPickerSheet<String>(ctx, (c) => _Picker()),
        ),
      ),
    ]),
    also: const ['PickerGroup', 'PickerSearch', 'showPickerSheet'],
    summary:
        'A searchable picker of grouped rows, shown as a bottom sheet on '
        'a phone or a centred panel.',
  ),
]);

/// A picker with a search field over two groups of rows.
class _Picker extends StatefulWidget {
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  static const _names = ['Apricot', 'Moss', 'Sky', 'Sun', 'Duvet', 'Paw'];

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _controller.text.toLowerCase();
    final shown = [
      for (final name in _names)
        if (name.toLowerCase().contains(query)) name,
    ];
    return PickerSheet(
      header: const SheetHeader('Colour'),
      search: PickerSearch(
        controller: _controller,
        focusNode: _focus,
        placeholder: 'Find a colour',
        onChanged: (_) => setState(() {}),
      ),
      listHeight: Sample.sheetList,
      list: ListView(
        children: [
          PickerGroup(
            label: 'Space colours',
            children: [
              for (final name in shown)
                SheetItem(label: name, intent: PickIntent('Picked $name')),
            ],
          ),
        ],
      ),
    );
  }
}
