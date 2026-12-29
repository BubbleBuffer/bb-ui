// The device, notice, toast and session components: taps, callbacks, keys and
// timing. Pixels are covered by the gallery's golden tests.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

/// An Intent nobody answers, so a control that runs it draws disabled.
class _Unanswered extends Intent {
  const _Unanswered();
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool dark = true,
  Size size = const Size(900, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    AppTheme(
      colors: dark ? AppColors.darkTheme : AppColors.light,
      density: size.width < SizeClass.mediumWidth
          ? Density.touch
          : Density.pointer,
      child: WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (_) => Align(alignment: Alignment.topLeft, child: child),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('DeviceRow taps as a row and its trailing action on its own', (
    tester,
  ) async {
    var row = 0, action = 0;
    await _pump(
      tester,
      Answer(
        onPing: (ping) => ping.tag == 'row' ? row++ : action++,
        child: SizedBox(
          width: 640,
          child: DeviceRow(
            icon: Ico.monitor,
            title: 'Studio PC',
            status: const StatusPill('Online', kind: StatusKind.online),
            id: 'H4PD-R8TN-B7QK-2M9X',
            meta: const ['Last mode Game'],
            selected: true,
            intent: const Ping('row'),
            trailing: Button.primary(
              label: 'Connect',
              size: ControlSize.lg,
              intent: const Ping('action'),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Studio PC'), findsOneWidget);
    expect(find.text('Online'), findsOneWidget);
    expect(find.text('H4PD-R8TN-B7QK-2M9X'), findsOneWidget);
    expect(find.text('Last mode Game'), findsOneWidget);
    await tester.tap(find.text('Connect'));
    await tester.pump();
    expect((row, action), (0, 1));
    await tester.tap(find.text('Studio PC'));
    await tester.pump();
    expect((row, action), (1, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('an accent framed row and its trailing button are each reached '
      'by name and tap their own', (tester) async {
    final semantics = tester.ensureSemantics();
    final hits = <Object?>[];
    await _pump(
      tester,
      Answer(
        onPing: (ping) => hits.add(ping.tag),
        child: const SizedBox(
          width: 640,
          child: DeviceRow(
            icon: Ico.monitor,
            title: 'Studio PC',
            meta: ['Last mode Game'],
            framed: true,
            accent: true,
            semanticLabel: 'Connect to Studio PC',
            intent: Ping('row'),
            trailing: Button.icon(
              Ico.more,
              semanticLabel: 'Options',
              intent: Ping('more'),
            ),
          ),
        ),
      ),
    );
    final row = find.bySemanticsLabel(RegExp('Connect to Studio PC'));
    expect(row, findsOneWidget);
    await tester.tap(row);
    await tester.tap(find.bySemanticsLabel('Options'));
    expect(hits, ['row', 'more']);
    semantics.dispose();
  });

  testWidgets('buttons: disabled primary and secondary do not fire', (
    tester,
  ) async {
    var taps = 0;
    await _pump(
      tester,
      Answer(
        onPing: (_) => taps++,
        child: const Column(
          children: [
            Button.primary(label: 'Primary', intent: _Unanswered()),
            Button.secondary(
              label: 'Secondary',
              icon: Ico.refresh,
              intent: _Unanswered(),
            ),
            Button.danger(label: 'Remove', intent: Ping()),
            Button.quiet(label: 'Rename', icon: Ico.pencil, intent: Ping()),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Primary'));
    await tester.tap(find.text('Secondary'));
    await tester.pump();
    expect(taps, 0);
    await tester.tap(find.text('Remove'));
    await tester.tap(find.text('Rename'));
    await tester.pump();
    expect(taps, 2);
  });

  testWidgets('NoticeBanner shows title, message and actions and dismisses', (
    tester,
  ) async {
    var dismissed = 0, retried = 0;
    await _pump(
      tester,
      Answer(
        onPing: (ping) => ping.tag == 'retry' ? retried++ : dismissed++,
        child: SizedBox(
          width: 560,
          child: NoticeBanner(
            kind: NoticeKind.danger,
            title: 'The stream did not start',
            message: 'The PC accepted this device, but no video arrived.',
            actions: [
              const Button.secondary(label: 'Try again', intent: Ping('retry')),
            ],
            intent: const Ping('dismiss'),
          ),
        ),
      ),
    );
    expect(find.text('The stream did not start'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.tap(
      find.byWidgetPredicate((w) => w is Button && w.icon == Ico.close),
    );
    await tester.pump();
    expect((retried, dismissed), (1, 1));
  });

  testWidgets('NoticeBanner without a message has no empty text', (
    tester,
  ) async {
    for (final message in const <String?>[null, '']) {
      await _pump(
        tester,
        Answer(
          onPing: (_) {},
          child: SizedBox(
            width: 560,
            child: NoticeBanner(
              kind: NoticeKind.attention,
              title: 'Offline',
              message: message,
              actions: const [
                Button.quiet(label: 'Retry', intent: Ping('retry')),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Offline'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is Text && (widget.data ?? '').isEmpty,
        ),
        findsNothing,
      );
    }
  });

  testWidgets(
    'NoticeBanner without a message wraps actions under a long title',
    (tester) async {
      const longTitle =
          'Changes are kept on this device until you reconnect to the network.';
      await _pump(
        tester,
        MediaQuery.withClampedTextScaling(
          minScaleFactor: 1.3,
          maxScaleFactor: 1.3,
          child: Answer(
            onPing: (_) {},
            child: SizedBox(
              width: 280,
              child: NoticeBanner(
                kind: NoticeKind.attention,
                title: longTitle,
                actions: const [
                  Button.quiet(label: 'Retry', intent: Ping('retry')),
                  Button.quiet(label: 'Details', intent: Ping('details')),
                ],
              ),
            ),
          ),
        ),
        size: const Size(280, 800),
      );
      expect(tester.takeException(), isNull);
      final title = find.text(longTitle);
      expect(title, findsOneWidget);
      final text = tester.widget<Text>(title);
      expect(text.data, longTitle);
      expect(text.maxLines, isNull);
      final titleRect = tester.getRect(title);
      expect(titleRect.width, greaterThan(200));
      expect(
        tester.getRect(find.text('Retry')).top,
        greaterThan(titleRect.bottom),
      );
      expect(
        tester.getRect(find.text('Details')).top,
        greaterThan(titleRect.bottom),
      );
    },
  );

  testWidgets('ConfirmBox takes its own cancel label', (tester) async {
    bool? answer;
    await _pump(
      tester,
      SizedBox(
        width: 320,
        child: ConfirmBox(
          title: 'Forget Studio PC?',
          message: 'This device forgets the PC and its key.',
          confirmLabel: 'Forget',
          cancelLabel: 'Keep',
          danger: true,
          onDone: (v) => answer = v,
        ),
      ),
    );
    expect(find.text('Keep'), findsOneWidget);
    expect(find.text('Cancel'), findsNothing);
    await tester.tap(find.text('Keep'));
    expect(answer, isFalse);
    await tester.tap(find.text('Forget'));
    expect(answer, isTrue);
  });

  testWidgets('showConfirm has a body above the buttons, which scrolls before '
      'they leave the screen', (tester) async {
    tester.view.physicalSize = const Size(600, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: WidgetsApp(
          color: const Color(0xFF000000),
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: Builder(
            builder: (context) => Button(
              label: 'Ask',
              intent: Run.open(
                () => showConfirm(
                  context,
                  title: 'Trust it?',
                  message: 'Compare the code.',
                  body: const SizedBox(height: 900, child: Text('A1 B2')),
                  confirmLabel: 'Trust',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
    final body = tester.getRect(find.text('A1 B2'));
    expect(
      body.top,
      greaterThan(tester.getRect(find.text('Compare the code.')).bottom),
    );
    expect(tester.getRect(find.text('Cancel')).bottom, lessThan(500));
    await tester.tap(find.text('Trust'));
    await tester.pumpAndSettle();
    expect(find.text('A1 B2'), findsNothing);
  });

  testWidgets('ConfirmBox puts its buttons side by side when they fit', (
    tester,
  ) async {
    Future<(Offset, Offset)> corners({
      required double width,
      required bool sideBySide,
    }) async {
      // Overlay entries keep their first child, so start from an empty tree.
      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        SizedBox(
          width: width,
          child: ConfirmBox(
            title: 'Delete page?',
            confirmLabel: 'Delete',
            danger: true,
            sideBySide: sideBySide,
            onDone: (_) {},
          ),
        ),
      );
      return (
        tester.getCenter(find.byKey(const ValueKey('confirm-cancel'))),
        tester.getCenter(find.byKey(const ValueKey('confirm-ok'))),
      );
    }

    var (cancel, ok) = await corners(width: 320, sideBySide: true);
    expect(cancel.dy, ok.dy);
    expect(cancel.dx, lessThan(ok.dx));

    (cancel, ok) = await corners(width: 240, sideBySide: true);
    expect(ok.dy, lessThan(cancel.dy));

    (cancel, ok) = await corners(width: 320, sideBySide: false);
    expect(ok.dy, lessThan(cancel.dy));
  });

  testWidgets('showToast shows a card, counts down and removes itself', (
    tester,
  ) async {
    late BuildContext inner;
    await _pump(
      tester,
      Builder(
        builder: (context) {
          inner = context;
          return const SizedBox.shrink();
        },
      ),
    );
    showToast(
      inner,
      duration: const Duration(seconds: 2),
      builder: (context, progress) => ToastCard(
        title: 'Mouse and keyboard now go to Studio PC',
        icon: Ico.pointerClick,
        content: const KeyChord(['Ctrl', 'Alt', 'Shift', 'Z']),
        progress: progress,
      ),
    );
    await tester.pump();
    expect(find.text('Mouse and keyboard now go to Studio PC'), findsOneWidget);
    expect(find.text('Shift'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Mouse and keyboard now go to Studio PC'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Mouse and keyboard now go to Studio PC'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('showToast can be dismissed early', (tester) async {
    late BuildContext inner;
    await _pump(
      tester,
      Builder(
        builder: (context) {
          inner = context;
          return const SizedBox.shrink();
        },
      ),
    );
    final handle = showToast(
      inner,
      builder: (context, progress) => const ToastCard(title: 'Released'),
    );
    await tester.pump();
    expect(find.text('Released'), findsOneWidget);
    handle.dismiss();
    handle.dismiss();
    await tester.pump();
    expect(find.text('Released'), findsNothing);
  });

  testWidgets('ComparisonNumber groups the digits', (tester) async {
    await _pump(
      tester,
      const SizedBox(
        width: 480,
        child: ComparisonNumber(
          '482913',
          label: 'Number on this device',
          caption: 'Studio PC',
        ),
      ),
    );
    expect(find.text('482  913'), findsOneWidget);
    expect(find.text('Number on this device'), findsOneWidget);
  });

  testWidgets('CopyableText inline copies its text', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _pump(
      tester,
      const CopyableText('H4PD-R8TN-B7QK-2M9X', inline: true),
    );
    await tester.tap(find.byType(CopyButton));
    await tester.pump();
    expect(copied, 'H4PD-R8TN-B7QK-2M9X');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a second copy starts the two seconds again', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (_) async {
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    const almost = Duration(milliseconds: 1500);
    for (final (inline, done) in [
      (true, find.byWidgetPredicate((w) => w is Icon20 && w.icon == Ico.check)),
      (
        false,
        find.byWidgetPredicate((w) => w is Button && w.label == 'Copied'),
      ),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, CopyableText('ab12', inline: inline));
      final button = find.byType(inline ? CopyButton : Button);
      await tester.tap(button);
      await tester.pump();
      await tester.pump(almost);
      await tester.tap(button);
      await tester.pump();
      await tester.pump(almost);
      expect(done, findsOneWidget);
      await tester.pump(almost);
      expect(done, findsNothing);
    }
  });

  testWidgets('DisplayPicker selects by tap, row and number key', (
    tester,
  ) async {
    const displays = [
      DisplayInfo(
        id: 'a',
        label: 'Display 1 · main',
        width: 2560,
        height: 1440,
        detail: '2560 x 1440',
      ),
      DisplayInfo(
        id: 'b',
        label: 'Display 2',
        width: 1920,
        height: 1080,
        x: 2560,
      ),
      DisplayInfo(
        id: 'c',
        label: 'Display 3',
        width: 1080,
        height: 1920,
        x: -1080,
      ),
    ];
    final picked = <String>[];
    await _pump(
      tester,
      Answer(
        onPing: (ping) => picked.add(ping.tag! as String),
        child: DisplayPicker(
          displays: displays,
          selectedId: 'a',
          subtitle: '3 on Studio PC',
          autofocus: true,
          intent: (d) => Ping(d.id),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Showing'), findsOneWidget);
    await tester.tap(find.text('Display 2'));
    await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit9);
    await tester.pump();
    expect(picked, ['b', 'c']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('EdgeTab and EdgeStrip buttons report taps', (tester) async {
    var tab = 0, stats = 0;
    await _pump(
      tester,
      Answer(
        onPing: (ping) => ping.tag == 'tab' ? tab++ : stats++,
        child: const Column(
          children: [
            EdgeTab(label: 'Studio PC', value: '12 ms', intent: Ping('tab')),
            EdgeStrip(
              groups: [
                EdgeStripButton(
                  icon: Ico.activity,
                  label: 'Stats',
                  intent: Ping('stats'),
                ),
                EdgeStripButton(
                  icon: Ico.settings,
                  semanticLabel: 'Settings',
                  intent: _Unanswered(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Studio PC'));
    await tester.tap(find.text('Stats'));
    await tester.pump();
    expect((tab, stats), (1, 1));
    expect(find.byType(EdgeStripButton), findsNWidgets(2));
  });

  testWidgets('a strip button without a label shows its name on a long press', (
    tester,
  ) async {
    await _pump(
      tester,
      const EdgeStrip.docked(
        items: [
          EdgeStripButton(
            icon: Ico.settings,
            semanticLabel: 'Settings',
            intent: Ping('settings'),
          ),
        ],
      ),
    );
    expect(find.text('Settings'), findsNothing);
    await tester.longPress(find.byType(EdgeStripButton));
    await tester.pump(Motion.standard);
    expect(find.text('Settings'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('SectionHeader centers its title beside a taller action', (
    tester,
  ) async {
    const action = Key('action');
    await _pump(
      tester,
      const SectionHeader(
        'Devices',
        trailing: SizedBox(key: action, height: 80),
      ),
    );
    expect(
      tester.getCenter(find.text('Devices')).dy,
      moreOrLessEquals(tester.getCenter(find.byKey(action)).dy, epsilon: 1),
    );
  });

  testWidgets('MetricsPanel has a close button when it gets an intent', (
    tester,
  ) async {
    final hits = <Object?>[];
    const metrics = [Metric('Delay', '12 ms')];
    await _pump(
      tester,
      Answer(
        onPing: (ping) => hits.add(ping.tag),
        child: const Column(
          children: [
            MetricsPanel(title: 'Fixed', metrics: metrics),
            MetricsPanel(
              title: 'Stream',
              metrics: metrics,
              intent: Ping('close'),
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.byType(Button));
    expect(hits, ['close']);
  });

  testWidgets('StatusPill leads with an icon', (tester) async {
    await _pump(
      tester,
      const StatusPill(
        'Missing',
        kind: StatusKind.danger,
        icon: Ico.triangleAlert,
      ),
    );
    expect(find.byType(Icon20), findsOneWidget);
  });

  testWidgets('a quiet StatusPill stays visible on a dark bar', (tester) async {
    await _pump(tester, const StatusPill('Online', kind: StatusKind.online));
    expect(find.byType(Icon20), findsNothing);
    final box = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(StatusPill),
            matching: find.byType(Container),
          )
          .first,
    );
    final fill = (box.decoration! as BoxDecoration).color!;
    expect(fill.a, greaterThan(AppColors.darkTheme.bgHover.a * 1.5));
  });

  testWidgets('a narrow EdgeStrip scrolls so every control stays reachable', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final hits = <Object?>[];
    final labels = ['One', 'Two', 'Three', 'Four', 'Five', 'Six'];
    await _pump(
      tester,
      size: const Size(320, 600),
      Answer(
        onPing: (ping) => hits.add(ping.tag),
        child: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: EdgeStrip(
              groups: [
                for (final l in labels)
                  EdgeStripButton(
                    icon: Ico.activity,
                    label: l,
                    intent: Ping(l),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    final strip = tester.getRect(find.byType(EdgeStrip));
    final last = find.text('Six');
    expect(tester.getRect(last).right, greaterThan(strip.right));
    final right = find.bySemanticsLabel('Scroll controls right');
    for (var i = 0; i < 10 && tester.getRect(last).right > strip.right; i++) {
      await tester.tap(right);
      await tester.pumpAndSettle();
    }
    expect(tester.getRect(last).right, lessThanOrEqualTo(strip.right));
    await tester.tap(last);
    expect(hits, ['Six']);
    // A mouse wheel moves the strip back.
    final before = tester.getRect(last).left;
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(strip.center));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, -120)));
    await tester.pump();
    expect(tester.getRect(last).left, greaterThan(before));
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('a pinned last group stays in view while the rest scrolls', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    // (width, text scale, pinLast, Leave in view at first). A strip with no
    // pinned group scrolls Leave away; one too narrow for the pinned group
    // plus room to scroll falls back to scrolling everything.
    const cases = [
      (390.0, 1.0, true, true),
      (390.0, 2.0, true, true),
      (320.0, 1.0, true, true),
      (390.0, 2.0, false, false),
      (200.0, 2.0, true, false),
    ];
    final hits = <Object?>[];
    for (final (width, scale, pinLast, inView) in cases) {
      hits.clear();
      await tester.pumpWidget(const SizedBox()); // a fresh strip each time
      await _pump(
        tester,
        size: Size(width, 600),
        Answer(
          onPing: (ping) => hits.add(ping.tag),
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: EdgeStrip(
                pinLast: pinLast,
                groups: [
                  for (final l in ['One', 'Two', 'Three', 'Four', 'Five'])
                    EdgeStripButton(
                      icon: Ico.activity,
                      label: l,
                      intent: Ping(l),
                    ),
                  const EdgeStripButton(
                    icon: Ico.logOut,
                    label: 'Leave',
                    intent: Ping('Leave'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      final reason = 'width $width, scale $scale, pinLast $pinLast';
      expect(tester.takeException(), isNull, reason: reason);
      final strip = tester.getRect(find.byType(EdgeStrip));
      final leave = find.text('Leave');
      expect(
        tester.getRect(leave).right <= strip.right,
        inView,
        reason: reason,
      );
      final before = tester.getRect(leave);
      final right = find.bySemanticsLabel('Scroll controls right');
      for (
        var i = 0;
        i < 10 && tester.getRect(leave).right > strip.right;
        i++
      ) {
        await tester.tap(right);
        await tester.pumpAndSettle();
      }
      expect(tester.getRect(leave).right, lessThanOrEqualTo(strip.right));
      if (inView) {
        // Scrolling the rest never moves the pinned group.
        if (right.evaluate().isNotEmpty) {
          await tester.tap(right);
          await tester.pumpAndSettle();
        }
        expect(tester.getRect(leave), before, reason: reason);
      }
      await tester.tap(leave);
      expect(hits, ['Leave'], reason: reason);
    }
    semantics.dispose();
  });

  testWidgets('an EdgeStrip that fits draws no scroll arrows', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      const EdgeStrip(
        groups: [
          EdgeStripButton(icon: Ico.activity, label: 'Stats', intent: Ping()),
        ],
      ),
    );
    await tester.pump();
    expect(find.bySemanticsLabel('Scroll controls right'), findsNothing);
    expect(find.bySemanticsLabel('Scroll controls left'), findsNothing);
    semantics.dispose();
  });
}
