// A small app that opens screens, dialogs, panels, menus and a toast. No web
// code: the same file runs in Flutter.
import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat/theme/bb_theme.dart';
import 'package:flutter/widgets.dart';

const title = 'Screens';

// An island: the whole app is one part of the page that changes.
Widget page() => const Builder(builder: screensIsland);

Widget screensIsland(BuildContext context) => const ScreensApp();

class ScreensApp extends StatelessWidget {
  const ScreensApp({super.key, this.brightness});

  /// The device's when null.
  final Brightness? brightness;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: title,
    color: const Color(0xff808080),
    debugShowCheckedModeBanner: false,
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, animation, secondary) => builder(context),
    ),
    builder: (context, child) => BbThemeScope(
      brightness: brightness ?? MediaQuery.platformBrightnessOf(context),
      density: Density.forPlatform(defaultTargetPlatform),
      child: child!,
    ),
    home: const _Home(),
  );
}

/// A button that only runs [run], such as to open something.
Widget _opens(String label, VoidCallback run, {Key? key}) => Button.secondary(
  key: key,
  label: label,
  intent: Run.open(run, id: label),
);

class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  String _name = 'Harbour';
  String _last = 'Nothing yet';

  void _say(String words) {
    if (mounted) setState(() => _last = words);
  }

  Future<void> _open() async {
    final result = await pushScreen<String>(
      context,
      (context) => _Project(_name),
    );
    _say('The project screen returned ${result ?? 'nothing'}');
  }

  Future<void> _rename() async {
    final name = await askName(context, title: 'Rename', initial: _name);
    if (name == null) return _say('Rename was closed');
    _name = name;
    _say('Renamed to $name');
  }

  Future<void> _delete() async {
    final yes = await showConfirm(
      context,
      title: 'Delete $_name?',
      message: 'Its 12 notes go too.',
      confirmLabel: 'Delete',
      danger: true,
    );
    _say(yes ? 'Deleted' : 'Kept');
  }

  Future<void> _settings() async {
    final result = await showPanel<String>(
      context,
      title: 'Settings',
      builder: (context) => const _Settings(),
      footer: (context) => DialogButtons(
        children: [
          const Button.secondary(label: 'Cancel', intent: DismissIntent()),
          Button.primary(
            label: 'Save',
            intent: Run(() => Navigator.of(context).pop('saved')),
          ),
        ],
      ),
    );
    _say('Settings ${result ?? 'closed'}');
  }

  Future<void> _menu(BuildContext button) async {
    final picked = await showPopover<String>(
      context,
      globalRectOf(button),
      (context) => MenuList(
        header: _name,
        children: [
          const MenuItem(label: 'Pin', intent: PickIntent('Pinned')),
          MenuItem(
            label: 'Rename',
            intent: Run.open(_rename, id: 'menu-rename'),
            closesMenu: true,
          ),
          const MenuSeparator(),
          const MenuItem(
            label: 'Archive',
            intent: PickIntent('Archived'),
            danger: true,
          ),
        ],
      ),
    );
    if (picked != null) _say(picked);
  }

  Future<void> _commands() async {
    final command = await showCommandPalette(
      context,
      commands: const [
        PaletteCommand(
          id: 'open',
          title: 'Open project',
          intent: PickIntent('open'),
        ),
        PaletteCommand(
          id: 'rename',
          title: 'Rename project',
          intent: PickIntent('rename'),
        ),
        PaletteCommand(
          id: 'delete',
          title: 'Delete project',
          intent: PickIntent('delete'),
        ),
      ],
    );
    _say(command == null ? 'No command' : 'Chose ${command.title}');
  }

  void _notify() => showActionToast(
    context,
    title: 'Note saved',
    message: 'In $_name.',
    actionLabel: 'Undo',
    action: Run(() => _say('Undone')),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ColoredBox(
      color: c.bgPrimary,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                _name,
                style: tsDisplay(context.type.h3, c.textPrimary),
              ),
            ),
            const Gap(Space.xs),
            Text(_last, style: ts(context.type.ui, c.textSecondary)),
            const Gap(Space.lg),
            Wrap(
              spacing: Space.sm,
              runSpacing: Space.sm,
              children: [
                _opens('Open project', _open),
                _opens('Rename', _rename),
                _opens('Delete', _delete),
                _opens('Settings', _settings),
                Builder(
                  builder: (button) => _opens('More', () => _menu(button)),
                ),
                _opens('Commands', _commands),
                _opens('Notify', _notify),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The second screen. With changes that are not saved, going back asks first.
class _Project extends StatefulWidget {
  const _Project(this.name);
  final String name;

  @override
  State<_Project> createState() => _ProjectState();
}

class _ProjectState extends State<_Project> {
  bool _changed = false;

  Future<void> _leave() async {
    final yes = await showConfirm(
      context,
      title: 'Leave without saving?',
      confirmLabel: 'Leave',
    );
    if (yes && mounted) Navigator.of(context).pop('left');
  }

  Future<void> _about() => showModalPanel<void>(
    context,
    (context) => DialogFrame(
      title: 'About ${widget.name}',
      body: [
        Text(
          'Twelve notes, last changed today.',
          style: ts(context.type.ui, context.colors.textSecondary),
        ),
      ],
      footer: DialogButtons(
        children: [
          Button.secondary(
            label: 'Back to start',
            intent: Run(
              () => Navigator.of(
                context,
                rootNavigator: true,
              ).popUntil((route) => route.isFirst),
            ),
          ),
          const Button.primary(label: 'Done', intent: DismissIntent()),
        ],
      ),
    ),
    shrink: true,
    width: Widths.dialog,
  );

  @override
  Widget build(BuildContext context) => PopScope<String>(
    canPop: !_changed,
    onPopInvokedWithResult: (popped, result) {
      if (!popped) _leave();
    },
    child: ScreenScaffold(
      title: widget.name,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _changed ? 'Changes not saved' : 'All saved',
              style: ts(context.type.ui, context.colors.textSecondary),
            ),
            const Gap(Space.lg),
            Wrap(
              spacing: Space.sm,
              runSpacing: Space.sm,
              children: [
                Button.secondary(
                  label: _changed ? 'Save' : 'Change',
                  intent: Run(() => setState(() => _changed = !_changed)),
                ),
                _opens('About', _about),
                Button.primary(
                  label: 'Done',
                  intent: Run(() => Navigator.of(context).pop('done')),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _Settings extends StatefulWidget {
  const _Settings();

  @override
  State<_Settings> createState() => _SettingsState();
}

class _SettingsState extends State<_Settings> {
  final _author = TextEditingController(text: 'Bubbles');
  String _model = 'Standard';

  @override
  void dispose() {
    _author.dispose();
    super.dispose();
  }

  /// A dialog over the panel, and from it a question over the dialog.
  Future<void> _advanced() => showModalPanel<void>(
    context,
    (context) => DialogFrame(
      title: 'Advanced',
      body: [
        Text(
          'The model is $_model.',
          style: ts(context.type.ui, context.colors.textSecondary),
        ),
      ],
      footer: DialogButtons(
        children: [
          Button.secondary(
            label: 'Reset',
            intent: Run.open(() async {
              final yes = await showConfirm(
                context,
                title: 'Reset all settings?',
                confirmLabel: 'Reset',
                danger: true,
              );
              if (yes && mounted) setState(() => _model = 'Default');
            }, id: 'reset'),
          ),
          const Button.primary(label: 'Done', intent: DismissIntent()),
        ],
      ),
    ),
    shrink: true,
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Field(label: 'Author', controller: _author),
      const Gap(Space.md),
      _opens('Advanced', _advanced),
    ],
  );
}
