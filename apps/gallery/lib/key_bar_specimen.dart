// A bar of keys at the bottom of a phone-sized stage: a text field that keeps
// its focus, modifiers above the on-screen keyboard, and pads that open upward.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import 'gallery_tokens.dart';

/// The modifier keys of the specimens.
const modifierNames = ['Ctrl', 'Alt', 'Shift', 'Win'];

const _functionKeys = [
  ['F1', 'F2', 'F3', 'F4', 'F5', 'F6'],
  ['F7', 'F8', 'F9', 'F10', 'F11', 'F12'],
];

/// A text field over a docked strip, with keys that say what they sent. A
/// [labelled] strip names its buttons and has the modifiers over them.
class KeyBarSpecimen extends StatefulWidget {
  const KeyBarSpecimen({super.key, this.labelled = false});
  final bool labelled;

  @override
  State<KeyBarSpecimen> createState() => _KeyBarSpecimenState();
}

class _KeyBarSpecimenState extends State<KeyBarSpecimen> {
  final _text = TextEditingController();
  final _latches = ValueNotifier(<String, KeyLatch>{});
  String? _open;
  String _sent = 'No key yet';

  @override
  void dispose() {
    _text.dispose();
    _latches.dispose();
    super.dispose();
  }

  void _latch(String name, KeyLatch value) =>
      _latches.value = {..._latches.value, name: value};

  void _send(String key) {
    final held = [
      for (final name in modifierNames)
        if ((_latches.value[name] ?? KeyLatch.off) != KeyLatch.off) name,
    ];
    setState(() => _sent = [...held, key].join('+'));
    _latches.value = {
      for (final MapEntry(:key, :value) in _latches.value.entries)
        key: value == KeyLatch.once ? KeyLatch.off : value,
    };
  }

  Widget _modifiers() => ValueListenableBuilder(
    valueListenable: _latches,
    builder: (context, latches, _) => KeyPad(
      rows: [
        [
          for (final name in modifierNames)
            LatchKey(
              key: ValueKey('latch-$name'),
              label: name,
              value: latches[name] ?? KeyLatch.off,
              intent: (value) => Run(() => _latch(name, value)),
            ),
        ],
      ],
    ),
  );

  KeyButton _key(String name, {bool repeats = false}) => KeyButton(
    key: ValueKey('key-$name'),
    label: name,
    repeats: repeats,
    intent: Run(() => _send(name)),
  );

  Widget _item(String name, Ico icon, Widget Function() pad) => Builder(
    builder: (anchor) => EdgeStripButton(
      key: ValueKey('open-$name'),
      icon: icon,
      label: widget.labelled ? name : null,
      semanticLabel: name,
      menu: true,
      selected: _open == name,
      intent: Run(() => _show(anchor, name, pad)),
    ),
  );

  void _show(BuildContext anchor, String name, Widget Function() pad) {
    setState(() => _open = name);
    showPopover<void>(
      anchor,
      globalRectOf(anchor),
      above: true,
      keepFocus: true,
      (_) => MenuSurface(padding: const EdgeInsets.all(Space.sm), child: pad()),
    ).whenComplete(() {
      if (mounted) setState(() => _open = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: Specimen.column,
      height: Specimen.keyBar,
      color: c.bgTertiary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(Space.lg),
            child: Field(controller: _text, label: 'Keeps the focus'),
          ),
          Expanded(
            child: Center(
              child: Text(
                _sent,
                style: ts(context.type.ui, c.textPrimary, mono: true),
              ),
            ),
          ),
          EdgeStrip.docked(
            labelled: widget.labelled,
            items: [
              _item(
                'Keys',
                Ico.keyboard,
                () => SizedBox(
                  width: Widths.notice - Space.xxxl,
                  child: KeyPad(
                    rows: [
                      [
                        for (final k in const ['Esc', 'Tab', 'Home', 'End'])
                          _key(k),
                      ],
                      for (final row in _functionKeys)
                        [for (final k in row) _key(k)],
                    ],
                  ),
                ),
              ),
              _item(
                'Arrows',
                Ico.arrowUp,
                () => ArrowPad(
                  intent: (arrow) => Run(() => _send(arrow.name)),
                  center: _key('Enter'),
                  topRight: _key('PgUp', repeats: true),
                  bottomRight: _key('PgDn', repeats: true),
                ),
              ),
              if (widget.labelled) ...[
                EdgeStripButton(
                  icon: Ico.folder,
                  label: 'Files',
                  intent: Run(() => _send('Files')),
                ),
                EdgeStripButton(
                  icon: Ico.more,
                  label: 'More',
                  intent: Run(() => _send('More')),
                ),
              ],
            ],
            above: widget.labelled ? _modifiers() : null,
            below: widget.labelled ? null : _modifiers(),
          ),
        ],
      ),
    );
  }
}
