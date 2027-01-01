// A small app that selects text and answers to keys. No web code: the same
// file runs in Flutter. What each key does is listed in ../../keys.json.
import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat/theme/bb_theme.dart';
// ignore: unnecessary_import
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
// ignore: unnecessary_import
import 'package:flutter/material.dart'
    show DefaultMaterialLocalizations, SelectableText, SelectionArea;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

const title = 'Keys';

// An island: the whole app is one part of the page that changes.
Widget page() => const Builder(builder: keysIsland);

Widget keysIsland(BuildContext context) => const KeysApp();

class KeysApp extends StatefulWidget {
  const KeysApp({super.key});

  @override
  State<KeysApp> createState() => _KeysAppState();
}

class _KeysAppState extends State<KeysApp> {
  /// What the keys and presses did, told by whatever is on top.
  final _log = ValueNotifier<List<String>>(const []);

  @override
  void dispose() {
    _log.dispose();
    super.dispose();
  }

  void _say(String words) => _log.value = [..._log.value, words];

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: title,
    color: const Color(0xff808080),
    debugShowCheckedModeBanner: false,
    localizationsDelegates: const [DefaultMaterialLocalizations.delegate],
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, animation, secondary) => builder(context),
    ),
    builder: (context, child) => BbThemeScope(
      brightness: MediaQuery.platformBrightnessOf(context),
      density: Density.forPlatform(defaultTargetPlatform),
      // Around every route: heard while nothing has the focus.
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyP, control: true): () =>
              _say('app:palette'),
        },
        child: child!,
      ),
    ),
    home: _Home(_log, _say),
  );
}

class Say extends Intent {
  const Say(this.word);
  final String word;
}

class _Never extends Intent {
  const _Never();
}

/// Bound to a key and never enabled.
class _Off extends Action<_Never> {
  @override
  bool isEnabled(_Never intent) => false;
  @override
  Object? invoke(_Never intent) => null;
}

class _Home extends StatefulWidget {
  const _Home(this.log, this.say);
  final ValueNotifier<List<String>> log;
  final void Function(String words) say;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _say(String words) => widget.say(words);

  /// Whether the box that removes itself has.
  var _gone = false;

  KeyEventResult _leave(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.keyR) {
      return KeyEventResult.ignored;
    }
    _say('gone');
    setState(() => _gone = true);
    return KeyEventResult.handled;
  }

  void _ask() => Navigator.of(context).push<void>(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: const Color(0x66000000),
      barrierLabel: 'Close',
      pageBuilder: (context, animation, secondary) => Center(
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyI, control: true): () =>
                _say('inside'),
          },
          child: ColoredBox(
            color: context.colors.bgPrimary,
            child: Padding(
              padding: const EdgeInsets.all(Space.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Asked',
                    style: ts(context.type.ui, context.colors.textPrimary),
                  ),
                  const Gap(Space.md),
                  const _Box('Inside', autofocus: true),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Map<Type, Action<Intent>> _sayAs(String who) => {
    Say: CallbackAction<Say>(
      onInvoke: (intent) {
        _say('$who:${intent.word}');
        return null;
      },
    ),
    _Never: _Off(),
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = ts(context.type.ui, c.textPrimary);
    return ColoredBox(
      color: c.bgPrimary,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Outside the selection', style: text),
            const Gap(Space.md),
            SelectionArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('The first block of an answer.', style: text),
                  const Gap(Space.sm),
                  Semantics(
                    link: true,
                    child: GestureDetector(
                      onTap: () => _say('link'),
                      child: Text('Open the notes', style: text),
                    ),
                  ),
                  const Gap(Space.sm),
                  Semantics(
                    label: 'Read aloud only',
                    excludeSemantics: true,
                    child: Text('The second block ends it.', style: text),
                  ),
                  const Gap(Space.sm),
                  Button.secondary(
                    label: 'Keep',
                    intent: Run(() => _say('keep')),
                  ),
                  SelectionContainer.disabled(
                    child: Text('Not to be copied', style: text),
                  ),
                  Text('The last block.', style: text),
                ],
              ),
            ),
            const Gap(Space.md),
            // A style of the theme does not say its baseline, which Flutter's
            // SelectableText asks of one given to it.
            DefaultTextStyle(
              style: text,
              child: const SelectableText('Selected on its own'),
            ),
            const Gap(Space.md),
            const _Placed(),
            const Gap(Space.md),
            Shortcuts(
              shortcuts: const {
                SingleActivator(LogicalKeyboardKey.keyK, control: true): Say(
                  'control k',
                ),
                SingleActivator(LogicalKeyboardKey.keyK, meta: true): Say(
                  'meta k',
                ),
                SingleActivator(LogicalKeyboardKey.keyJ): Say('j'),
                SingleActivator(
                  LogicalKeyboardKey.keyL,
                  shift: true,
                  includeRepeats: false,
                ): Say(
                  'once',
                ),
                CharacterActivator('?'): Say('help'),
                SingleActivator(LogicalKeyboardKey.keyO, control: true):
                    _Never(),
              },
              child: Actions(
                actions: _sayAs('outer'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Box('Outer'),
                    if (!_gone) _Box('Gone', onKey: _leave),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _ask,
                      child: const _Box('Ask', focus: false),
                    ),
                    Actions(
                      actions: _sayAs('inner'),
                      child: const _Box('Inner'),
                    ),
                    Focus(
                      canRequestFocus: false,
                      skipTraversal: true,
                      onKeyEvent: (node, event) => _key('around', event),
                      child: _Box(
                        'Node',
                        onKey: (node, event) => _key('node', event),
                      ),
                    ),
                    CallbackShortcuts(
                      bindings: {
                        const SingleActivator(LogicalKeyboardKey.keyM): () =>
                            _say('callback'),
                      },
                      child: const _Box('Callback'),
                    ),
                    FocusableActionDetector(
                      shortcuts: const {
                        SingleActivator(LogicalKeyboardKey.enter): Say('go'),
                      },
                      child: const _Box('Detector', focus: false),
                    ),
                    SizedBox(
                      width: 240,
                      child: Field(label: 'Note', controller: _note),
                    ),
                  ],
                ),
              ),
            ),
            const Gap(Space.md),
            ValueListenableBuilder<List<String>>(
              valueListenable: widget.log,
              builder: (context, log, child) =>
                  Text('Log: ${log.join(', ')}', style: text),
            ),
          ],
        ),
      ),
    );
  }

  /// The node takes `n`, the one around it `a`: what the node takes is not
  /// heard around it.
  KeyEventResult _key(String who, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (who == 'node' && key == LogicalKeyboardKey.keyJ ||
        who == 'around' &&
            (key == LogicalKeyboardKey.keyJ ||
                key == LogicalKeyboardKey.keyA)) {
      _say('$who:${key == LogicalKeyboardKey.keyJ ? 'j' : 'a'}');
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }
}

/// A press gives it the keyboard.
class _Box extends StatefulWidget {
  const _Box(
    this.name, {
    this.onKey,
    this.focus = true,
    this.autofocus = false,
  });
  final String name;
  final FocusOnKeyEventCallback? onKey;

  /// False where what is around it holds the focus.
  final bool focus;

  /// Whether keys are heard before anything was pressed.
  final bool autofocus;

  @override
  State<_Box> createState() => _BoxState();
}

class _BoxState extends State<_Box> {
  late final _node = FocusNode(onKeyEvent: widget.onKey);

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Padding(
      padding: const EdgeInsets.all(Space.sm),
      child: Text(
        widget.name,
        style: ts(context.type.ui, context.colors.textSecondary),
      ),
    );
    if (!widget.focus) return text;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _node.requestFocus,
      child: Focus(focusNode: _node, autofocus: widget.autofocus, child: text),
    );
  }
}

/// A [Positioned] that stands below other widgets, not in the stack's list.
class _Placed extends StatefulWidget {
  const _Placed();

  @override
  State<_Placed> createState() => _PlacedState();
}

class _PlacedState extends State<_Placed> with SingleTickerProviderStateMixin {
  late final _at = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1),
    value: 1,
  );

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 240,
    height: 64,
    child: Stack(
      children: [
        AnimatedBuilder(
          animation: _at,
          builder: (context, _) => Positioned(
            right: 0,
            bottom: 0,
            width: 16,
            height: 16,
            child: Semantics(
              label: 'animated corner',
              child: ColoredBox(color: context.colors.textPrimary),
            ),
          ),
        ),
        const _Corner(),
      ],
    ),
  );
}

class _Corner extends StatelessWidget {
  const _Corner();

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    top: 0,
    width: 16,
    height: 16,
    child: Semantics(
      label: 'stateless corner',
      child: ColoredBox(color: context.colors.textSecondary),
    ),
  );
}
