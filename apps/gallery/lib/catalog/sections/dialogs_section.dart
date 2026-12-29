import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/feedback_sheet.dart';
import 'package:flutter/widgets.dart';

import '../../gallery_actions.dart';
import '../catalog_model.dart';
import '../catalog_tokens.dart';
import '../sample_shot.dart';

void _done(bool value) {}

const _details =
    'app: Sample 1.4.0\n'
    'platform: Linux\n'
    'screen: 800x600\n'
    '\n'
    '--- log ---\n'
    '12:04:11 opened https://example.com/?key=[redacted]\n'
    '12:04:12 loaded 48 items';

Future<void> _send(FeedbackMessage message) => Future.delayed(Motion.toast);

Future<void> _failToSend(FeedbackMessage message) async {
  await Future<void>.delayed(Motion.failure);
  throw Exception('offline');
}

String _sent(bool sent) => sent ? 'Sent' : 'Closed';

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
            message: 'You can pair it again later.',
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
        'Static, with a body',
        Stage(
          width: Widths.dialog,
          child: ConfirmBox(
            title: 'Trust this device?',
            message: 'Compare the code with the one it shows.',
            body: ComparisonNumber('482 913'),
            confirmLabel: 'Trust',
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
    'DialogButtons',
    (context, _) => Examples([
      Example(
        'Row',
        Stage(
          width: Widths.notice,
          child: DialogButtons(
            leading: Button.quiet(label: 'Reset', intent: pressed),
            children: [
              Button.secondary(label: 'Cancel', intent: pressed),
              Button.primary(label: 'Save', intent: pressed),
            ],
          ),
        ),
      ),
      Example(
        'Even',
        Stage(
          width: Widths.notice,
          child: DialogButtons(
            row: DialogRow.even,
            children: [
              Button.secondary(label: 'Cancel', intent: pressed),
              Button.primary(label: 'Save', intent: pressed),
            ],
          ),
        ),
      ),
      Example(
        'Long labels',
        Stage(
          width: Widths.dialog,
          child: DialogButtons(
            leading: Button.quiet(label: 'Reset', intent: pressed),
            children: [
              Button.secondary(
                label: 'A label of some length',
                intent: pressed,
              ),
              Button.primary(label: 'Another long label', intent: pressed),
            ],
          ),
        ),
      ),
    ]),
    summary:
        'The buttons of a dialog, panel or sheet: one row, or stacked when the '
        'labels do not fit.',
    also: const ['DialogRow'],
  ),
  CatalogEntry(
    'DialogFrame',
    (context, _) => Examples([
      Example(
        'With a step',
        Stage(
          width: Widths.notice,
          child: DialogFrame(
            title: 'New model',
            step: 'Step 1 of 2',
            body: const [Field(label: 'Name')],
            footer: DialogButtons(
              children: [
                Button.secondary(label: 'Cancel', intent: pressed),
                Button.primary(label: 'Next', intent: pressed),
              ],
            ),
          ),
        ),
      ),
      Example(
        'Opened',
        opener<String>(
          'New model',
          (ctx) => showModalPanel<String>(
            ctx,
            (_) => const _NewModel(),
            width: Widths.notice,
            shrink: true,
          ),
        ),
      ),
    ]),
    summary:
        'The inside of a dialog: a title with a step and a close button, a body '
        'that scrolls, and buttons that follow the state of the dialog.',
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
                  Button.primary(
                    label: 'Done',
                    intent: const PickIntent('Panel closed'),
                    expand: true,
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
    'PanelRoute',
    (context, _) => Examples([
      Example(
        'Beside the page',
        opener<String>(
          'Edit',
          (ctx) => showPanel<String>(
            ctx,
            title: 'Edit',
            builder: (c) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.lg,
              children: [
                const Field(label: 'Title'),
                SliderRow(
                  label: 'Speed',
                  value: Sample.speed,
                  max: Sample.speedMax,
                  format: (value) => '$value×',
                  intent: (_) => pressed,
                ),
              ],
            ),
            footer: (c) => Button.primary(
              label: 'Save',
              intent: const PickIntent('Saved'),
              expand: true,
            ),
          ),
        ),
      ),
      Example(
        'Ask for a name',
        opener<String>(
          'New',
          (ctx) => askName(ctx, title: 'New model', confirmLabel: 'Create'),
        ),
      ),
    ]),
    also: const ['showPanel', 'askName'],
    summary:
        'A panel with a title and a footer: a sheet on a phone, beside the '
        'page or in the middle of it on a wide window.',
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
                Button.icon(Ico.more, semanticLabel: 'More', intent: pressed),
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
    summary: 'A full-screen page with a title, actions and a body, and back where there is a page below.',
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
        'Titled',
        opener<String>(
          'Titled',
          (ctx) => showSheet<String>(
            ctx,
            (_) => const SheetSurface(
              title: 'Files',
              children: [
                SheetItem(
                  label: 'Copy link',
                  icon: Ico.link,
                  intent: PickIntent('Copied link'),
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
  CatalogEntry(
    'FeedbackSheet',
    (context, _) => Examples([
      Example(
        'Everything',
        opener<bool>(
          'Send feedback',
          (ctx) => showFeedbackSheet(
            ctx,
            kinds: const ['Bug', 'Idea', 'Other'],
            screenshot: sampleShot,
            attachment: FeedbackAttachment(
              label: 'Attach the last 20 messages',
              title: 'Messages',
              load: () async => 'user  Where did my list go?',
            ),
            details: _details,
            mark: '[redacted]',
            onSend: _send,
          ),
          describe: _sent,
        ),
      ),
      Example(
        'Least, and it fails',
        opener<bool>(
          'Send feedback',
          (ctx) =>
              showFeedbackSheet(ctx, details: _details, onSend: _failToSend),
          describe: _sent,
        ),
      ),
    ]),
    also: const ['showFeedbackSheet'],
    summary:
        'Where a person writes feedback: their words, a screenshot and the '
        'exact text sent with it.',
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
      list: PickerGroup(
        label: 'Space colours',
        children: [
          for (final name in shown)
            SheetItem(label: name, intent: PickIntent('Picked $name')),
        ],
      ),
    );
  }
}

/// A dialog in two steps; its button waits for a name.
class _NewModel extends StatefulWidget {
  const _NewModel();

  @override
  State<_NewModel> createState() => _NewModelState();
}

class _NewModelState extends State<_NewModel> {
  final _name = TextEditingController();
  bool _last = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DialogFrame(
    title: 'New model',
    step: _last ? 'Step 2 of 2' : 'Step 1 of 2',
    body: [
      if (_last)
        Text(_name.text, style: ts(context.type.ui, context.colors.textPrimary))
      else
        Field(
          label: 'Name',
          controller: _name,
          autofocus: true,
          onChanged: (_) => setState(() {}),
        ),
    ],
    footer: DialogButtons(
      leading: _last
          ? Button.quiet(
              label: 'Back',
              intent: Run(() => setState(() => _last = false)),
            )
          : null,
      children: [
        Button.primary(
          label: _last ? 'Create' : 'Next',
          intent: _last
              ? const PickIntent('Created')
              : Run(
                  _name.text.isEmpty
                      ? null
                      : () => setState(() => _last = true),
                ),
        ),
      ],
    ),
  );
}
