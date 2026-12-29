import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../../gallery_actions.dart';
import '../../key_bar_specimen.dart';
import '../catalog_model.dart';
import '../catalog_tokens.dart';

const _displays = [
  DisplayInfo(
    id: '1',
    label: 'Display 1 · main',
    width: Sample.screenWidth,
    height: Sample.screenHeight,
    detail: 'Main',
  ),
  DisplayInfo(
    id: '2',
    label: 'Display 2',
    width: Sample.screen2Width,
    height: Sample.screen2Height,
    x: Sample.screenWidth,
  ),
];

final devicesSection = CatalogSection('devices', 'Devices and session', [
  CatalogEntry(
    'DeviceRow',
    (context, _) => Examples([
      Example(
        'Online, selectable',
        Live<bool>(
          initial: true,
          builder: (context, selected, put) => SizedBox(
            width: Widths.sheet,
            child: DeviceRow(
              icon: Ico.monitor,
              title: 'Studio PC',
              status: const StatusPill('Online', kind: StatusKind.online),
              id: 'H4PD-R8TN-B7QK',
              meta: const ['Last mode Game'],
              selected: selected,
              intent: put(!selected),
              trailing: Button.primary(
                label: 'Connect',
                size: ControlSize.lg,
                intent: pressed,
              ),
            ),
          ),
        ),
      ),
      Example(
        'Hosting',
        SizedBox(
          width: Widths.sheet,
          child: DeviceRow(
            icon: Ico.server,
            title: 'DESKTOP',
            status: const StatusPill('Hosting', kind: StatusKind.active),
            meta: const ['Phone connected'],
            trailing: Button.quiet(
              label: 'Manage',
              icon: Ico.settings,
              intent: pressed,
            ),
          ),
        ),
      ),
      Example(
        'Framed',
        SizedBox(
          width: Widths.sheet,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: Space.sm,
            children: [
              DeviceRow(
                icon: Ico.monitorPlay,
                title: 'Studio PC',
                status: const StatusPill('Online', kind: StatusKind.online),
                meta: const ['Last used today'],
                framed: true,
                accent: true,
                semanticLabel: 'Connect to Studio PC',
                intent: pressed,
                trailing: Button.icon(
                  Ico.more,
                  semanticLabel: 'Studio PC options',
                  intent: pressed,
                ),
              ),
              DeviceRow(
                icon: Ico.laptop,
                title: 'Laptop',
                meta: const ['Last used yesterday'],
                framed: true,
                intent: pressed,
              ),
            ],
          ),
        ),
      ),
      const Example(
        'No Action answers',
        SizedBox(
          width: Widths.sheet,
          child: DeviceRow(
            icon: Ico.laptop,
            title: 'Studio PC',
            meta: ['Last seen 2 Oct'],
            intent: UnavailableIntent(),
          ),
        ),
      ),
      const Example(
        'Offline, unavailable',
        SizedBox(
          width: Widths.sheet,
          child: DeviceRow(
            icon: Ico.laptop,
            title: 'Office tower',
            status: StatusPill('Offline'),
            meta: ['Last seen 2 Oct'],
            trailing: Button.secondary(
              label: 'Connect',
              size: ControlSize.lg,
              intent: UnavailableIntent(),
            ),
          ),
        ),
      ),
    ]),
    summary:
        'One row for a device in a list: its name, status, identifier and '
        'action.',
  ),
  CatalogEntry(
    'DetailPanel',
    (context, _) => Examples([
      Example(
        'With rows and actions',
        SizedBox(
          width: Widths.picker,
          child: DetailPanel(
            eyebrow: 'Selected',
            title: 'Studio PC',
            id: 'H4PD-R8TN-B7QK',
            rows: const [
              KeyValueRow('Relay', 'play.example.net', mono: true),
              KeyValueRow('Allowed', 'View and input'),
            ],
            actions: [Button.danger(label: 'Forget', intent: pressed)],
          ),
        ),
      ),
    ]),
    summary:
        'A panel of facts about the selected item: its name, identifier, '
        'rows and actions.',
  ),
  CatalogEntry(
    'KeyValueRow',
    (context, _) => Examples([
      const Example(
        'Plain',
        SizedBox(width: Widths.picker, child: KeyValueRow('Mode', 'Game')),
      ),
      const Example(
        'Mono',
        SizedBox(
          width: Widths.picker,
          child: KeyValueRow('Relay', 'play.example.net', mono: true),
        ),
      ),
      const Example(
        'Copyable, mono',
        SizedBox(
          width: Widths.picker,
          child: KeyValueRow(
            'Relay',
            'play.example.net',
            copyable: true,
            mono: true,
          ),
        ),
      ),
      Example(
        'With trailing icon button',
        SizedBox(
          width: Widths.picker,
          child: KeyValueRow(
            'Name',
            'Studio PC',
            trailing: Button.icon(
              Ico.settings,
              semanticLabel: 'Settings',
              intent: pressed,
            ),
          ),
        ),
      ),
    ]),
    summary:
        'A labelled value on one line, for facts in a panel or on its own.',
  ),
  CatalogEntry(
    'CodeField',
    (context, _) => Examples([
      Example(
        'Typing',
        Typed(
          builder: (context, controller, _) => SizedBox(
            width: Widths.dialog,
            child: CodeField(
              controller: controller,
              groups: Sample.codeGroups,
              placeholder: 'XXXX-XXXX',
              semanticLabel: 'One-time code',
            ),
          ),
        ),
      ),
      Example(
        'Filled',
        Typed(
          initial: Sample.oneTimeCode,
          builder: (context, controller, _) => SizedBox(
            width: Widths.dialog,
            child: CodeField(
              controller: controller,
              groups: Sample.codeGroups,
              semanticLabel: 'One-time code',
            ),
          ),
        ),
      ),
    ]),
    summary: 'A text field for a code or identifier, grouped and in capitals.',
  ),
  CatalogEntry(
    'CodeDisplay',
    (context, _) => Examples([
      const Example(
        'Medium',
        CodeDisplay(Sample.oneTimeCode, groups: Sample.codeGroups),
      ),
      const Example(
        'Large',
        CodeDisplay(
          Sample.oneTimeCode,
          groups: Sample.codeGroups,
          size: CodeDisplaySize.large,
        ),
      ),
    ]),
    summary:
        'A code or number shown in large grouped characters to type or '
        'compare.',
  ),
  CatalogEntry(
    'OneTimeCode',
    (context, _) => const Examples([
      Example(
        'Caption and copy',
        OneTimeCode(
          Sample.oneTimeCode,
          groups: Sample.codeGroups,
          label: 'Code',
          caption: 'Valid for 5 minutes',
        ),
      ),
    ]),
    summary:
        'A one-time code with a label, copy button and a caption saying '
        'how long it lasts.',
  ),
  CatalogEntry(
    'ComparisonNumber',
    (context, _) => const Examples([
      Example(
        'Comparison',
        ComparisonNumber(
          Sample.comparison,
          label: 'Compare',
          caption: 'It must match on the other device.',
        ),
      ),
    ]),
    summary:
        'The number both devices show for the person to compare, with a '
        'label and caption.',
  ),
  CatalogEntry(
    'QrFrame',
    (context, _) => Examples([
      Example(
        'Quiet zone',
        QrFrame(
          size: Sample.qrFrame,
          caption: 'Scan with the phone camera',
          child: FittedBox(
            child: Icon20(Ico.qrCode, size: IconSize.xxl, color: QrFrame.ink),
          ),
        ),
      ),
    ]),
    summary:
        'A light square with the quiet zone around a QR code and an '
        'optional caption.',
  ),
  CatalogEntry(
    'DisplayPicker',
    (context, _) => Examples([
      Example(
        'Map and list',
        Live<String>(
          initial: '1',
          builder: (context, selected, put) => DisplayPicker(
            displays: _displays,
            selectedId: selected,
            subtitle: '2 on Studio PC',
            intent: (display) => put(display.id),
          ),
        ),
      ),
    ]),
    also: const ['DisplayInfo'],
    summary:
        'A map and list for picking which screen to show, with the chosen '
        'one marked.',
  ),
  CatalogEntry(
    'EdgeTab',
    (context, _) => Examples([
      Example(
        'Resting',
        EdgeTab(
          label: 'Studio PC',
          value: '12 ms',
          mark: context.colors.accent,
          intent: pressed,
        ),
      ),
      const Example(
        'Disabled',
        EdgeTab(
          label: 'Studio PC',
          value: '12 ms',
          intent: UnavailableIntent(),
        ),
      ),
      Example(
        'Opened',
        EdgeTab(
          label: 'Studio PC',
          value: '12 ms',
          mark: context.colors.accent,
          opened: true,
          intent: pressed,
        ),
      ),
    ]),
    summary:
        'A small tab at the top edge of a full screen showing the '
        'connection.',
  ),
  CatalogEntry(
    'EdgeStrip',
    (context, _) => Examples([
      Example(
        'Groups',
        Live<bool>(
          initial: false,
          builder: (context, stats, put) => EdgeStrip(
            groups: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EdgeStripButton(
                    icon: Ico.pointer,
                    label: 'Captured',
                    signal: true,
                    intent: pressed,
                  ),
                  const Gap(Space.xs),
                  const KeyChord(['Ctrl', 'Alt', 'Z']),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EdgeStripButton(
                    icon: Ico.monitor,
                    label: 'Display',
                    menu: true,
                    intent: pressed,
                  ),
                  EdgeStripButton(
                    icon: Ico.activity,
                    label: 'Stats',
                    selected: stats,
                    intent: put(!stats),
                  ),
                  const EdgeStripButton(
                    icon: Ico.settings,
                    semanticLabel: 'Settings',
                    intent: UnavailableIntent(),
                  ),
                ],
              ),
              EdgeStripButton(
                icon: Ico.logOut,
                label: 'Leave',
                intent: pressed,
              ),
            ],
            pinLast: true,
          ),
        ),
      ),
      const Example('Docked, with keys', KeyBarSpecimen()),
      const Example('Docked, labelled', KeyBarSpecimen(labelled: true)),
    ]),
    also: const ['EdgeStripButton'],
    summary:
        'The open strip of session controls at the top edge, grouped and '
        'scrollable, or a flat bar docked at the bottom edge.',
  ),
  CatalogEntry(
    'KeyButton',
    (context, _) => Examples([
      Example('Label', KeyButton(label: 'F5', intent: pressed)),
      Example(
        'Icon, repeats while held',
        KeyButton(
          icon: Ico.arrowUp,
          semanticLabel: 'Up',
          repeats: true,
          intent: pressed,
        ),
      ),
      const Example(
        'Disabled',
        KeyButton(label: 'F6', intent: UnavailableIntent()),
      ),
    ]),
    summary:
        'One key on the screen, which can repeat while it is held and tell '
        'when it is let go.',
  ),
  CatalogEntry(
    'LatchKey',
    (context, _) => Examples([
      for (final state in KeyLatch.values)
        Example(
          state.name,
          Live<KeyLatch>(
            initial: state,
            builder: (context, value, put) =>
                LatchKey(label: 'Ctrl', value: value, intent: put),
          ),
        ),
    ]),
    also: const ['KeyLatch'],
    summary:
        'A modifier key a person taps: off, on for the next key only, or '
        'locked.',
  ),
  CatalogEntry(
    'KeyPad',
    (context, _) => Examples([
      Example(
        'Rows',
        SizedBox(
          width: Widths.picker,
          child: KeyPad(
            rows: [
              [
                for (final k in const ['Esc', 'Tab', 'Home', 'End'])
                  KeyButton(label: k, intent: pressed),
              ],
              [
                for (final k in const ['F1', 'F2', 'F3', 'F4', 'F5', 'F6'])
                  KeyButton(label: k, intent: pressed),
              ],
            ],
          ),
        ),
      ),
    ]),
    summary: 'Rows of keys that share the width evenly.',
  ),
  CatalogEntry(
    'ArrowPad',
    (context, _) => Examples([
      Example(
        'With keys around the arrows',
        ArrowPad(
          intent: (_) => pressed,
          center: KeyButton(label: 'Enter', intent: pressed),
          topLeft: KeyButton(label: 'Home', intent: pressed),
          bottomLeft: KeyButton(label: 'End', intent: pressed),
          topRight: KeyButton(label: 'PgUp', repeats: true, intent: pressed),
          bottomRight: KeyButton(label: 'PgDn', repeats: true, intent: pressed),
        ),
      ),
    ]),
    summary:
        'Four arrows in a cross that repeat while they are held, with places '
        'for five more keys.',
  ),
  CatalogEntry(
    'MetricsPanel',
    (context, _) => const Examples([
      Example(
        'With a trend',
        MetricsPanel(
          title: 'Stream',
          hint: 'Ctrl+Alt+S',
          trend: Sample.sparkline,
          trendCaption: 'frame time',
          trendValue: '16.7 ms',
          metrics: [
            Metric('round trip', '12 ms'),
            Metric('decode', '2.1 ms'),
            Metric('frames', '143.8 fps'),
          ],
        ),
      ),
      Example(
        'Metrics only',
        MetricsPanel(title: 'Link', metrics: [Metric('packet loss', '0.0%')]),
      ),
    ]),
    also: const ['Metric'],
    summary:
        'A corner panel of live measurements with a title, trend line and '
        'value rows.',
  ),
  CatalogEntry(
    'Sparkline',
    (context, _) => const Examples([
      Example(
        'Trend',
        SizedBox(width: Widths.popover, child: Sparkline(Sample.sparkline)),
      ),
    ]),
    summary: 'A small trend line through values, scaled to fit its box.',
  ),
]);
