// The kit's whole chat, AgentChatPane on a LocalChat, with every kind of row:
// Markdown with a table and code, running and finished tool calls, an edit with
// its diff, a plan, a question, an approval, an error, sub-agents, a long
// history and a streamed answer. No web code: the same file runs in Flutter.
import 'dart:async';

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat.dart';
import 'package:bb_ui/chat/theme/bb_theme.dart';
import 'package:bb_ui/surface.dart';
// Needed in Flutter, whose widgets.dart does not export it.
// ignore: unnecessary_import
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart';

const title = 'Agent chat';

// An island: the whole app is one part of the page that changes.
Widget page() => const Builder(builder: agentChatIsland);

Widget agentChatIsland(BuildContext context) => const AgentChatApp();

class AgentChatApp extends StatelessWidget {
  const AgentChatApp({super.key, this.brightness, this.asking = true});

  /// The device's when null.
  final Brightness? brightness;

  /// Whether an approval and a question wait in the dock.
  final bool asking;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: title,
    color: const Color(0xff808080),
    debugShowCheckedModeBanner: false,
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, animation, secondary) => builder(context),
    ),
    builder: (context, child) => BbThemeScope(
      brightness: brightness ?? MediaQuery.platformBrightnessOf(context),
      density: Density.forPlatform(defaultTargetPlatform),
      child: child!,
    ),
    home: _Home(asking: asking),
  );
}

class _Home extends StatefulWidget {
  const _Home({required this.asking});
  final bool asking;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  late final LocalChat _chat;
  Timer? _stream;

  @override
  void initState() {
    super.initState();
    _chat = LocalChat(
      title: 'Quota bar flickers on reconnect',
      items: [..._history(2000), ..._showcase()],
      onSend: (text, refs) => _answer(),
      onStop: () {
        _stream?.cancel();
        _chat.finishRun(outcome: RunOutcome.cancelled);
      },
      onApproval: (id, decision) {},
      onAnswer: (id, answers) {},
      onChildAnswer: (child, question, text) {},
      onPanel: (panel, control, value) {},
      onCancelChild: (id) {},
      onCancelJob: (id) {},
    );
    _chat.update(
      (s) => s.copyWith(
        run: RunInfo(id: 'run-1', model: 'sample-model', startedAt: _start),
        plan: const [
          PlanItem(
            id: 'p1',
            text: 'Find where the bar is cleared',
            state: PlanItemState.done,
          ),
          PlanItem(
            id: 'p2',
            text: 'Keep the last figure while reconnecting',
            state: PlanItemState.now,
          ),
          PlanItem(id: 'p3', text: 'Add a test for a dropped connection'),
        ],
        children: [
          ChildAgent(
            id: 'c1',
            task: 'Search the server for reconnect code',
            activity: 'grep reconnect server/',
            toolCalls: 7,
            startedAt: _start,
          ),
          ChildAgent(
            id: 'c2',
            task: 'Read the quota widget tests',
            state: WorkState.done,
            toolCalls: 4,
            startedAt: _start,
            endedAt: _start,
            result: 'No test covers a dropped connection.',
          ),
        ],
        jobs: [
          BackgroundJob(id: 'j1', command: 'npm run dev', startedAt: _start),
        ],
        usage: const Usage(contextTokens: 61000, contextLimit: 200000),
        approvals: [
          if (widget.asking)
            Approval(
              id: 'a1',
              tool: 'bash',
              kind: ToolKind.exec,
              target: 'npm run migrate',
              summary: 'Run the migration against the local database',
              requestedAt: _start,
            ),
        ],
        questions: [
          if (widget.asking)
            Question(
              id: 'q1',
              requestedAt: _start,
              items: [
                QuestionItem(
                  id: 'age',
                  header: 'Stale figure',
                  text: 'Should a stale figure show its age?',
                  options: const [
                    QuestionOption(
                      label: 'Only on hover',
                      description: 'The bar dims.',
                    ),
                    QuestionOption(label: 'Always'),
                  ],
                  allowOther: true,
                ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _stream?.cancel();
    super.dispose();
  }

  void _answer() {
    final words = _long.split(' ');
    var at = 0;
    _stream?.cancel();
    _stream = Timer.periodic(const Duration(milliseconds: 40), (timer) {
      if (at >= words.length) {
        timer.cancel();
        _chat.finishRun();
        return;
      }
      _chat.appendText('${words[at++]} ');
    });
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: BbTheme.of(context).surface,
    child: AgentChatPane(
      backend: _chat,
      chatId: _chat.id,
      now: _start.add(const Duration(minutes: 12)),
      mentions: const StaticMentionSource([
        KitRef(kind: 'file', id: 'bar', label: 'web/src/quota/bar.ts'),
        KitRef(kind: 'file', id: 'store', label: 'web/src/quota/store.ts'),
        KitRef(kind: 'page', id: 'design', label: 'Quota design note'),
      ]),
      transcriptActions: TranscriptActions(
        openEveryEdit: true,
        onReviewDiff: (edit) {},
        onOpenFile: (path) {},
        onOpenChild: (id) {},
        onLinkTap: (link) {},
      ),
    ),
  );
}

final _start = DateTime.utc(2026, 1, 5, 9);

const _words = ['harbour', 'lantern', 'tide', 'copper', 'meadow', 'signal'];

String _text(int id) => [
  for (var i = 0; i <= (id * 37) % 29; i++)
    _words[(id + i * 5) % _words.length],
].join(' ');

List<TranscriptItem> _history(int count) => [
  for (var i = 0; i < count; i++)
    switch (i % 4) {
      0 => UserMessage(id: 'h$i', text: '${i + 1}. ${_text(i)}?', at: _start),
      1 => ActivityGroup(
        id: 'h$i',
        at: _start,
        rows: [
          ToolRow(
            id: 'h$i-t',
            name: 'read',
            kind: ToolKind.read,
            target: 'lib/${_words[i % 6]}.dart',
            state: WorkState.done,
          ),
        ],
      ),
      _ => AssistantMessage(id: 'h$i', markdown: _text(i), at: _start),
    },
];

const _markdown = '''
## What I found

The bar is cleared in `QuotaBar.reset`, which runs on **every** reconnect.
See the [design note](https://example.com/quota) for the intent.

| Place | Clears the figure | Runs on |
|:------|:-----------------:|--------:|
| `reset` | yes | every reconnect |
| `dim` | no | a slow link |

```dart
void reset() {
  // keep the last figure while we reconnect
  _stale = true;
}
```

- Keep the figure
- Dim it after *five* seconds

> A figure that is old is better than none.
''';

const _long =
    'The figure now stays while the connection is down. I changed `reset` so '
    'it only marks the value as stale, and the bar dims until the next update '
    'arrives. The test drops the connection and checks that the old number is '
    'still there.';

final _diff = FileDiff(
  path: 'web/src/quota/bar.ts',
  hunks: [
    DiffHunk(
      oldStart: 41,
      newStart: 41,
      lines: const [
        DiffLine(DiffOp.ctx, 'function reset(bar: Bar) {'),
        DiffLine(DiffOp.del, '  bar.value = null;'),
        DiffLine(DiffOp.add, '  bar.stale = true;'),
        DiffLine(DiffOp.add, '  bar.dim(5000);'),
        DiffLine(DiffOp.ctx, '}'),
      ],
    ),
  ],
);

List<TranscriptItem> _showcase() => [
  UserMessage(
    id: 'u1',
    text: 'Make the quota bar keep its last figure while we reconnect.',
    at: _start,
  ),
  const SystemLine(id: 's1', text: 'Switched to sample-model'),
  ActivityGroup(
    id: 'g1',
    at: _start,
    rows: const [
      ThinkingRow(
        id: 'th',
        text: 'The bar is probably cleared on reconnect.',
        durationMs: 4200,
      ),
      ToolRow(
        id: 't1',
        name: 'grep',
        kind: ToolKind.search,
        target: 'reset(',
        state: WorkState.done,
        meta: '3 matches',
        output: ToolOutput(text: 'bar.ts:41\nbar.ts:88\nstore.ts:12'),
      ),
      ToolRow(
        id: 't2',
        name: 'bash',
        kind: ToolKind.exec,
        target: 'npm test quota',
        state: WorkState.failed,
        exitCode: 1,
        output: ToolOutput(text: 'FAIL quota.test.ts\n  expected 42, got null'),
      ),
      SpawnRow(id: 'sp', childId: 'c2', task: 'Read the quota widget tests'),
    ],
  ),
  const AssistantMessage(id: 'm1', markdown: _markdown),
  FileEdit(id: 'e1', diff: _diff, callId: 't3'),
  const ChildResult(
    id: 'cr',
    childId: 'c2',
    task: 'Read the quota widget tests',
    result: 'No test covers a dropped connection.',
  ),
  ChildQuestionItem(
    id: 'cq',
    task: 'Search the server for reconnect code',
    question: ChildQuestion(
      id: 'cq1',
      childId: 'c1',
      text: 'Should I also look at the mobile client?',
      options: const ['Yes', 'No'],
      askedAt: _start,
    ),
  ),
  const CompactionItem(
    id: 'cp',
    episodesSummarized: 12,
    tokensBefore: 150000,
    tokensAfter: 40000,
  ),
  PanelItem(
    panelId: 'deploy',
    title: 'Deploy',
    surface: const Surface(
      children: [RowNode(label: 'Preview', description: 'Not deployed yet')],
    ),
  ),
  const NoticeLine(
    id: 'n1',
    text: 'The model returned an error. Trying again.',
    tone: NoticeTone.danger,
  ),
  const InterruptedItem(id: 'ir', reason: 'Stopped by you'),
  UserMessage(id: 'u2', text: 'Go on, and say what changed.', at: _start),
  ActivityGroup(
    id: 'g2',
    at: _start,
    rows: [
      ToolRow(
        id: 't4',
        name: 'bash',
        kind: ToolKind.exec,
        target: 'npm run build',
        startedAt: _start,
        output: const ToolOutput(text: 'compiling 14 files'),
      ),
    ],
  ),
  const AssistantMessage(id: 'm2', markdown: _long, streaming: true),
];
