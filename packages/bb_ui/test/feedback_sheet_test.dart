import 'dart:async';
import 'dart:convert';

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/feedback_sheet.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGA'
  'hKmMIQAAAABJRU5ErkJggg==',
);

Finder _key(String key) => find.byKey(ValueKey(key));

Future<BuildContext> _app(WidgetTester tester, {required bool phone}) async {
  tester.view.physicalSize = phone
      ? const Size(375, 812)
      : const Size(1200, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final nav = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: phone ? Density.touch : Density.pointer,
      child: WidgetsApp(
        color: AppColors.light.bgPrimary,
        navigatorKey: nav,
        onGenerateRoute: (settings) => PageRouteBuilder<void>(
          settings: settings,
          pageBuilder: (_, _, _) => const Text('page'),
        ),
      ),
    ),
  );
  return nav.currentContext!;
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pumpAndSettle();
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

String _shown(WidgetTester tester, String key) => tester
    .widget<RichText>(
      find.descendant(of: _key(key), matching: find.byType(RichText)),
    )
    .text
    .toPlainText();

void main() {
  for (final phone in [true, false]) {
    testWidgets('a failed send keeps everything for another try '
        '(phone: $phone)', (tester) async {
      final context = await _app(tester, phone: phone);
      final messages = <FeedbackMessage>[];
      final done = showFeedbackSheet(
        context,
        details: 'log',
        kinds: ['Bug', 'Idea'],
        onSend: (message) async {
          messages.add(message);
          if (messages.length == 1) throw Exception('offline');
        },
      );
      await tester.pumpAndSettle();
      expect(find.byType(SheetSurface), phone ? findsOneWidget : findsNothing);
      // Neither text nor a screenshot: nothing to send.
      await _tap(tester, 'feedback-send');
      expect(messages, isEmpty);

      await tester.tap(find.text('Idea'));
      await tester.enterText(_key('feedback-text'), 'It froze');
      await tester.pumpAndSettle();
      await _tap(tester, 'feedback-send');
      expect(find.text(FeedbackSheet.defaultFailure), findsOneWidget);
      expect(find.text('It froze'), findsOneWidget);

      await _tap(tester, 'feedback-send');
      expect(await done, isTrue);
      expect(find.byType(FeedbackSheet), findsNothing);
      expect(
        [for (final m in messages) (m.text, m.kind)],
        [('It froze', 1), ('It froze', 1)],
      );
    });
  }

  testWidgets('a removed screenshot is not sent, the shown texts are', (
    tester,
  ) async {
    final context = await _app(tester, phone: false);
    late FeedbackMessage sent;
    var loads = 0;
    final done = showFeedbackSheet(
      context,
      details: 'key [redacted]\nend [redacted]',
      mark: '[redacted]',
      screenshot: _png,
      attachment: FeedbackAttachment(
        label: 'Attach messages',
        title: 'Messages',
        load: () async {
          if (loads++ == 0) throw Exception('gone');
          return 'user  hello';
        },
      ),
      onSend: (message) async => sent = message,
    );
    await tester.pumpAndSettle();
    await _tap(tester, 'feedback-remove-screenshot');
    await tester.enterText(_key('feedback-text'), 'No picture');
    await _tap(tester, 'feedback-details-toggle');
    final details = _shown(tester, 'feedback-details');
    await _tap(tester, 'feedback-attachment');
    expect(_key('feedback-attachment-failure'), findsOneWidget);
    await _tap(tester, 'feedback-attachment');
    await _tap(tester, 'feedback-attachment-text-toggle');
    final attachment = _shown(tester, 'feedback-attachment-text');
    await _tap(tester, 'feedback-send');

    expect(await done, isTrue);
    expect(sent.screenshot, isNull);
    expect(sent.details, 'key [redacted]\nend [redacted]');
    expect(sent.details, details);
    expect(sent.attachment, 'user  hello');
    expect(sent.attachment, attachment);
  });

  testWidgets('closed while it sends, it leaves the page behind alone', (
    tester,
  ) async {
    final context = await _app(tester, phone: true);
    final work = Completer<void>();
    unawaited(
      Navigator.of(context).push(
        PageRouteBuilder<void>(pageBuilder: (_, _, _) => const Text('second')),
      ),
    );
    await tester.pumpAndSettle();
    final done = showFeedbackSheet(
      context,
      details: 'log',
      screenshot: _png,
      onSend: (_) => work.future,
    );
    await tester.pumpAndSettle();
    await tester.tap(_key('feedback-send'));
    await tester.pump();
    await tester.tap(_key('feedback-cancel'));
    await tester.pump();
    work.complete();
    await tester.pumpAndSettle();
    expect(await done, isFalse);
    expect(find.text('second'), findsOneWidget);
  });

  testWidgets('typed text survives the keyboard opening under the panel', (
    tester,
  ) async {
    final context = await _app(tester, phone: false);
    unawaited(showFeedbackSheet(context, details: 'log', onSend: (_) async {}));
    await tester.pumpAndSettle();
    await tester.enterText(_key('feedback-text'), 'It froze');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(find.text('It froze'), findsOneWidget);
  });

  testWidgets("a toast shows from the navigator's context, like the sheet", (
    tester,
  ) async {
    final context = await _app(tester, phone: true);
    final toast = showToast(
      context,
      builder: (_, _) => const ToastCard(title: 'Sent'),
    );
    await tester.pump();
    expect(find.text('Sent'), findsOneWidget);
    toast.dismiss();
    await tester.pump();
  });
}
