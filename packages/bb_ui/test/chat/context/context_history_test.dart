// The History tab finds an episode far down the list, and the episode keeps
// its place while the messages of those above it load.

import 'package:bb_ui/chat.dart';
import 'package:bb_ui/chat/context/context_history.dart';
import 'package:bb_ui/chat_fake.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

const _count = 80;

final _details = ContextDetails(
  chapters: const [
    ContextChapter(id: 'c', ordinal: 1, title: 'Work', firstSeq: 1),
  ],
  episodes: [
    for (var i = 0; i < _count; i++)
      ContextEpisode(
        id: 'e$i',
        ordinal: i + 1,
        title: 'Episode $i',
        firstSeq: i * 10 + 1,
        // Some short, some folded, so the heights differ.
        lastSeq: i * 10 + 1 + i % 4 * 3,
        sourceTokens: 100,
        chapterId: 'c',
      ),
  ],
  summaries: const [],
  events: const [],
);

Future<HistoryPage> _slow(int first, int last) => Future.delayed(
  const Duration(milliseconds: 120),
  () => HistoryPage(
    firstSeq: first,
    lastSeq: last,
    messages: [
      for (var s = first; s <= last; s++)
        HistoryMessage(seq: s, role: HistoryRole.agent, preview: 'message $s'),
    ],
  ),
);

void main() {
  testWidgets('a jump lands on the episode and it stays there', (tester) async {
    Future<void> show(int episode, int token) => pumpKit(
      tester,
      ContextHistory(
        view: quotaContextView(),
        details: _details,
        loadHistory: _slow,
        flashId: null,
        flashToken: 0,
        targetId: 'ep:e$episode',
        targetToken: token,
        onGoSummary: (_) {},
      ),
      size: const Size(420, 800),
    );
    Rect title(int i) =>
        tester.getRect(find.textContaining('Episode $i', findRichText: true));

    for (final (token, episode) in [60, 3, 41].indexed) {
      await show(episode, token);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      final landed = title(episode).top;
      expect(landed, inInclusiveRange(40, 160), reason: '$episode');
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(title(episode).top, closeTo(landed, 1), reason: '$episode');
    }

    // The last one has nothing below it to fill the view: it ends the list.
    await show(_count - 1, 9);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    final end = title(_count - 1).top;
    expect(end, inInclusiveRange(40, 800));
    // It cannot be scrolled further, and the reader can scroll away.
    await tester.drag(find.byType(AnchoredList), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(title(_count - 1).top, closeTo(end, 1));
    await tester.drag(find.byType(AnchoredList), const Offset(0, 150));
    await tester.pumpAndSettle();
    expect(title(_count - 1).top, greaterThan(end + 100));
    // The rows that came into view finish loading.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
  });
}
