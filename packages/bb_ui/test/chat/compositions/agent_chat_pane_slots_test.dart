// AgentChatPane slots: the header can be turned off or replaced, the
// transcript can be drawn by the host, the metrics move the dock, and a
// controller the host owns survives the pane.

import 'package:bb_ui/chat.dart';
import 'package:bb_ui/chat_fake.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compositions_harness.dart';

Widget _pane(
  ScriptedBackend backend,
  ManualClock clock, {
  bool showHeader = true,
  Widget Function(BuildContext, ChatSnapshot)? headerBuilder,
  Widget Function(BuildContext, ChatSnapshot, PaneTranscriptSlot)?
  transcriptBuilder,
  PaneMetrics metrics = const PaneMetrics(),
  TranscriptController? controller,
}) => AgentChatPane(
  backend: backend,
  chatId: quotaChatId,
  now: clock.now(),
  showHeader: showHeader,
  headerBuilder: headerBuilder,
  transcriptBuilder: transcriptBuilder,
  metrics: metrics,
  transcriptController: controller,
);

void main() {
  testWidgets('the header is drawn by default and can be turned off', (
    tester,
  ) async {
    final s = await playedBackend(tester);
    await pumpApp(tester, _pane(s.backend, s.clock));
    expect(find.byType(ChatHeader), findsOneWidget);

    await pumpApp(tester, _pane(s.backend, s.clock, showHeader: false));
    expect(find.byType(ChatHeader), findsNothing);
  });

  testWidgets('headerBuilder replaces the header and gets the snapshot', (
    tester,
  ) async {
    final s = await playedBackend(tester);
    await pumpApp(
      tester,
      _pane(
        s.backend,
        s.clock,
        headerBuilder: (context, snap) =>
            Text('host header ${snap.title}', textDirection: TextDirection.ltr),
      ),
    );
    expect(find.textContaining('host header'), findsOneWidget);
    expect(find.byType(ChatHeader), findsNothing);
  });

  testWidgets('transcriptBuilder replaces the list and gets the wiring', (
    tester,
  ) async {
    final s = await playedBackend(tester);
    PaneTranscriptSlot? seen;
    await pumpApp(
      tester,
      _pane(
        s.backend,
        s.clock,
        transcriptBuilder: (context, snap, slot) {
          seen = slot;
          return const Text(
            'host transcript',
            textDirection: TextDirection.ltr,
          );
        },
      ),
    );
    expect(find.text('host transcript'), findsOneWidget);
    expect(find.byType(TranscriptList), findsNothing);
    expect(seen!.contentWidth, 720);
    expect(seen!.layout, TurnLayout.chronological);
    // The dock stays the pane's.
    expect(find.byType(AgentComposer), findsOneWidget);
  });

  testWidgets('metrics reach the list and the dock', (tester) async {
    final s = await playedBackend(tester);
    await pumpApp(
      tester,
      _pane(
        s.backend,
        s.clock,
        metrics: const PaneMetrics(
          gutter: 12,
          rowGap: 20,
          dockGutter: 32,
          dockPadding: EdgeInsets.zero,
        ),
      ),
    );
    final list = tester.widget<TranscriptList>(find.byType(TranscriptList));
    expect(list.gutter, 12);
    expect(list.rowGap, 20);
    final dock = tester.getSize(find.byType(AgentComposer));
    expect(dock.width, lessThanOrEqualTo(720));
  });

  testWidgets('a host-owned controller is not disposed with the pane', (
    tester,
  ) async {
    final s = await playedBackend(tester);
    final controller = TranscriptController();
    await pumpApp(tester, _pane(s.backend, s.clock, controller: controller));
    await tester.pumpWidget(const SizedBox());
    // Still usable: adding a listener would throw if it were disposed.
    controller.addListener(() {});
    controller.dispose();
  });

  testWidgets('awaiting shows from the message to the first words', (
    tester,
  ) async {
    final s = await playedBackend(tester);
    await pumpApp(
      tester,
      AgentChatPane(
        backend: s.backend,
        chatId: 'idle',
        now: s.clock.now(),
        transcriptActions: TranscriptActions(
          awaiting: (_) => const Text('on its way'),
        ),
      ),
    );
    Future<bool> after(Map<String, Object?> event) async {
      s.backend.emit('idle', event);
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
      return find.text('on its way').evaluate().isNotEmpty;
    }

    Map<String, Object?> user(String id) => {
      'kind': 'message.user',
      'itemId': id,
      'text': 'Hello',
    };
    Map<String, Object?> words(String id) => {
      'kind': 'message.delta',
      'itemId': id,
      'offset': 0,
      'text': 'Hi',
    };

    expect(await after(user('u1')), isFalse);
    expect(await after({'kind': 'run.started', 'runId': 'r1'}), isTrue);
    expect(await after({'kind': 'thinking.started', 'rowId': 't1'}), isTrue);
    expect(await after(words('a1')), isFalse);
    // A message during the run waits for an answer of its own.
    expect(await after(user('u2')), isTrue);
    expect(await after({'kind': 'run.finished', 'runId': 'r1'}), isFalse);
  });
}
