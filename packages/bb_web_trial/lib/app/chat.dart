// A chat of the kit's messages: a filter, a menu for whose messages to show,
// the list and the composer. No web code: this is the screen as an app would
// write it.
import 'dart:async';

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat/theme/bb_theme.dart';
import 'package:bb_ui/chat/theme/kit_tokens.dart';
import 'package:bb_ui/chat/transcript/messages.dart';
import 'package:bb_ui/chat_model/items.dart';
import 'package:flutter/widgets.dart';

const title = 'Chat';

// An island: the whole chat is one part of the page that changes.
Widget page() => const Builder(builder: chatIsland);

Widget chatIsland(BuildContext context) => const _Root();

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) => BbThemeScope(
    brightness: MediaQuery.platformBrightnessOf(context),
    density: Density.forPlatform(defaultTargetPlatform),
    child: const _Chat(),
  );
}

enum _Show {
  all('Everyone'),
  mine('My messages'),
  answers('Answers');

  const _Show(this.label);
  final String label;
}

const _answerDelay = Duration(milliseconds: 600);

class _Chat extends StatefulWidget {
  const _Chat();

  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> {
  final _messages = _history(200);
  final _composer = TextEditingController();
  final _filter = TextEditingController();
  final _composerFocus = FocusNode();
  final _filterFocus = FocusNode();
  final _list = AnchoredListController();

  /// One widget for each message, so a message that did not change is not
  /// built again.
  final _rows = <String, Widget>{};
  _Show _show = _Show.all;
  bool _atEnd = true;
  int _sent = 0;

  @override
  void dispose() {
    _composer.dispose();
    _filter.dispose();
    _composerFocus.dispose();
    _filterFocus.dispose();
    _list.dispose();
    super.dispose();
  }

  List<TranscriptItem> get _shown {
    final words = _filter.text.trim().toLowerCase();
    return [
      for (final m in _messages)
        if (switch (_show) {
              _Show.all => true,
              _Show.mine => m is UserMessage,
              _Show.answers => m is AssistantMessage,
            } &&
            (words.isEmpty || _textOf(m).toLowerCase().contains(words)))
          m,
    ];
  }

  void _send() {
    final text = _composer.text.trim();
    if (text.isEmpty) return;
    _composer.clear();
    final number = _sent++;
    setState(() {
      _messages.add(UserMessage(id: 'sent-$number', text: text));
      _atEnd = true;
    });
    _list.jumpToEnd();
    _composerFocus.requestFocus();
    Timer(_answerDelay, () {
      if (!mounted) return;
      setState(
        () => _messages.add(
          AssistantMessage(id: 'answer-$number', markdown: _answerTo(text)),
        ),
      );
    });
  }

  void _remove(String id) => setState(() {
    _messages.removeWhere((m) => m.id == id);
    _rows.remove(id);
  });

  Widget _row(TranscriptItem message) =>
      _rows[message.id] ??= _Row(message: message, onRemove: _remove);

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    return ColoredBox(
      color: context.colors.bgPrimary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.md,
              Space.sm,
              Space.md,
              Space.sm,
            ),
            child: Row(
              children: [
                Text(
                  'Chat',
                  style: ts(context.type.h3, context.colors.textPrimary),
                ),
                const Gap(Space.md),
                Expanded(
                  child: InputBox(
                    child: PlainField(
                      controller: _filter,
                      focusNode: _filterFocus,
                      style: ts(context.type.ui, context.colors.textPrimary),
                      placeholder: 'Filter messages',
                      leading: Ico.search,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ),
                const Gap(Space.sm),
                SelectButton<_Show>(
                  value: _show,
                  options: _Show.values,
                  labelOf: (s) => s.label,
                  title: 'Show',
                  intent: (s) => Run(() => setState(() => _show = s)),
                ),
              ],
            ),
          ),
          Expanded(
            child: AnchoredList(
              controller: _list,
              itemCount: shown.length,
              itemBuilder: (context, i) => _row(shown[i]),
              keyOf: (i) => shown[i].id,
              indexOf: (key) {
                final at = shown.indexWhere((m) => m.id == key);
                return at < 0 ? null : at;
              },
              padding: const EdgeInsets.fromLTRB(
                Space.md,
                Space.sm,
                Space.md,
                0,
              ),
              following: _atEnd,
              onVisibleRangeChanged: (first, last) {
                final atEnd = last >= shown.length - 1;
                if (atEnd != _atEnd) setState(() => _atEnd = atEnd);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Space.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: FieldFrame(
                    minHeight: context.metrics.field.height,
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.sm,
                      vertical: Space.sm,
                    ),
                    child: PlainField(
                      controller: _composer,
                      focusNode: _composerFocus,
                      style: ts(context.type.ui, context.colors.textPrimary),
                      placeholder: 'Message',
                      maxLines: 6,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                ),
                const Gap(Space.sm),
                Button.primary(label: 'Send', intent: Run(_send)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.message, required this.onRemove});
  final TranscriptItem message;
  final void Function(String id) onRemove;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: KitSizes.transcriptRowGap),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: switch (message) {
            final UserMessage m => UserBubble(m),
            final AssistantMessage m => AssistantProse(m),
            _ => const SizedBox.shrink(),
          },
        ),
        const Gap(Space.xs),
        Button.icon(
          Ico.close,
          semanticLabel: 'Remove message',
          intent: Run(() => onRemove(message.id)),
        ),
      ],
    ),
  );
}

String _textOf(TranscriptItem message) => switch (message) {
  final UserMessage m => m.text,
  final AssistantMessage m => m.markdown,
  _ => '',
};

const _asks = [
  'Can you check why the nightly build failed?',
  'Thanks, that works.',
  'Please move the retry logic into its own file and keep the tests green.',
  'What did we decide about the cache?',
  'Looks good. One thing: the dialog closes too early when I press Escape twice in a row, and the focus ends up nowhere.',
  'ok',
  'Summarise the open items before I leave.',
  'The list jumps when a picture above loads. Keep the line I am reading where it is, also while I drag.',
  'Run it again with the larger sample.',
  'Why is the first load slower on the phone than on the desktop?',
];

const _says = [
  'I looked at the log and the failure is in the upload step, not in the build itself.',
  'The change is small: one function moves, and its two callers take the new name.',
  'Done. All tests pass.',
  'The cache is keyed by the file and its size, so an edit that keeps both is not noticed. That is rare, but it can happen after a restore.',
  'I would keep the current behaviour and add a note where it surprises people.',
  'There are two ways to do this, and they differ mostly in where the state lives.',
  'Nothing else depends on it.',
  'The phone parses the script about four times slower, and the page builds every row before it shows the first one.',
  'I changed the spacing to match the rest of the panel.',
  'It only happens when the window is narrower than the menu, which is why it did not show up earlier.',
];

/// The same messages on every build: what a small generator picks.
List<TranscriptItem> _history(int count) {
  var seed = 7;
  int next(int below) {
    seed = (seed * 75 + 74) % 65537;
    return seed % below;
  }

  String sentences(int n) =>
      [for (var i = 0; i < n; i++) _says[next(_says.length)]].join(' ');

  String answer() => switch (next(8)) {
    0 =>
      '${sentences(1)}\n\n- the **first** step is the reader\n- then the `parser`, which needs no change\n- last, the _tests_',
    1 =>
      '## What happened\n\n${sentences(2)}\n\n```\nflutter test --tags parity\nAll tests passed!\n```',
    2 || 3 => '${sentences(3)}\n\n${sentences(2)}',
    4 => sentences(1),
    _ => sentences(2 + next(3)),
  };

  return [
    for (var i = 0; i < count; i++)
      i.isEven
          ? UserMessage(id: 'message-$i', text: _asks[next(_asks.length)])
          : AssistantMessage(id: 'message-$i', markdown: answer()),
  ];
}

String _answerTo(String question) =>
    'You wrote **${question.length} characters**. ${_says[question.length % _says.length]}';
