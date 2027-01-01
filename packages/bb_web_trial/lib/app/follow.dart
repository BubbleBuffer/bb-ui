// A transcript that follows the end while its last answer streams in, until the
// person scrolls up: told by scroll notifications, as the kit's TranscriptList
// does it. No web code: the same file runs in Flutter.
import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat/theme/bb_theme.dart';
// Needed in Flutter, whose widgets.dart does not export it.
// ignore: unnecessary_import
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
// ignore: unnecessary_import
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/widgets.dart';

const title = 'Follow';

// An island: the whole app is one part of the page that changes.
Widget page() => const Builder(builder: followIsland);

Widget followIsland(BuildContext context) => const FollowApp();

class FollowApp extends StatelessWidget {
  const FollowApp({super.key, this.brightness});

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

class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  final _rows = [
    for (var i = 0; i < 200; i++)
      'Message $i. ${'The tide turns and the lanterns are lit. ' * (1 + i * 7 % 5)}',
  ];
  final _list = AnchoredListController();
  bool _following = true, _programmatic = false;

  /// Which way the person last scrolled, and how many scrolls have ended.
  var _turned = ScrollDirection.idle;
  var _ended = 0;

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  void _stream() => setState(() => _rows.last = '${_rows.last}\nAnd more.');

  bool get _atBottom {
    final scroll = _list.scroll;
    if (!scroll.hasClients) return true;
    final p = scroll.position;
    return p.maxScrollExtent - p.pixels <= 24;
  }

  bool _heard(Notification n) {
    if (n is UserScrollNotification) {
      if (n.direction != ScrollDirection.idle) {
        setState(() => _turned = n.direction);
      }
    } else if (n is ScrollUpdateNotification || n is ScrollEndNotification) {
      if (n is ScrollEndNotification) setState(() => _ended++);
      if (!_programmatic && _atBottom != _following) {
        setState(() => _following = !_following);
      }
    }
    return false;
  }

  Future<void> _latest() async {
    setState(() => _following = true);
    _programmatic = true;
    await _list.scroll.animateTo(
      _list.scroll.position.maxScrollExtent,
      duration: Motion.standard,
      curve: Motion.ease,
    );
    _programmatic = false;
    if (mounted && _following) _list.jumpToEnd();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ColoredBox(
      color: c.bgPrimary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(Space.sm),
            child: Wrap(
              spacing: Space.sm,
              runSpacing: Space.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Button.secondary(label: 'Stream', intent: Run(_stream)),
                Text(
                  '${_following ? 'following' : 'away'}, '
                  'turned ${_turned.name}, ended $_ended',
                  style: ts(context.type.ui, c.textSecondary),
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                NotificationListener<Notification>(
                  onNotification: _heard,
                  child: AnchoredList(
                    controller: _list,
                    following: _following,
                    itemCount: _rows.length,
                    itemBuilder: (context, i) => Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Space.md,
                        vertical: Space.xs,
                      ),
                      child: Text(
                        _rows[i],
                        style: ts(context.type.ui, c.textPrimary),
                      ),
                    ),
                    keyOf: (i) => '$i',
                    indexOf: int.tryParse,
                  ),
                ),
                if (!_following)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: Space.md,
                    child: Center(
                      child: Button.secondary(
                        label: 'Jump to latest',
                        intent: Run(_latest),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
