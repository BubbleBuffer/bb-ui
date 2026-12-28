import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bb_mockups/board/board_controller.dart';
import 'package:bb_mockups/board/board_source.dart';
import 'package:bb_mockups/mockup_tokens.dart';
import 'package:bb_mockups/view/missing_box.dart';
import 'package:bb_mockups/view/mockups_app.dart';
import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A server in memory: its files outlive the page.
class _Files implements BoardSource {
  _Files(this.board);

  String board;
  String comments = '{"v":1,"comments":[]}';
  final _changes = StreamController<void>.broadcast();

  void change(String text) {
    board = text;
    _changes.add(null);
  }

  @override
  Map<String, String> place = {};
  @override
  Stream<void> get changes => _changes.stream;
  @override
  Future<String> readBoard() async => board;
  @override
  Future<String> readComments() async => comments;
  @override
  Future<void> writeComments(String text) async => comments = text;
  @override
  Future<Uint8List?> readPicture(String name) async {
    final file = File('sample/$name');
    return file.existsSync() ? file.readAsBytesSync() : null;
  }

  @override
  void ready(Size size) {}
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<BoardController> _open(WidgetTester tester, _Files files) async {
  tester.view.physicalSize = const Size(1600, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = BoardController(files);
  addTearDown(controller.dispose);
  // Pictures are decoded outside the test's own clock.
  await tester.runAsync(controller.load);
  await tester.pumpWidget(MockupsApp(controller, key: UniqueKey()));
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  final sample = File('sample/board.json').readAsStringSync();

  testWidgets('every version and screen of the sample stands on the board', (
    tester,
  ) async {
    final controller = await _open(tester, _Files(sample));
    expect(controller.board!.mistakes, isEmpty);
    for (final device in Device.values) {
      for (final dark in [false, true]) {
        controller
          ..device = device
          ..dark = dark;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
    expect(_key('screen-back'), findsNWidgets(2));
    for (final version in ['list', 'day']) {
      for (final screen in ['notes', 'note', 'settings']) {
        expect(_key('$version/$screen'), findsOneWidget);
      }
    }
    expect(find.byType(MissingBox), findsNWidgets(4));
    expect(
      find.text('Text editor (A · Plain list, One note; B · By day, One note)'),
      findsOneWidget,
    );
  });

  testWidgets('a part of the app gets its data and its colours', (
    tester,
  ) async {
    final board = jsonEncode({
      'v': 1,
      'title': 'Parts',
      'screens': [
        {'id': 'one', 'title': 'One'},
      ],
      'versions': [
        {
          'id': 'a',
          'name': 'A',
          'screens': {
            'one': {
              'children': [
                {
                  'type': 'part',
                  'name': 'map',
                  'data': {'place': 'Home'},
                },
              ],
            },
          },
        },
      ],
    });
    final controller = await _open(tester, _Files(board));
    expect(controller.board!.mistakes, isEmpty);
    expect(find.text('This build has no part "map"'), findsOneWidget);

    late Color ground;
    late Size size;
    await tester.pumpWidget(
      MockupsApp(
        controller,
        key: UniqueKey(),
        profile: ThemeProfile(
          light: AppColors.darkTheme,
          dark: AppColors.darkTheme,
        ),
        parts: {
          'map': (context, data) => LayoutBuilder(
            builder: (context, box) {
              ground = context.colors.bgPrimary;
              size = box.biggest;
              return Text('${data['place']}');
            },
          ),
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(ground, AppColors.darkTheme.bgPrimary);
    expect(size, controller.device.size);
  });

  testWidgets('a broken board says where, and draws the rest', (tester) async {
    final files = _Files(
      jsonEncode({
        'v': 1,
        'title': 'Broken',
        'screens': [
          {'id': 'one', 'title': 'One'},
        ],
        'versions': [
          {
            'id': 'a',
            'name': 'A',
            'screens': {
              'one': {
                'children': [
                  {'type': 'wheel'},
                  {'type': 'toggle', 'id': 'on'},
                  {'type': 'text', 'text': 'Still here'},
                  {
                    'type': 'notice',
                    'title': 'Nor this',
                    'action': {'id': 'x', 'label': 'X'},
                  },
                ],
                'go': {'on': 'nowhere'},
              },
            },
          },
        ],
      }),
    );
    final controller = await _open(tester, files);
    expect(controller.board!.mistakes.map((m) => '$m'), [
      'versions/a/one/children/0: No part "wheel".',
      'versions/a/one/children/1: This toggle needs "value".',
      'versions/a/one/children/3/action: "type" is missing.',
      'versions/a/one/go/on: There is no screen "nowhere".',
    ]);
    expect(find.text('Still here'), findsOneWidget);

    files.change('{\n"v": 1,\n oops');
    await tester.pumpAndSettle();
    expect(find.textContaining('Not valid JSON in line 3'), findsOneWidget);

    files.change('{"v": 1, "title": "Fine", "screens": [], "versions": []}');
    await tester.pumpAndSettle();
    expect(_key('mistakes'), findsNothing);
  });

  testWidgets('boxes show their pictures, in a card and in columns', (
    tester,
  ) async {
    Map<String, Object> box(String label, String picture) => {
      'type': 'box',
      'label': label,
      'picture': picture,
      'shape': 'round',
    };
    final files = _Files(
      jsonEncode({
        'v': 1,
        'title': 'Pictures',
        'screens': [
          {'id': 'one', 'title': 'One'},
        ],
        'versions': [
          {
            'id': 'a',
            'name': 'A',
            'screens': {
              'one': {
                'children': [
                  {
                    'type': 'columns',
                    'children': [
                      {
                        'children': [
                          {
                            'type': 'card',
                            'title': 'Card',
                            'children': [box('Found', 'coast.png')],
                          },
                        ],
                      },
                      {
                        'children': [
                          box('Gone', 'gone.png'),
                          box('Wrong', '../coast.png'),
                        ],
                      },
                    ],
                  },
                ],
              },
            },
          },
        ],
      }),
    );
    final controller = await _open(tester, files);
    const place = 'versions/a/one/children/0/children/1/children';
    expect(controller.board!.mistakes.map((m) => '$m'), [
      '$place/1: A picture is a PNG, JPEG or WebP file in the board\'s folder, '
          'not "../coast.png".',
      '$place/0: There is no picture "gone.png" in the folder.',
    ]);
    expect(controller.board!.missing.map((m) => m.label), [
      'Found',
      'Gone',
      'Wrong',
    ]);
    Rect of(String label) => tester.getRect(
      find.byWidgetPredicate((w) => w is MissingBox && w.label == label),
    );
    // A picture in place of the dashed box, which stays for the others.
    expect(find.byType(RawImage), findsOneWidget);
    for (final (label, dashed) in [('Found', 0), ('Gone', 1), ('Wrong', 1)]) {
      expect(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is MissingBox && w.label == label,
          ),
          matching: find.text(label),
        ),
        findsNWidgets(dashed),
      );
    }
    expect(of('Gone').top, greaterThan(of('Found').bottom));
    controller.device = Device.desktop;
    await tester.pumpAndSettle();
    expect(of('Gone').left, greaterThan(of('Found').right));
    expect(of('Gone').top, lessThan(of('Found').bottom));
  });

  testWidgets('go and back move between screens, and what is set stays', (
    tester,
  ) async {
    final controller = await _open(tester, _Files(sample));
    controller.device = Device.desktop;
    await tester.pumpAndSettle();
    await tester.tap(_key('list/notes'));
    await tester.pumpAndSettle();
    await tester.tap(_key('nav-settings'));
    await tester.pumpAndSettle();
    expect(controller.screen, 'settings');
    await tester.tap(_key('large-text'));
    await tester.pumpAndSettle();
    await tester.tap(_key('nav-notes'));
    await tester.pumpAndSettle();
    await tester.tap(_key('open-trip'));
    await tester.pumpAndSettle();
    expect(controller.screen, 'note');
    await tester.tap(_key('screen-back'));
    await tester.pumpAndSettle();
    expect(controller.screen, 'notes');
    await tester.tap(_key('nav-settings'));
    await tester.pumpAndSettle();
    expect(tester.widget<Toggle>(_key('large-text')).value, isTrue);
  });

  testWidgets('a comment stands on its part and survives a reload', (
    tester,
  ) async {
    final files = _Files(sample);
    await _open(tester, files);
    await tester.tap(_key('comment'));
    await tester.pumpAndSettle();
    final toggle = find.descendant(
      of: _key('list/settings'),
      matching: _key('sync'),
    );
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(toggle));
    await tester.pumpAndSettle();
    await tester.enterText(_key('comment-text'), 'Say when it is off');
    await tester.pump();
    await tester.tap(_key('comment-save'));
    await tester.pumpAndSettle();

    final controller = await _open(tester, files);
    final comment = controller.comments.single;
    expect(
      (comment.version, comment.screen, comment.part, comment.text),
      ('list', 'settings', 'sync', 'Say when it is off'),
    );
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    final mark = tester.getRect(_key('mark-1'));
    expect(mark.overlaps(tester.getRect(toggle)), isTrue);

    await tester.tap(_key('mark-1'));
    await tester.pumpAndSettle();
    await tester.tap(_key('resolve-1'));
    await tester.pumpAndSettle();
    expect(controller.comments.single.resolved, isTrue);
    controller.deleteComment(controller.comments.single);
    await tester.pumpAndSettle();
    expect(_key('mark-1'), findsNothing);
    expect(files.comments, isNot(contains('Say when')));
  });
}
