// Panel rows in a chat: a control press reaches the backend as an
// actOnPanel command, a field draft survives a panel update, and without the
// panels capability the controls are disabled.

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat.dart';
import 'package:bb_ui/chat_fake.dart';
import 'package:bb_ui/surface.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../compositions/compositions_harness.dart';

Surface _surface({String fieldValue = 'Notes'}) => Surface.fromJson({
  'v': 1,
  'children': [
    {
      'type': 'row',
      'label': 'Keep last figure',
      'trailing': {
        'type': 'toggle',
        'id': 'keep_last',
        'value': true,
        'name': 'Keep last figure',
      },
    },
    {'type': 'field', 'id': 'name', 'value': fieldValue},
    {
      'type': 'actions',
      'children': [
        {'type': 'button', 'id': 'go', 'label': 'Go'},
      ],
    },
  ],
});

PanelItem _panel({String title = 'Quota bar', String fieldValue = 'Notes'}) =>
    PanelItem(
      panelId: 'quota',
      title: title,
      surface: _surface(fieldValue: fieldValue),
      at: DateTime.utc(2026, 1, 2, 3),
    );

bool _enabled(WidgetTester tester, Finder control) => tester
    .widget<ControlMark>(
      find.descendant(of: control, matching: find.byType(ControlMark)).first,
    )
    .enabled;

String _fieldText(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('name')),
        matching: find.byType(EditableText),
        matchRoot: true,
      ),
    )
    .controller
    .text;

void main() {
  testWidgets('a panel control calls the backend and keeps a field draft', (
    tester,
  ) async {
    final backend = ScriptedBackend();
    final chat = await backend.createChat(title: 'Panel chat');
    final chatId = chat.id;
    backend.emit(chatId, {'kind': 'panel.updated', 'panel': _panel().toJson()});
    await pumpApp(
      tester,
      AgentChatPane(backend: backend, chatId: chatId),
      height: 1200,
    );
    await tester.pump();
    expect(find.byType(PanelCard), findsOneWidget);
    expect(find.text('Quota bar'), findsOneWidget);
    expect(_enabled(tester, find.byKey(const ValueKey('keep_last'))), isTrue);

    await tester.tap(find.byKey(const ValueKey('keep_last')));
    await tester.pump();
    expect(lastArgs(backend, 'actOnPanel'), [
      chatId,
      'quota',
      'keep_last',
      false,
    ]);

    await tester.enterText(find.byKey(const ValueKey('name')), '  Edited  ');
    await tester.pump();
    backend.emit(chatId, {
      'kind': 'panel.updated',
      'panel': _panel(fieldValue: 'Server value').toJson(),
    });
    await tester.pump();
    await tester.pump();
    expect(_fieldText(tester), '  Edited  ');
    await tester.tap(find.byKey(const ValueKey('name-save')));
    await tester.pump();
    expect(lastArgs(backend, 'actOnPanel'), [
      chatId,
      'quota',
      'name',
      'Edited',
    ]);

    // A button takes along what was typed and not saved yet.
    await tester.enterText(find.byKey(const ValueKey('name')), 'Typed');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('go')));
    await tester.pump();
    final sent = backend.commands.where((c) => c.name == 'actOnPanel').toList();
    expect(
      [for (final c in sent.skip(sent.length - 2)) c.args.skip(2).toList()],
      [
        ['name', 'Typed'],
        ['go', null],
      ],
    );
  });

  testWidgets('without the panels capability the panel controls are disabled', (
    tester,
  ) async {
    final capabilities = KitCapabilities(
      KitCapability.values.where((c) => c != KitCapability.panels),
    );
    final backend = ScriptedBackend(capabilities: capabilities);
    final chat = await backend.createChat(title: 'Panel chat');
    final chatId = chat.id;
    backend.emit(chatId, {'kind': 'panel.updated', 'panel': _panel().toJson()});
    await pumpApp(
      tester,
      AgentChatPane(backend: backend, chatId: chatId),
      height: 1200,
    );
    await tester.pump();
    expect(find.text('Quota bar'), findsOneWidget);
    expect(_enabled(tester, find.byKey(const ValueKey('keep_last'))), isFalse);
    expect(_enabled(tester, find.byKey(const ValueKey('go'))), isFalse);

    await tester.tap(find.byKey(const ValueKey('keep_last')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('go')));
    await tester.pump();
    expect(
      backend.commands.where((command) => command.name == 'actOnPanel'),
      isEmpty,
    );
  });
}
