// The wrapper that opens the command palette. It lives here, not with the
// other Actions, so a control does not carry the palette into every app.

import 'package:flutter/widgets.dart';

import 'palette_command.dart';
import 'show_command_palette.dart';

/// Opens the command palette over [CommandPaletteActions]' `commands`.
class OpenCommandPaletteIntent extends Intent {
  const OpenCommandPaletteIntent();
}

/// Answers [OpenCommandPaletteIntent] by showing the command palette for
/// [commands] and, when the person runs one, invoking its
/// [PaletteCommand.intent] from where the open was asked for. Bind a key to
/// the Intent with `Shortcuts`; closing needs nothing (Escape, or
/// `DismissIntent`).
class CommandPaletteActions extends StatelessWidget {
  const CommandPaletteActions({
    super.key,
    required this.commands,
    required this.child,
  });
  final List<PaletteCommand> commands;
  final Widget child;

  @override
  Widget build(BuildContext context) => Actions(
    actions: {OpenCommandPaletteIntent: _OpenPalette(commands, context)},
    child: child,
  );
}

class _OpenPalette extends ContextAction<OpenCommandPaletteIntent> {
  _OpenPalette(this.commands, this.home);
  final List<PaletteCommand> commands;
  final BuildContext home;

  @override
  Object? invoke(OpenCommandPaletteIntent intent, [BuildContext? context]) =>
      _open(context ?? home);

  Future<void> _open(BuildContext from) async {
    final picked = await showCommandPalette(from, commands: commands);
    if (picked != null && from.mounted) picked.invoke(from);
  }
}
