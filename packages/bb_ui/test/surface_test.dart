// SurfaceView: JSON round trips, never crashes on broken descriptions, each
// control sends a SurfaceIntent, disabled controls stay disabled, field
// drafts and confirmations behave.

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/surface.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double width = 420,
}) async {
  tester.view.physicalSize = const Size(900, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: WidgetsApp(
        color: AppColors.light.bgPrimary,
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  );
}

Map<Type, Action<Intent>> _recording(List<SurfaceIntent> sent) => {
  SurfaceIntent: IntentAction<SurfaceIntent>(
    (intent, context) => sent.add(intent),
  ),
};

bool _enabled(WidgetTester tester, Finder control) => tester
    .widget<ControlMark>(
      find.descendant(of: control, matching: find.byType(ControlMark)).first,
    )
    .enabled;

bool _enabledOption(WidgetTester tester, Finder option) => tester
    .widget<ControlMark>(
      find.ancestor(of: option, matching: find.byType(ControlMark)).first,
    )
    .enabled;

void main() {
  test('a page stops at 2000 parts, items included', () {
    List<Object?> many(Object? Function(int i) item) => [
      for (var i = 0; i < 5000; i++) item(i),
    ];
    for (final json in <Map<String, Object?>>[
      {
        'type': 'list',
        'items': many((i) => {'id': '$i', 'title': '$i', 'actions': const []}),
      },
      {
        'type': 'facts',
        'items': many((i) => {'label': '$i', 'value': '$i'}),
      },
      {
        'type': 'checklist',
        'items': many((i) => {'id': '$i', 'label': '$i'}),
      },
      {
        'type': 'choice',
        'id': 'c',
        'options': many((i) => {'value': i, 'label': '$i'}),
      },
    ]) {
      final kept = switch (SurfaceNode.fromJson(json)) {
        ListNode(:final items) => items.length,
        FactsNode(:final items) => items.length,
        ChecklistNode(:final items) => items.length,
        ChoiceNode(:final options) => options.length,
        _ => 0,
      };
      expect(kept, 1999, reason: '${json['type']}');
    }
  });

  test('a button is secondary unless told otherwise, in Dart as in JSON', () {
    const made = ButtonNode(id: 'a', label: 'A');
    final read = SurfaceNode.fromJson({
      'type': 'button',
      'id': 'a',
      'label': 'A',
    });
    expect(made.kind, (read as ButtonNode).kind);
  });

  testWidgets('a JSON example with every type round trips and newer v parses', (
    tester,
  ) async {
    final example = <String, Object?>{
      'v': 1,
      'title': 'Notes',
      'children': [
        {
          'type': 'section',
          'title': 'General',
          'action': {
            'type': 'button',
            'id': 'add',
            'label': 'Add',
            'kind': 'secondary',
            'icon': 'plus',
            'value': 'add',
          },
          'children': [
            {
              'type': 'row',
              'label': 'Sync',
              'description': 'Keep notes together.',
              'stacked': true,
              'trailing': {
                'type': 'toggle',
                'id': 'sync',
                'value': true,
                'label': 'Sync',
                'name': 'Sync notes',
                'pending': true,
              },
            },
          ],
        },
        {
          'type': 'row',
          'label': 'Theme',
          'description': 'Light or dark',
          'trailing': {
            'type': 'choice',
            'id': 'theme',
            'value': 'dark',
            'options': [
              {'value': 'light', 'label': 'Light'},
              {'value': 'dark', 'label': 'Dark'},
            ],
            'style': 'segmented',
          },
        },
        {
          'type': 'card',
          'title': 'Details',
          'detail': 'About this note',
          'children': [
            {'type': 'text', 'text': 'Hello', 'tone': 'danger', 'mono': true},
          ],
        },
        {
          'type': 'list',
          'items': [
            {
              'id': 'note-1',
              'title': 'One',
              'detail': 'First',
              'meta': 'Now',
              'icon': 'page',
              'status': {'type': 'status', 'text': 'Ready', 'tone': 'good'},
              'actions': [
                {
                  'type': 'button',
                  'id': 'open-1',
                  'label': 'Open',
                  'kind': 'quiet',
                  'value': 1,
                },
              ],
              'selected': true,
              'tappable': true,
            },
          ],
          'empty': {
            'type': 'empty',
            'title': 'Nothing',
            'message': 'Add one',
            'icon': 'inbox',
            'action': {
              'type': 'button',
              'id': 'new-1',
              'label': 'New',
              'kind': 'primary',
              'value': 'new',
            },
          },
        },
        {
          'type': 'facts',
          'items': [
            {'label': 'Workspace', 'value': 'Notes'},
            {'label': 'ID', 'value': 'acme-1', 'copy': true},
          ],
        },
        {
          'type': 'notice',
          'tone': 'warning',
          'title': 'Check',
          'message': 'Something needs attention',
          'action': {
            'type': 'button',
            'id': 'review',
            'label': 'Review',
            'kind': 'secondary',
            'value': 'review',
          },
        },
        {'type': 'progress', 'value': 0.5, 'label': 'Uploading'},
        {'type': 'progress'},
        {
          'type': 'actions',
          'children': [
            {
              'type': 'button',
              'id': 'delete',
              'label': 'Delete',
              'kind': 'danger',
              'icon': 'trash',
              'value': 'delete',
              'enabled': false,
              'busy': true,
              'confirm': {
                'title': 'Delete?',
                'message': 'Cannot undo.',
                'confirmLabel': 'Delete',
                'danger': true,
              },
            },
          ],
        },
        {
          'type': 'choice',
          'id': 'language',
          'value': 'en',
          'options': [
            {'value': 'en', 'label': 'English'},
            {'value': 'de', 'label': 'German'},
          ],
          'style': 'menu',
          'enabled': false,
        },
        {'type': 'toggle', 'id': 'locked', 'value': false, 'enabled': false},
        {
          'type': 'field',
          'id': 'name',
          'value': 'Notes',
          'placeholder': 'Name',
          'mono': true,
          'error': 'Already used',
          'required': 'Name is required',
          'save': 'Store',
          'enabled': false,
        },
        {'type': 'status', 'text': 'Offline', 'tone': 'neutral'},
        {
          'type': 'chart',
          'values': [3, 5, 4, 8],
          'label': 'Builds',
          'value': '8 s',
          'style': 'bars',
        },
        {
          'type': 'table',
          'columns': [
            {'label': 'Run'},
            {'label': 'Duration', 'align': 'end', 'mono': true},
          ],
          'rows': [
            ['build-14', '1m 12s'],
            ['test-91', '48s'],
          ],
        },
        {
          'type': 'checklist',
          'items': [
            {'id': 'lint', 'label': 'Lint'},
            {
              'id': 'docs',
              'label': 'Update docs',
              'detail': 'Two pages',
              'checked': true,
              'enabled': false,
            },
          ],
        },
        {'type': 'future', 'fallback': 'Needs a newer app'},
      ],
    };

    final surface = Surface.fromJson(example);
    expect(surface.toJson(), equals(example));

    final newer = Map<String, Object?>.from(example)..['v'] = 2;
    final parsed = Surface.fromJson(newer);
    expect(parsed.children, isNotEmpty);
    expect(parsed.toJson()['v'], 1);
  });

  testWidgets(
    'chart, table and checklist round trip and malformed ones are unknown',
    (tester) async {
      final valid = <(String, Map<String, Object?>)>[
        (
          'chart line',
          {
            'type': 'chart',
            'values': [1, 2.5, 3],
            'label': 'Builds',
            'value': '3 s',
          },
        ),
        (
          'chart bars',
          {
            'type': 'chart',
            'values': [1.0, 2.5],
            'style': 'bars',
          },
        ),
        ('chart empty', {'type': 'chart', 'values': [], 'label': 'Empty'}),
        (
          'table',
          {
            'type': 'table',
            'columns': [
              {'label': 'Name'},
              {'label': 'Count', 'align': 'end', 'mono': true},
            ],
            'rows': [
              ['One', '1'],
              ['Two', '2'],
            ],
          },
        ),
        (
          'checklist',
          {
            'type': 'checklist',
            'items': [
              {'id': 'a', 'label': 'First'},
              {
                'id': 'b',
                'label': 'Second',
                'detail': 'More',
                'checked': true,
                'enabled': false,
              },
            ],
          },
        ),
      ];
      for (final (name, json) in valid) {
        expect(SurfaceNode.fromJson(json).toJson(), equals(json), reason: name);
      }

      final chart = SurfaceNode.fromJson({
        'type': 'chart',
        'values': [for (var i = 0; i <= 500; i++) i],
      }) as ChartNode;
      expect(chart.values.length, 500);
      expect(chart.values.first, 1);

      final malformed = <(String, Map<String, Object?>)>[
        ('chart without values', {'type': 'chart'}),
        (
          'chart non-number',
          {
            'type': 'chart',
            'values': [1, '2'],
          },
        ),
        (
          'chart non-finite',
          {
            'type': 'chart',
            'values': [1, double.nan],
          },
        ),
        ('table without columns', {'type': 'table', 'rows': []}),
        (
          'table too many columns',
          {
            'type': 'table',
            'columns': [
              for (var i = 0; i < 9; i++) {'label': '$i'},
            ],
            'rows': [],
          },
        ),
        (
          'table bad row width',
          {
            'type': 'table',
            'columns': [
              {'label': 'A'},
            ],
            'rows': [
              ['1', '2'],
            ],
          },
        ),
        (
          'table cell that is a list',
          {
            'type': 'table',
            'columns': [
              {'label': 'A'},
            ],
            'rows': [
              [[]],
            ],
          },
        ),
        (
          'table too many rows',
          {
            'type': 'table',
            'columns': [
              {'label': 'A'},
            ],
            'rows': [
              for (var i = 0; i < 201; i++) ['$i'],
            ],
          },
        ),
        ('checklist without items', {'type': 'checklist'}),
      ];
      for (final (name, json) in malformed) {
        expect(SurfaceNode.fromJson(json), isA<UnknownNode>(), reason: name);
      }

      await _pump(
        tester,
        SurfaceView(
          Surface.fromJson({
            'v': 1,
            'children': [for (final (_, json) in valid) json],
          }),
        ),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('broken descriptions never throw and still draw', (tester) async {
    var deep = <String, Object?>{
      'type': 'text',
      'text': 'deep',
      'tone': 'normal',
    };
    for (var i = 0; i < 50; i++) {
      deep = {
        'type': 'section',
        'title': 'Level $i',
        'children': [deep],
      };
    }
    final broken = <(String, Object?)>[
      (
        'one id used twice',
        {
          'v': 1,
          'children': [
            for (var i = 0; i < 2; i++) ...[
              {'type': 'toggle', 'id': 'same', 'value': true},
              {'type': 'button', 'id': 'same', 'label': 'Go', 'kind': 'quiet'},
              {'type': 'field', 'id': 'same', 'value': 'a'},
            ],
            {
              'type': 'list',
              'items': [
                {'id': 'same', 'title': 'One'},
                {'id': 'same', 'title': 'Two'},
              ],
            },
          ],
        },
      ),
      ('null', null),
      ('string', 'not a surface'),
      ('list', [1, 2, 3]),
      ('wrong children type', {'v': 1, 'children': 'nope'}),
      (
        'missing id',
        {
          'v': 1,
          'children': [
            {'type': 'toggle', 'value': true},
          ],
        },
      ),
      (
        'unknown type',
        {
          'v': 1,
          'children': [
            {'type': 'future', 'fallback': 'Needs a newer app'},
          ],
        },
      ),
      (
        'depth 50',
        {
          'v': 1,
          'children': [deep],
        },
      ),
      (
        'wrong option types',
        {
          'v': 1,
          'children': [
            {
              'type': 'choice',
              'id': 'seg',
              'style': 'segmented',
              'options': 'nope',
            },
            {
              'type': 'choice',
              'id': 'menu',
              'style': 'menu',
              'value': 'a',
              'options': [
                {'value': 'a', 'label': 7},
              ],
            },
          ],
        },
      ),
      (
        'wrong optional field types',
        {
          'v': 1,
          'children': [
            {'type': 'row', 'label': 'Row', 'stacked': 'yes'},
            {
              'type': 'notice',
              'tone': 'warning',
              'title': 'Notice',
              'action': 'not a button',
            },
          ],
        },
      ),
    ];

    for (final (name, json) in broken) {
      await _pump(tester, SurfaceView(Surface.fromJson(json)));
      expect(tester.takeException(), isNull, reason: name);
      expect(find.byType(SurfaceView), findsOneWidget, reason: name);
    }
    expect(
      SurfaceNode.fromJson({'type': 'future', 'fallback': 'Newer'}),
      isA<UnknownNode>(),
    );
    // A button whose question is broken must not run without asking.
    expect(
      SurfaceNode.fromJson({
        'type': 'button',
        'id': 'delete',
        'label': 'Delete',
        'confirm': {'message': 'No title.'},
      }),
      isA<UnknownNode>(),
    );
  });

  testWidgets('a lone button or choice keeps its own width', (tester) async {
    await _pump(
      tester,
      SurfaceView(
        Surface.fromJson({
          'v': 1,
          'children': [
            {
              'type': 'choice',
              'id': 'stale',
              'value': 'dim',
              'options': [
                {'value': 'dim', 'label': 'Dim'},
                {'value': 'hide', 'label': 'Hide'},
              ],
            },
            {'type': 'button', 'id': 'go', 'label': 'Go'},
          ],
        }),
      ),
    );
    for (final control in [
      find.byType(Segmented<Object?>),
      find.byKey(const ValueKey('go')),
    ]) {
      expect(tester.getSize(control).width, lessThan(210));
      expect(tester.getTopLeft(control).dx, 0);
    }
  });

  testWidgets('toggle, segmented, menu, button and list tap send intents', (
    tester,
  ) async {
    final sent = <SurfaceIntent>[];
    final surface = Surface.fromJson({
      'v': 1,
      'children': [
        {
          'type': 'row',
          'label': 'Sync',
          'trailing': {
            'type': 'toggle',
            'id': 'sync',
            'value': false,
            'name': 'Sync',
          },
        },
        {
          'type': 'row',
          'label': 'Theme',
          'trailing': {
            'type': 'choice',
            'id': 'theme',
            'value': 'light',
            'style': 'segmented',
            'options': [
              {'value': 'light', 'label': 'Light'},
              {'value': 'dark', 'label': 'Dark'},
            ],
          },
        },
        {
          'type': 'row',
          'label': 'Language',
          'trailing': {
            'type': 'choice',
            'id': 'lang',
            'value': 'en',
            'style': 'menu',
            'options': [
              {'value': 'en', 'label': 'English'},
              {'value': 'de', 'label': 'German'},
            ],
          },
        },
        {
          'type': 'actions',
          'children': [
            {
              'type': 'button',
              'id': 'go',
              'label': 'Go',
              'kind': 'primary',
              'value': 'go-value',
            },
          ],
        },
        {
          'type': 'list',
          'items': [
            {'id': 'row-1', 'title': 'Row', 'tappable': true, 'actions': []},
          ],
        },
      ],
    });
    await _pump(
      tester,
      Actions(actions: _recording(sent), child: SurfaceView(surface)),
      width: 500,
    );

    await tester.tap(find.byKey(const ValueKey('sync')));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('theme-dark')));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('lang')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('German'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('go')));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('row-1')));
    await tester.pump();

    expect(
      [for (final intent in sent) (intent.id, intent.value)],
      [
        ('sync', true),
        ('theme', 'dark'),
        ('lang', 'de'),
        ('go', 'go-value'),
        ('row-1', null),
      ],
    );
  });

  testWidgets('enabled false sends nothing and draws as disabled', (
    tester,
  ) async {
    final sent = <SurfaceIntent>[];
    final surface = Surface.fromJson({
      'v': 1,
      'children': [
        {'type': 'toggle', 'id': 't', 'value': false, 'enabled': false},
        {
          'type': 'choice',
          'id': 'seg',
          'value': 'a',
          'style': 'segmented',
          'enabled': false,
          'options': [
            {'value': 'a', 'label': 'A'},
            {'value': 'b', 'label': 'B'},
          ],
        },
        {
          'type': 'choice',
          'id': 'menu',
          'value': 'a',
          'style': 'menu',
          'enabled': false,
          'options': [
            {'value': 'a', 'label': 'A'},
            {'value': 'b', 'label': 'B'},
          ],
        },
        {
          'type': 'button',
          'id': 'btn',
          'label': 'Go',
          'kind': 'primary',
          'value': 'go',
          'enabled': false,
        },
        {'type': 'field', 'id': 'field', 'value': 'Text', 'enabled': false},
        {
          'type': 'checklist',
          'items': [
            {'id': 'check', 'label': 'Check', 'enabled': false},
          ],
        },
      ],
    });
    await _pump(
      tester,
      Actions(actions: _recording(sent), child: SurfaceView(surface)),
    );

    expect(_enabled(tester, find.byKey(const ValueKey('t'))), isFalse);
    expect(
      _enabledOption(tester, find.byKey(const ValueKey('seg-b'))),
      isFalse,
    );
    expect(_enabled(tester, find.byKey(const ValueKey('menu'))), isFalse);
    expect(_enabled(tester, find.byKey(const ValueKey('btn'))), isFalse);
    expect(
      tester.widget<PlainField>(find.byKey(const ValueKey('field'))).readOnly,
      isTrue,
    );
    expect(_enabled(tester, find.byKey(const ValueKey('check'))), isFalse);

    await tester.tap(find.byKey(const ValueKey('t')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('seg-b')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('btn')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('check')));
    await tester.pump();
    expect(sent, isEmpty);
  });

  testWidgets('checklist press sends the id and new checked value', (
    tester,
  ) async {
    final sent = <SurfaceIntent>[];
    final surface = Surface.fromJson({
      'v': 1,
      'children': [
        {
          'type': 'checklist',
          'items': [
            {'id': 'lint', 'label': 'Lint'},
            {
              'id': 'docs',
              'label': 'Docs',
              'detail': 'Update pages',
              'checked': true,
            },
          ],
        },
      ],
    });
    await _pump(
      tester,
      Actions(actions: _recording(sent), child: SurfaceView(surface)),
    );

    await tester.tap(find.byKey(const ValueKey('lint')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('docs')));
    await tester.pump();
    expect(
      [for (final intent in sent) (intent.id, intent.value)],
      [('lint', true), ('docs', false)],
    );
  });

  testWidgets('field saves, validates, cancels and keeps a dirty draft', (
    tester,
  ) async {
    final sent = <SurfaceIntent>[];
    final surfaces = ValueNotifier(
      Surface.fromJson({
        'v': 1,
        'children': [
          {
            'type': 'field',
            'id': 'name',
            'value': 'Notes',
            'required': 'Name is required',
          },
        ],
      }),
    );
    addTearDown(surfaces.dispose);
    await _pump(
      tester,
      ValueListenableBuilder<Surface>(
        valueListenable: surfaces,
        builder: (context, surface, _) =>
            Actions(actions: _recording(sent), child: SurfaceView(surface)),
      ),
    );

    TextEditingController? input() =>
        tester.widget<EditableText>(find.byType(EditableText)).controller;

    await tester.enterText(find.byKey(const ValueKey('name')), '  Updated  ');
    await tester.pump();
    expect(find.byKey(const ValueKey('name-save')), findsOneWidget);
    expect(find.byKey(const ValueKey('name-cancel')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('name-save')));
    await tester.pump();
    expect(sent.last.id, 'name');
    expect(sent.last.value, 'Updated');

    await tester.enterText(find.byKey(const ValueKey('name')), 'Entered');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(sent.last.value, 'Entered');

    final beforeRequired = sent.length;
    await tester.enterText(find.byKey(const ValueKey('name')), '');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('name-save')));
    await tester.pump();
    expect(sent.length, beforeRequired);
    final errorKey = find.byKey(const ValueKey('name-error'));
    expect(errorKey, findsOneWidget);
    expect(tester.widget<Text>(errorKey).data, 'Name is required');

    await tester.tap(find.byKey(const ValueKey('name-cancel')));
    await tester.pump();
    expect(errorKey, findsNothing);
    expect(input()!.text, 'Notes');
    expect(find.byKey(const ValueKey('name-save')), findsNothing);
    expect(find.byKey(const ValueKey('name-cancel')), findsNothing);

    surfaces.value = Surface.fromJson({
      'v': 1,
      'children': [
        {'type': 'field', 'id': 'name', 'value': 'Notes', 'error': 'Taken'},
      ],
    });
    await tester.pump();
    expect(errorKey, findsOneWidget);
    expect(tester.widget<Text>(errorKey).data, 'Taken');
    await tester.enterText(find.byKey(const ValueKey('name')), 'Draft');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('name-cancel')));
    await tester.pump();
    expect(errorKey, findsNothing);
    expect(input()!.text, 'Notes');

    surfaces.value = Surface.fromJson({
      'v': 1,
      'children': [
        {
          'type': 'field',
          'id': 'name',
          'value': 'Notes',
          'error': 'Still taken',
        },
      ],
    });
    await tester.pump();
    expect(errorKey, findsOneWidget);
    expect(tester.widget<Text>(errorKey).data, 'Still taken');

    await tester.enterText(find.byKey(const ValueKey('name')), 'My draft');
    await tester.pump();
    surfaces.value = Surface.fromJson({
      'v': 1,
      'children': [
        {'type': 'field', 'id': 'name', 'value': 'Server value'},
      ],
    });
    await tester.pump();
    expect(input()!.text, 'My draft');
    expect(find.byKey(const ValueKey('name-save')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('name-cancel')));
    await tester.pump();
    expect(input()!.text, 'Server value');
    expect(find.byKey(const ValueKey('name-save')), findsNothing);

    surfaces.value = Surface.fromJson({
      'v': 1,
      'children': [
        {'type': 'field', 'id': 'name', 'value': 'Another value'},
      ],
    });
    await tester.pump();
    expect(input()!.text, 'Another value');
  });

  testWidgets('confirm sends nothing on cancel and sends on confirm', (
    tester,
  ) async {
    final sent = <SurfaceIntent>[];
    final surface = Surface.fromJson({
      'v': 1,
      'children': [
        {
          'type': 'actions',
          'children': [
            {
              'type': 'button',
              'id': 'delete',
              'label': 'Delete',
              'kind': 'danger',
              'value': 'delete',
              'confirm': {
                'title': 'Delete these?',
                'message': 'This cannot be undone.',
                'confirmLabel': 'Delete',
                'danger': true,
              },
            },
          ],
        },
      ],
    });
    await _pump(
      tester,
      Actions(actions: _recording(sent), child: SurfaceView(surface)),
    );

    await tester.tap(find.byKey(const ValueKey('delete')));
    await tester.pumpAndSettle();
    expect(find.text('Delete these?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-cancel')));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);

    await tester.tap(find.byKey(const ValueKey('delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-ok')));
    await tester.pumpAndSettle();
    expect(
      [for (final intent in sent) (intent.id, intent.value)],
      [('delete', 'delete')],
    );
  });

  test('an unknown styling word falls back to the plain look', () {
    final cases = <(Map<String, Object?>, Map<String, Object?>)>[
      (
        {'type': 'text', 'text': 'A', 'tone': 'info'},
        {'type': 'text', 'text': 'A'},
      ),
      (
        {'type': 'notice', 'title': 'A', 'tone': 'success'},
        {'type': 'notice', 'title': 'A', 'tone': 'info'},
      ),
      (
        {'type': 'status', 'text': 'A'},
        {'type': 'status', 'text': 'A', 'tone': 'neutral'},
      ),
      (
        {'type': 'button', 'id': 'a', 'label': 'A', 'kind': 'filled'},
        {'type': 'button', 'id': 'a', 'label': 'A', 'kind': 'secondary'},
      ),
      (
        {
          'type': 'chart',
          'values': [1],
          'style': 'bar',
        },
        {
          'type': 'chart',
          'values': [1],
          'style': 'bars',
        },
      ),
      (
        {
          'type': 'table',
          'columns': [
            {'label': 'Day', 'align': 'center'},
            {'label': 'Count', 'align': 'right'},
          ],
          'rows': [
            ['Mon', 120],
          ],
        },
        {
          'type': 'table',
          'columns': [
            {'label': 'Day'},
            {'label': 'Count', 'align': 'end'},
          ],
          'rows': [
            ['Mon', '120'],
          ],
        },
      ),
    ];
    for (final (given, plain) in cases) {
      expect(
        SurfaceNode.fromJson(given).toJson(),
        SurfaceNode.fromJson(plain).toJson(),
        reason: '$given',
      );
      expect(SurfaceNode.fromJson(given), isNot(isA<UnknownNode>()));
    }
  });
}
