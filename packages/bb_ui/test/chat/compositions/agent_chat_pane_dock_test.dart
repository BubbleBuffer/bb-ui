// The cards above the composer share its height: a small one leaves what it
// does not need to the others, so that every action shows, and a body with
// more says so.

import 'package:bb_ui/bb_ui.dart' show Pressable;
import 'package:bb_ui/chat.dart';
import 'package:bb_ui/chat_fake.dart';
import 'package:bb_ui/chat/shared/fading_scroll_view.dart';
import 'package:bb_ui/layout/fair_column.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compositions_harness.dart';

void main() {
  // A phone, a small phone, and each with larger text.
  const phones = [
    (size: Size(390, 800), text: 1.0),
    (size: Size(360, 640), text: 1.0),
    (size: Size(390, 800), text: 1.3),
    (size: Size(360, 640), text: 1.3),
  ];
  for (final phone in phones) {
    testWidgets('every action is in reach on a phone, '
        '${phone.size.width}x${phone.size.height} text ${phone.text}', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = phone.text;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final s = await playedBackend(tester);
      s.backend.emit(quotaChatId, {
        'kind': 'question.asked',
        'question': {
          'id': 'phone',
          'items': [
            {
              'id': 'age',
              'header': 'Stale figure',
              'text': 'Should a stale quota figure show its age?',
              'kind': 'pickOne',
              'options': [
                {
                  'label': 'Only on hover',
                  'description':
                      'The bar dims; hovering shows the last update.',
                },
                {
                  'label': 'Always',
                  'description': 'A small age label sits next to the figure.',
                },
                {
                  'label': 'Never',
                  'description': 'Dimming alone marks it stale.',
                },
              ],
              'allowOther': true,
            },
          ],
        },
      });
      await pumpApp(
        tester,
        AgentChatPane(
          backend: s.backend,
          chatId: quotaChatId,
          now: s.clock.now(),
        ),
        width: phone.size.width,
        height: phone.size.height,
      );
      expect(tester.takeException(), isNull);
      final pane = tester.getRect(find.byType(AgentChatPane));
      // The whole of the pressable box, not only its words.
      Finder box(String label) => find
          .ancestor(of: find.text(label), matching: find.byType(Pressable))
          .first;
      // The queue is the first thing under the cards.
      double top() => tester.getRect(find.byType(QueuedRow)).top;
      final roomy = phone == phones.first;
      if (roomy) {
        final body = find
            .descendant(
              of: find.byType(QuestionPrompt),
              matching: find.byType(FadingScrollView),
            )
            .first;
        ({double top, double bottom}) fade() =>
            tester.state<FadingScrollViewState>(body).fade;
        // The second option starts above the edge of the body, which says that
        // there is more below, and none above.
        expect(
          tester.getRect(find.text('Always')).top,
          lessThan(tester.getRect(body).bottom),
        );
        expect(fade().top, 0);
        expect(fade().bottom, greaterThan(0));
        final scroll = tester.state<ScrollableState>(
          find.descendant(of: body, matching: find.byType(Scrollable)).first,
        );
        scroll.position.jumpTo(scroll.position.maxScrollExtent);
        await tester.pump();
        await tester.pump();
        expect(fade().top, greaterThan(0));
        expect(fade().bottom, 0);
        scroll.position.jumpTo(0);
        await tester.pump();
      }
      for (final label in [
        'Approve',
        'For session',
        'Deny',
        'Skip',
        'Answer',
      ]) {
        // A small phone scrolls the cards together; a roomy one shows all.
        if (!roomy) {
          await tester.ensureVisible(box(label));
          await tester.pump();
        }
        expect(find.text(label).hitTestable(), findsOneWidget, reason: label);
        final rect = tester.getRect(box(label));
        expect(pane.contains(rect.topLeft), isTrue, reason: label);
        expect(rect.bottom, lessThanOrEqualTo(top()), reason: label);
      }
      await tester.ensureVisible(find.text('Only on hover'));
      await tester.pump();
      await tester.tap(find.text('Only on hover'));
      await tester.pump();
      await tester.ensureVisible(box('Answer'));
      await tester.pump();
      await tester.tap(find.text('Answer'));
      await tester.pump();
      expect(commandNames(s.backend), contains('answerQuestion'));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('cards share the height, and scroll together below the least', (
    tester,
  ) async {
    // What each card wants, and what it gets of 400 with a least of 100.
    const cases = [
      (wants: [50.0, 900.0], gets: [50.0, 350.0]),
      (wants: [900.0, 900.0], gets: [200.0, 200.0]),
      (wants: [50.0, 150.0, 900.0], gets: [50.0, 150.0, 200.0]),
      (
        wants: [900.0, 900.0, 900.0, 900.0, 30.0],
        gets: [100.0, 100.0, 100.0, 100.0, 30.0],
      ),
    ];
    for (final c in cases) {
      await pumpApp(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            height: 400,
            child: FairColumn(
              gap: 0,
              least: 100,
              children: [
                for (final (i, wants) in c.wants.indexed)
                  ConstrainedBox(
                    key: ValueKey(i),
                    constraints: BoxConstraints(maxHeight: wants),
                    child: const SizedBox.expand(),
                  ),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        [
          for (var i = 0; i < c.wants.length; i++)
            tester.getSize(find.byKey(ValueKey(i))).height,
        ],
        c.gets,
        reason: '${c.wants}',
      );
    }
    // The last case is higher than its room: its end is a scroll away.
    final last = find.byKey(const ValueKey(4));
    await tester.ensureVisible(last);
    await tester.pump();
    expect(tester.getRect(last).bottom, lessThanOrEqualTo(400));
  });
}
