import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';

const _twoLines = 2, _threeLines = 3, _fourLines = 4;

final fieldsSection = CatalogSection('fields', 'Fields', [
  CatalogEntry(
    'Field',
    (context, _) => Examples([
      Example(
        'Empty',
        Typed(
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: Field(
              controller: controller,
              label: 'Name',
              placeholder: 'Name of the collection',
            ),
          ),
        ),
      ),
      Example(
        'With hint',
        Typed(
          initial: 'Sample collection',
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: Field(
              controller: controller,
              label: 'Name',
              hint: 'Everyone in the team sees it',
            ),
          ),
        ),
      ),
      Example(
        'With error',
        Typed(
          initial: 'Sample collection',
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: Field(
              controller: controller,
              label: 'Name',
              hint: 'Everyone in the team sees it',
              error: 'Already in use',
            ),
          ),
        ),
      ),
      Example(
        'Leading icon and trailing button',
        Typed(
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: Field(
              controller: controller,
              placeholder: 'Collection URL',
              leading: Ico.link,
              trailing: Button.quiet(
                label: 'Paste',
                intent: pressed,
                size: ControlSize.sm,
              ),
            ),
          ),
        ),
      ),
      Example(
        'Mono',
        Typed(
          initial: 'bb_ui/0.17',
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: Field(controller: controller, mono: true),
          ),
        ),
      ),
      Example(
        'Password',
        Typed(
          initial: 'correct horse',
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: Field(
              controller: controller,
              label: 'Password',
              obscured: true,
            ),
          ),
        ),
      ),
      Example(
        'Busy',
        Typed(
          initial: 'Sample collection',
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: TickerMode(
              enabled: false,
              child: Field(controller: controller, label: 'Name', busy: true),
            ),
          ),
        ),
      ),
      Example(
        'Read only',
        Typed(
          initial: 'Sample collection',
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: Field(controller: controller, label: 'Name', readOnly: true),
          ),
        ),
      ),
      Example(
        'Disabled',
        Typed(
          initial: 'Sample collection',
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: Field(controller: controller, label: 'Name', enabled: false),
          ),
        ),
      ),
      Example(
        'Several lines',
        Typed(
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: Field(
              controller: controller,
              label: 'Notes',
              placeholder: 'Notes',
              minLines: _twoLines,
              maxLines: _fourLines,
            ),
          ),
        ),
      ),
      Example(
        'Beside a button',
        Typed(
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: Row(
              children: [
                Expanded(
                  child: Field(controller: controller, placeholder: 'Address'),
                ),
                const Gap(Space.sm),
                Button.primary(label: 'Add', intent: pressed),
              ],
            ),
          ),
        ),
      ),
    ]),
    summary:
        'The framed text field, with an optional label, hint, error, icon '
        'and show button for a password.',
  ),
  CatalogEntry(
    'SettingsField',
    (context, _) => Examples([
      Example(
        'Empty',
        Typed(
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: SettingsField(controller: controller, placeholder: 'Name'),
          ),
        ),
      ),
      Example(
        'Filled',
        Typed(
          initial: 'Sample collection',
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: SettingsField(controller: controller),
          ),
        ),
      ),
      Example(
        'Mono',
        Typed(
          initial: 'bb_ui/0.17',
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: SettingsField(controller: controller, mono: true),
          ),
        ),
      ),
      Example(
        'With label',
        Typed(
          initial: 'Sample collection',
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: SettingsField(controller: controller, label: 'Name'),
          ),
        ),
      ),
      Example(
        'With label and error',
        Typed(
          initial: 'Sample collection',
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: SettingsField(
              controller: controller,
              label: 'Name',
              error: 'Already in use',
            ),
          ),
        ),
      ),
      Example(
        'With trailing button',
        Typed(
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: SettingsField(
              controller: controller,
              placeholder: 'Collection URL',
              trailing: TextBtn('Paste', intent: pressed),
            ),
          ),
        ),
      ),
      Example(
        'Read only',
        Typed(
          initial: 'Sample collection',
          builder: (context, controller, _) => Stage(
            width: Widths.dialog,
            child: SettingsField(
              controller: controller,
              label: 'Name',
              readOnly: true,
            ),
          ),
        ),
      ),
    ]),
    summary:
        'The older field of the settings screens: a Field at the height of '
        'a settings row.',
  ),
  CatalogEntry(
    'PlainField',
    (context, _) => Examples([
      Example(
        'Empty, in a FieldFrame',
        Typed(
          builder: (context, controller, focus) => SizedBox(
            width: Widths.dialog,
            child: FieldFrame(
              child: PlainField(
                controller: controller,
                focusNode: focus,
                style: ts(context.type.ui, context.colors.textPrimary),
                placeholder: 'Title',
              ),
            ),
          ),
        ),
      ),
      Example(
        'With leading icon',
        Typed(
          initial: 'Draft',
          builder: (context, controller, focus) => SizedBox(
            width: Widths.dialog,
            child: FieldFrame(
              child: PlainField(
                controller: controller,
                focusNode: focus,
                style: ts(context.type.ui, context.colors.textPrimary),
                placeholder: 'Title',
                leading: Ico.pencil,
              ),
            ),
          ),
        ),
      ),
      Example(
        'Wrapping over three lines',
        Typed(
          initial: 'A longer entry that wraps onto more than one line and grows the field up to three lines before it scrolls.',
          builder: (context, controller, focus) => SizedBox(
            width: Widths.dialog,
            child: FieldFrame(
              child: PlainField(
                controller: controller,
                focusNode: focus,
                style: ts(context.type.ui, context.colors.textPrimary),
                placeholder: 'Notes',
                maxLines: _threeLines,
              ),
            ),
          ),
        ),
      ),
      Example(
        'Two to four lines',
        Typed(
          builder: (context, controller, focus) => SizedBox(
            width: Widths.dialog,
            child: FieldFrame(
              child: PlainField(
                controller: controller,
                focusNode: focus,
                style: ts(context.type.ui, context.colors.textPrimary),
                placeholder: 'Notes',
                minLines: _twoLines,
                maxLines: _fourLines,
              ),
            ),
          ),
        ),
      ),
      Example(
        'Read only',
        Typed(
          initial: 'Locked title',
          builder: (context, controller, focus) => SizedBox(
            width: Widths.dialog,
            child: FieldFrame(
              child: PlainField(
                controller: controller,
                focusNode: focus,
                style: ts(context.type.ui, context.colors.textPrimary),
                placeholder: 'Title',
                readOnly: true,
              ),
            ),
          ),
        ),
      ),
    ]),
    also: const ['FieldFrame'],
    summary:
        'A plain text field that can wrap over several lines and a frame '
        'that draws its border.',
  ),
  CatalogEntry(
    'SearchField',
    (context, _) => Examples([
      Example(
        'Empty',
        Typed(
          builder: (context, controller, focus) => SizedBox(
            width: Widths.dialog,
            child: SearchField(
              controller: controller,
              focusNode: focus,
              placeholder: 'Search',
              onChanged: (_) {},
            ),
          ),
        ),
      ),
      Example(
        'With text',
        Typed(
          initial: 'colour',
          builder: (context, controller, focus) => SizedBox(
            width: Widths.dialog,
            child: SearchField(
              controller: controller,
              focusNode: focus,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    ]),
    summary:
        'The search box with a magnifier before the text and a clear '
        'button when it has text.',
  ),
  CatalogEntry(
    'ObscuredField',
    (context, _) => Examples([
      Example(
        'Empty',
        Typed(
          builder: (context, controller, _) => SizedBox(
            width: Widths.dialog,
            child: ObscuredField(controller: controller),
          ),
        ),
      ),
      Example(
        'Typed',
        Typed(
          initial: 'correct horse',
          builder: (context, controller, _) => SizedBox(
            width: Widths.dialog,
            child: ObscuredField(controller: controller),
          ),
        ),
      ),
    ]),
    summary: 'The older field for a passphrase: a Field that hides its text.',
  ),
  CatalogEntry(
    'CopyableText',
    (context, _) => Examples([
      const Example('Block', CopyableText('bb_ui 0.17.0')),
      const Example('Inline', CopyableText('bb_ui 0.17.0', inline: true)),
    ]),
    summary:
        'Monospace text with a copy button, shown in a box or inline '
        'after the text.',
  ),
]);
