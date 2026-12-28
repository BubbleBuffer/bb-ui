// The kit's frames, dragged from 1600 px wide to 320 and back and through low
// windows: nothing overflows, and nothing the user did gets lost. The rules
// are in docs/layout.md.

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat.dart';
import 'package:bb_ui/chat/context/context_now.dart';
import 'package:bb_ui/chat_fake.dart';
import 'package:bb_ui_testing/bb_ui_testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compositions/compositions_harness.dart' show playedBackend;
import 'providers/provider_samples.dart';
import 'workspace/sample_layout.dart';

const _start = Size(1600, 900);

Future<void> _pump(
  WidgetTester t,
  Widget page, {
  Density density = Density.pointer,
}) async {
  t.view.physicalSize = _start;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    BbThemeScope(
      brightness: Brightness.light,
      density: density,
      child: WidgetsApp(
        color: AppColors.light.bgPrimary,
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: page,
      ),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// A field over a long list, both with a state of their own.
class _Part extends StatelessWidget {
  const _Part(this.name);
  final String name;

  /// Writes in the field, which takes the focus, and scrolls the list.
  Future<void> use(WidgetTester t) async {
    await t.enterText(
      find.descendant(of: _me, matching: find.byType(EditableText)),
      name,
    );
    _list(t).jumpTo(200);
    await t.pump();
  }

  Finder get _me => find.byKey(ValueKey('part $name'), skipOffstage: false);

  ScrollPosition _list(WidgetTester t) => t
      .state<ScrollableState>(
        find
            .descendant(
              of: find.descendant(
                of: _me,
                matching: find.byType(ListView, skipOffstage: false),
                skipOffstage: false,
              ),
              matching: find.byType(Scrollable, skipOffstage: false),
              skipOffstage: false,
            )
            .first,
      )
      .position;

  Map<String, Object? Function()> kept(WidgetTester t) => {
    'the text of $name': () => t
        .widget<EditableText>(
          find.descendant(
            of: _me,
            matching: find.byType(EditableText, skipOffstage: false),
            skipOffstage: false,
          ),
        )
        .controller
        .text,
    'the scroll position of $name': () => _list(t).pixels,
  };

  @override
  Widget build(BuildContext context) => Column(
    key: ValueKey('part $name'),
    children: [
      Field(label: name),
      Expanded(
        child: ListView(
          children: [
            for (var i = 0; i < 60; i++)
              SizedBox(height: 40, child: Text('$name $i')),
          ],
        ),
      ),
    ],
  );
}

class _Frame extends StatefulWidget {
  const _Frame();

  @override
  State<_Frame> createState() => _FrameState();
}

class _FrameState extends State<_Frame> {
  String place = 'home';

  @override
  Widget build(BuildContext context) => AppFrame<String>(
    value: place,
    intent: (value) => Run(() => setState(() => place = value)),
    leading: const Text('Mark'),
    trailing: const Text('End'),
    destinations: const [
      Destination(value: 'home', label: 'Home', icon: Ico.home),
      Destination(value: 'library', label: 'Library', icon: Ico.library),
      Destination(value: 'activity', label: 'Activity', icon: Ico.activity),
      Destination(value: 'settings', label: 'Settings', icon: Ico.settings),
    ],
    child: const _Part('Page'),
  );
}

void main() {
  const page = _Part('Page'), side = _Part('Side');

  for (final density in [Density.pointer, Density.touch]) {
    testWidgets('AppFrame, $density', (t) async {
      await _pump(t, const _Frame(), density: density);
      await page.use(t);
      await expectSurvivesResize(
        t,
        keeps: page.kept(t),
        reachable: {
          'the field': find.byType(EditableText),
          'Settings': find.text('Settings'),
        },
        arrangement: () => find.text('Mark').evaluate().isNotEmpty,
      );
    });
  }

  testWidgets('RailLayout', (t) async {
    final rail = RailController();
    addTearDown(rail.dispose);
    await _pump(t, RailLayout(controller: rail, rail: side, child: page));
    await side.use(t);
    await page.use(t);
    await expectSurvivesResize(
      t,
      keeps: page.kept(t),
      returns: {
        ...side.kept(t),
        'the open rail': () =>
            find.text('Side').hitTestable().evaluate().length,
      },
      reachable: {
        'the field': find.descendant(
          of: find.byKey(const ValueKey('part Page')),
          matching: find.byType(EditableText),
        ),
      },
      arrangement: () => find.text('Side').evaluate().isNotEmpty,
    );
    // What the user closed stays closed.
    rail.hidden = true;
    await t.pumpAndSettle();
    await expectSurvivesResize(
      t,
      keeps: {
        ...page.kept(t),
        'the closed rail': () => find.text('Side').evaluate().length,
      },
    );
  });

  testWidgets('AgentWorkspace', (t) async {
    final layout = WorkspaceController(sampleLayout());
    addTearDown(layout.dispose);
    await _pump(
      t,
      AgentWorkspace(
        controller: layout,
        kinds: kinds,
        paneBuilder: (_, tab) => _Part(tab.id),
      ),
    );
    const front = _Part('browser'), other = _Part('terminal');
    await other.use(t);
    await front.use(t);
    await expectSurvivesResize(
      t,
      keeps: front.kept(t),
      returns: other.kept(t),
      arrangement: () =>
          find.byKey(const ValueKey('wp-ws-tabs')).evaluate().isNotEmpty,
    );
  });

  for (final open in [false, true]) {
    testWidgets('AgentWorkbench, workspace ${open ? 'open' : 'closed'}', (
      t,
    ) async {
      final s = await playedBackend(t);
      final layout = WorkspaceController(sampleLayout());
      addTearDown(layout.dispose);
      await _pump(
        t,
        AgentWorkbench(
          backend: s.backend,
          initialChatId: 'idle',
          workspaceName: 'Workspace',
          initials: 'BB',
          now: s.clock.now(),
          modelUsage: const [ModelUsage('deepseek-v4.1-flash', 120000)],
          workspaceController: layout,
          workspaceKinds: kinds,
          workspacePaneBuilder: (_, tab) => _Part(tab.id),
          initialWorkspaceShown: open,
        ),
      );
      const pane = _Part('browser');
      if (open) await pane.use(t);
      final composer = find.descendant(
        of: find.byType(AgentComposer, skipOffstage: false),
        matching: find.byType(EditableText, skipOffstage: false),
        skipOffstage: false,
      );
      await t.enterText(composer, 'A long thought');
      await expectSurvivesResize(
        t,
        keeps: {
          'the composer': () =>
              t.widget<EditableText>(composer).controller.text,
          if (open) ...pane.kept(t),
        },
        reachable: {if (!open) 'the composer': composer},
      );
    });
  }

  for (final (chat, id) in [
    ('quota', 'quota-reconnect'),
    ('question', 'stale-label'),
  ]) {
    testWidgets('AgentWorkbench with a waiting $chat', (t) async {
      final s = await playedBackend(t);
      await _pump(
        t,
        AgentWorkbench(
          backend: s.backend,
          initialChatId: id,
          workspaceName: 'Workspace',
          now: s.clock.now(),
          modelUsage: const [ModelUsage('deepseek-v4.1-flash', 120000)],
        ),
      );
      final composer = find.descendant(
        of: find.byType(AgentComposer),
        matching: find.byType(EditableText),
      );
      await t.enterText(composer, 'A long thought');
      final list = find.byType(TranscriptList);
      final state = t.state(list);
      await expectSurvivesResize(
        t,
        keeps: {
          'the composer': () =>
              t.widget<EditableText>(composer).controller.text,
          'the transcript': () => t.state(list) == state,
        },
        reachable: {'the composer': composer},
      );
    });
  }

  testWidgets('ContextPane', (t) async {
    final details = quotaContextDetails();
    await _pump(
      t,
      ContextPane(
        view: quotaContextView(),
        details: details,
        loadSummary: (id) async => details.summary(id)!,
        now: DateTime(2026, 10, 14),
      ),
    );
    final list = find
        .ancestor(
          of: find.byType(ContextNow, skipOffstage: false),
          matching: find.byType(Scrollable, skipOffstage: false),
        )
        .first;
    // Low enough for the list to scroll.
    t.view.physicalSize = const Size(1600, 400);
    await t.pumpAndSettle();
    t.state<ScrollableState>(list).position.jumpTo(40);
    await expectSurvivesResize(
      t,
      height: 400,
      heights: const [],
      keeps: {
        'the scroll position': () =>
            t.state<ScrollableState>(list).position.pixels,
      },
    );
  });

  for (final place in PanelPlace.values) {
    testWidgets('showPanel, ${place.name}', (t) async {
      late BuildContext context;
      await _pump(
        t,
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox.expand();
          },
        ),
      );
      showPanel<void>(
        context,
        title: 'Edit the harbour',
        place: place,
        builder: (_) => Column(
          children: [
            const Field(label: 'Name', autofocus: true),
            for (var i = 0; i < 40; i++)
              SettingsRow(label: 'Setting $i', trailing: const Text('Value')),
          ],
        ),
        footer: (_) => Button.primary(label: 'Save', intent: Run(() {})),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byType(EditableText), 'Harbour');
      await t.pumpAndSettle();
      final list = find
          .ancestor(
            of: find.text('Setting 0', skipOffstage: false),
            matching: find.byType(Scrollable, skipOffstage: false),
          )
          .first;
      t.state<ScrollableState>(list).position.jumpTo(120);
      await t.pump();
      await expectSurvivesResize(
        t,
        keeps: {
          'the name': () => t
              .widget<EditableText>(
                find.byType(EditableText, skipOffstage: false),
              )
              .controller
              .text,
          'the scroll position': () =>
              t.state<ScrollableState>(list).position.pixels,
        },
        reachable: {'Save': find.text('Save')},
      );
    });
  }

  testWidgets('a settings page', (t) async {
    await _pump(
      t,
      ScreenScaffold(
        title: 'Settings of the whole application',
        actions: [Button(label: 'Reset everything', intent: Run(() {}))],
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(Layout.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsHeading(
                'Synchronisation',
                primary: true,
                action: Button(label: 'Add', intent: Run(() {})),
              ),
              SettingsRow(
                label: 'Keep a copy on this computer',
                description: 'Files stay readable without a connection.',
                trailing: Toggle(value: true, intent: (_) => Run(() {})),
              ),
              SettingsRow(
                label: 'Appearance',
                trailing: Segmented<int>(
                  value: 0,
                  intent: (_) => Run(() {}),
                  options: const [
                    SegmentOption(value: 0, label: 'Light'),
                    SegmentOption(value: 1, label: 'Dark'),
                    SegmentOption(value: 2, label: 'As the system'),
                  ],
                ),
              ),
              const Field(label: 'Name'),
              ProviderList(
                setup: sampleProviders(reload: true),
                onMakeDefault: (_) {},
              ),
              const PropertySection(
                title: 'Geometry',
                children: [
                  PropertyRow(
                    label: 'Position',
                    secondary: NumberField(label: 'Y', value: 20),
                    child: NumberField(label: 'X', value: 10),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await t.enterText(find.byType(EditableText).first, 'Harbour');
    await expectSurvivesResize(
      t,
      keeps: {
        'the name': () => t
            .widget<EditableText>(find.byType(EditableText).first)
            .controller
            .text,
      },
      reachable: {'Reset': find.text('Reset everything')},
    );
  });
}
