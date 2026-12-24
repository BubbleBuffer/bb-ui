// A chat the app feeds with plain calls and handlers, without a protocol.

import 'package:bb_ui/chat.dart';
import 'package:bb_ui/surface.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compositions_harness.dart';

void main() {
  testWidgets('a sent message, its answer and a queued one', (tester) async {
    final sent = <String>[];
    final chat = LocalChat(onSend: (text, _) => sent.add(text));
    await pumpApp(tester, AgentChatPane(backend: chat, chatId: chat.id));
    await tester.enterText(find.byType(EditableText), 'My question');
    await tester.pump();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(sent, ['My question']);
    expect(find.textContaining('My question'), findsOneWidget);
    expect(chat.running, isTrue);

    chat
      ..appendText('Half ')
      ..appendText('and whole');
    await chat.send(chat.id, 'And then?');
    expect(sent, hasLength(1), reason: 'it waits for the run');
    chat.finishRun();
    await tester.pumpAndSettle();
    expect(find.textContaining('Half and whole'), findsOneWidget);
    expect(sent, ['My question', 'And then?']);
    expect(chat.snapshot.queue, isEmpty);
  });

  testWidgets('a subagent and an approval, on screen and answered', (
    tester,
  ) async {
    final log = <Object>[];
    final chat = LocalChat(
      onSend: (_, _) {},
      onApproval: (id, decision) => log.add((id, decision.choice)),
      onChildAnswer: (child, question, text) => log.add((child, text)),
    );
    await pumpApp(tester, AgentChatPane(backend: chat, chatId: chat.id));
    await chat.send(chat.id, 'Go');
    chat
      ..appendText('Let me look.')
      ..spawn('c1', task: 'Read the docs')
      ..childAsks('c1', 'q1', 'Which docs?')
      ..requestApproval(
        Approval(
          id: 'a1',
          tool: 'shell',
          target: 'make docs',
          requestedAt: DateTime.utc(2026),
        ),
      );
    await tester.pumpAndSettle();
    expect(find.textContaining('Read the docs'), findsWidgets);
    expect(find.textContaining('Which docs?'), findsWidgets);
    expect(find.textContaining('make docs'), findsWidgets);

    await chat.decideApproval(chat.id, 'a1', ApprovalDecision.approve);
    await chat.answerChildQuestion(chat.id, 'c1', 'q1', 'All');
    expect(log, [('a1', ApprovalChoice.approve), ('c1', 'All')]);
    expect(chat.snapshot.approvals.single.state, ApprovalState.approved);
    expect(chat.snapshot.children.single.state, WorkState.running);

    chat
      ..finishChild('c1', result: 'Two pages')
      ..appendText('Done.')
      ..finishRun();
    await tester.pumpAndSettle();
    expect(find.byType(ReturnLine), findsOneWidget);
    expect(
      chat.snapshot.items.whereType<ChildResult>().single.result,
      'Two pages',
    );
    // The text after the subagent is a message of its own.
    expect(
      chat.snapshot.items.whereType<AssistantMessage>().map((m) => m.markdown),
      ['Let me look.', 'Done.'],
    );
  });

  testWidgets("a subagent's own chat, opened and stopped", (tester) async {
    final cancelled = <String>[];
    final chat = LocalChat(onSend: (_, _) {}, onCancelChild: cancelled.add);
    await chat.send(chat.id, 'Go');
    final child = chat.spawn('c1', task: 'Read the docs')
      ..startTool('t1', 'read', target: 'intro.md');
    ChildAgent row() => chat.snapshot.children.first;
    expect((row().toolCalls, row().activity), (1, 'read intro.md'));
    expect(chat.child('c1'), same(child));
    expect(child.snapshot.parentId, chat.id);

    await pumpApp(tester, AgentChatPane(backend: child, chatId: child.id));
    await tester.pumpAndSettle();
    expect(find.textContaining('Read the docs'), findsWidgets);
    expect(find.textContaining('intro.md'), findsWidgets);

    await child.cancel(child.id);
    expect(cancelled, ['c1']);
    expect(row().state, WorkState.cancelled);
    expect(child.running, isFalse);
    expect(chat.running, isTrue);

    final second = chat.spawn('c2', task: 'Count the pages');
    chat.finishChild('c2', result: 'Two pages');
    expect(second.running, isFalse);
    expect(
      (second.snapshot.items.last as AssistantMessage).markdown,
      'Two pages',
    );
  });

  test('a refused handler changes nothing', () async {
    final chat = LocalChat(
      onSend: (_, _) => throw const KitInvalid('No.'),
      onApproval: (_, _) => throw const KitInvalid('No.'),
    );
    await expectLater(chat.send(chat.id, 'x'), throwsA(isA<KitInvalid>()));
    expect(chat.snapshot.items, isEmpty);
    expect(chat.running, isFalse);
    chat.requestApproval(
      Approval(id: 'a', tool: 't', requestedAt: DateTime.utc(2026)),
    );
    await expectLater(
      chat.decideApproval(chat.id, 'a', ApprovalDecision.approve),
      throwsA(isA<KitInvalid>()),
    );
    expect(chat.snapshot.approvals.single.isPending, isTrue);
    expect(() => chat.rename(chat.id, 'x'), throwsA(isA<KitUnsupported>()));
  });

  testWidgets('a refused field save holds the button press after it', (
    tester,
  ) async {
    final acts = <String>[];
    final chat = LocalChat(
      items: [
        PanelItem(
          panelId: 'p',
          title: 'Rename',
          surface: Surface.fromJson(const {
            'v': 1,
            'children': [
              {'type': 'field', 'id': 'name', 'value': 'Old'},
              {'type': 'button', 'id': 'go', 'label': 'Go'},
            ],
          }),
        ),
      ],
      onPanel: (_, control, _) {
        acts.add(control);
        if (control == 'name') throw const KitInvalid('Name is taken.');
      },
    );
    await pumpApp(tester, AgentChatPane(backend: chat, chatId: chat.id));
    await tester.enterText(find.byKey(const ValueKey('name')), 'New');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('go')));
    await tester.pumpAndSettle();
    expect(acts, ['name']);
    expect(find.text('Name is taken.'), findsOneWidget);

    // The next press is a fresh one.
    await tester.enterText(find.byKey(const ValueKey('name')), 'Old');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('go')));
    await tester.pumpAndSettle();
    expect(acts.last, 'go');
  });
}
