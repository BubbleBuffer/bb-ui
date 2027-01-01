// Long lists: 5000 rows of uneven height, in the kit's anchored list and in a
// ListView. No web code: the same file runs in Flutter.
import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat/theme/bb_theme.dart';
// Needed in Flutter, whose widgets.dart does not export it.
// ignore: unnecessary_import
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
// ignore: unnecessary_import
import 'package:flutter/material.dart'
    show DefaultMaterialLocalizations, SelectionArea;
import 'package:flutter/widgets.dart';

const title = 'Lists';

// An island: the whole app is one part of the page that changes.
Widget page() => const Builder(builder: listsIsland);

Widget listsIsland(BuildContext context) => const ListsApp();

class ListsApp extends StatelessWidget {
  const ListsApp({super.key, this.brightness});

  /// The device's when null.
  final Brightness? brightness;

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
      brightness: brightness ?? MediaQuery.platformBrightnessOf(context),
      density: Density.forPlatform(defaultTargetPlatform),
      child: child!,
    ),
    home: const _Home(),
  );
}

const _words = [
  'harbour',
  'lantern',
  'tide',
  'copper',
  'meadow',
  'signal',
  'orchard',
];

/// From one line to many, the same for one id everywhere.
String _text(int id) => [
  for (var i = 0; i <= (id.abs() * 37) % 41; i++)
    _words[(id.abs() + i * 3) % _words.length],
].join(' ');

class _Row {
  const _Row(this.id, this.text);
  final int id;
  final String text;
}

class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  var _rows = [for (var i = 0; i < 5000; i++) _Row(i, _text(i))];
  var _at = <String, int>{};
  final _list = AnchoredListController();
  final _plain = ScrollController();
  bool _atEnd = false, _asListView = false, _shown = true;
  int _first = 0, _marked = 0;

  /// The id of the row the anchored list reports at its top.
  final _top = ValueNotifier(0);

  /// The row the list was last opened at, and how many times it was.
  int? _openAt;
  int _opened = 0;

  @override
  void initState() {
    super.initState();
    _index();
  }

  @override
  void dispose() {
    _list.dispose();
    _plain.dispose();
    _top.dispose();
    super.dispose();
  }

  void _index() =>
      _at = {for (var i = 0; i < _rows.length; i++) '${_rows[i].id}': i};

  void _set(VoidCallback change) => setState(() {
    change();
    _index();
  });

  void _older() => _set(() {
    final oldest = _rows.first.id;
    _rows = [for (var i = oldest - 50; i < oldest; i++) _Row(i, _text(i))]
      ..addAll(_rows);
  });

  /// One more piece of the last row, as an answer that streams in.
  void _stream() => setState(() {
    final last = _rows.last;
    _rows[_rows.length - 1] = _Row(
      last.id,
      '${last.text} and more of the answer arrives',
    );
  });

  /// Makes rows above what is read longer.
  void _grow() => setState(() {
    for (var i = _first - 1; i >= 0 && i > _first - 4; i--) {
      _rows[i] = _Row(_rows[i].id, '${_rows[i].text} ${_text(_rows[i].id)}');
    }
  });

  Widget _row(BuildContext context, int index) {
    final row = _rows[index];
    final c = context.colors;
    return Padding(
      key: ValueKey(row.id),
      padding: const EdgeInsets.symmetric(
        horizontal: Space.md,
        vertical: Space.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Row ${row.id}', style: ts(context.type.ui, c.textSecondary)),
          Text(row.text, style: ts(context.type.ui, c.textPrimary)),
          if (row.id % 10 == 3)
            Button.secondary(
              label: 'Mark ${row.id}',
              intent: Run(() => setState(() => _marked = row.id)),
            ),
        ],
      ),
    );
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
                Button.secondary(label: 'Add older', intent: Run(_older)),
                Button.secondary(label: 'Stream', intent: Run(_stream)),
                Button.secondary(label: 'Grow above', intent: Run(_grow)),
                Button.secondary(
                  label: 'Go to 2500',
                  intent: Run(() => _list.jumpToIndex(_at['2500']!)),
                ),
                Button.secondary(
                  label: 'Go to the end',
                  intent: Run(_list.jumpToEnd),
                ),
                Button.secondary(
                  label: 'Open at 1200',
                  intent: Run(
                    () => setState(() {
                      _openAt = _at['1200'];
                      _opened++;
                      _atEnd = false;
                    }),
                  ),
                ),
                Button.secondary(
                  label: '100 rows',
                  intent: Run(() => _set(() => _rows = _rows.sublist(0, 100))),
                ),
                Button.secondary(
                  label: 'ListView',
                  intent: Run(() => setState(() => _asListView = !_asListView)),
                ),
                Button.secondary(
                  label: 'Remove list',
                  intent: Run(() => setState(() => _shown = !_shown)),
                ),
                ValueListenableBuilder(
                  valueListenable: _top,
                  builder: (context, top, child) => Text(
                    '${_rows.length} rows, marked $_marked, top $top',
                    style: ts(context.type.ui, c.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          if (_shown)
            Expanded(
              child: SelectionArea(
                child: _asListView
                    ? ListView.builder(
                        controller: _plain,
                        itemCount: _rows.length,
                        itemBuilder: _row,
                      )
                    : AnchoredList(
                        key: ValueKey(_opened),
                        initialIndex: _openAt,
                        onTopIndexChanged: (first) =>
                            _top.value = _rows[first].id,
                        controller: _list,
                        itemCount: _rows.length,
                        itemBuilder: _row,
                        keyOf: (i) => '${_rows[i].id}',
                        indexOf: (key) => _at[key],
                        following: _atEnd,
                        onVisibleRangeChanged: (first, last) {
                          _first = first;
                          final atEnd = last >= _rows.length - 1;
                          if (atEnd != _atEnd) setState(() => _atEnd = atEnd);
                        },
                      ),
              ),
            ),
        ],
      ),
    );
  }
}
