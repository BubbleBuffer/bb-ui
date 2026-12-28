import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';
import '../catalog_tokens.dart';

String _kindLabel(NoticeKind kind) => switch (kind) {
  NoticeKind.info => 'Information',
  NoticeKind.success => 'Done',
  NoticeKind.attention => 'Check this',
  NoticeKind.danger => 'Failed',
};

final statusSection = CatalogSection('status', 'Status and feedback', [
  CatalogEntry(
    'NoticeBanner',
    (context, _) => Examples([
      for (final kind in NoticeKind.values)
        Example(
          kind.name,
          SizedBox(
            width: Widths.notice,
            child: NoticeBanner(
              kind: kind,
              title: _kindLabel(kind),
              message: 'What happened and what is still true.',
            ),
          ),
        ),
      Example(
        'With actions',
        SizedBox(
          width: Widths.notice,
          child: NoticeBanner(
            kind: NoticeKind.attention,
            title: 'Offline',
            message: 'Changes are kept on this device.',
            actions: [
              Button.quiet(label: 'Retry', intent: pressed),
              Button.quiet(label: 'Details', intent: pressed),
            ],
          ),
        ),
      ),
      Example(
        'Message only',
        const SizedBox(
          width: Widths.notice,
          child: NoticeBanner(message: 'Saved to this device.'),
        ),
      ),
      const Example(
        'Compact',
        SizedBox(
          width: Widths.notice,
          child: DismissScope(
            child: NoticeBanner(
              kind: NoticeKind.attention,
              message: 'Changes are kept on this device.',
              compact: true,
              intent: DismissIntent(),
            ),
          ),
        ),
      ),
      Example(
        'Dismissible',
        Live<int>(
          initial: 0,
          builder: (context, round, put) => KeyedSubtree(
            key: ValueKey(round),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.sm,
              children: [
                const SizedBox(
                  width: Widths.notice,
                  child: DismissScope(
                    child: NoticeBanner(
                      kind: NoticeKind.success,
                      message: 'Copied to the clipboard.',
                      intent: DismissIntent(),
                    ),
                  ),
                ),
                Button.quiet(
                  label: 'Show again',
                  intent: RunIntent(
                    (ctx) => Actions.maybeInvoke(ctx, put(round + 1)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ]),
    also: const ['DismissScope'],
    summary:
        'An inline message that says what happened, what is still true and '
        'the next step. Without a message, title and actions share a wrapping '
        'row.',
  ),
  CatalogEntry(
    'EmptyState',
    (context, _) => Examples([
      Example(
        'Message and action',
        SizedBox(
          width: Widths.notice,
          child: EmptyState(
            icon: Ico.inbox,
            title: 'No notes yet',
            message: 'They sync to your other devices.',
            action: Button.primary(label: 'New', intent: pressed),
          ),
        ),
      ),
      const Example(
        'Title only',
        SizedBox(
          width: Widths.notice,
          child: EmptyState(icon: Ico.search, title: 'No results'),
        ),
      ),
      const Example(
        'Without icon',
        SizedBox(
          width: Widths.notice,
          child: EmptyState(title: 'No results', message: 'Try another word.'),
        ),
      ),
    ]),
    summary:
        'What a list or screen shows when it has nothing yet, with a step to '
        'add something.',
  ),
  CatalogEntry(
    'ToastCard',
    (context, _) => Examples([
      Example(
        'Toast',
        opener<String>('Toast', (ctx) async {
          showToast(
            ctx,
            builder: (c, progress) => ToastCard(
              title: 'Saved',
              message: 'Closes after a few seconds.',
              icon: Ico.circleCheck,
              progress: progress,
              width: Widths.notice,
            ),
          );
          return 'Toast shown';
        }),
      ),
      const Example(
        'Static, with progress',
        ToastCard(
          title: 'Saved',
          message: 'Closes after a few seconds.',
          icon: Ico.circleCheck,
          progress: Sample.toastProgress,
          width: Widths.notice,
        ),
      ),
      const Example(
        'With content',
        ToastCard(
          title: 'Shortcut',
          content: KeyChord(['Ctrl', 'K']),
          width: Widths.notice,
        ),
      ),
      Example(
        'With an action',
        ToastCard(
          title: 'Harbour deleted',
          icon: Ico.trash,
          progress: Sample.toastProgress,
          width: Widths.notice,
          action: Button.secondary(label: 'Undo', intent: pressed),
        ),
      ),
    ]),
    also: const ['showToast', 'showActionToast'],
    summary:
        'A brief card shown over the page to confirm an action, with a line '
        'that counts down.',
  ),
  CatalogEntry(
    'StatusPill',
    (context, _) => Examples([
      for (final kind in StatusKind.values)
        Example(kind.name, StatusPill(_pillLabel(kind), kind: kind)),
      const Example(
        'With icon',
        StatusPill('Hosting', kind: StatusKind.active, icon: Ico.server),
      ),
      Example(
        'In a tone',
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: Space.sm,
          children: [
            for (final tone in Tone.values)
              if (tone != Tone.neutral) StatusPill(tone.name, tone: tone),
          ],
        ),
      ),
    ]),
    summary:
        'A short word in a pill that shows the status of something, repeated '
        'by a mark or icon.',
  ),
  CatalogEntry(
    'ProgressBar',
    (context, _) => Examples([
      const Example(
        'Value',
        SizedBox(
          width: Widths.panel,
          child: ProgressBar(value: Sample.progress, semanticLabel: 'Upload'),
        ),
      ),
      Example(
        'Thick, square, own colours',
        SizedBox(
          width: Widths.panel,
          child: ProgressBar(
            value: Sample.progress,
            semanticLabel: 'Context',
            height: Space.md,
            borderRadius: BorderRadius.circular(Radii.sm),
            color: context.colors.palette.attentionInk,
            trackColor: context.colors.bgHover,
          ),
        ),
      ),
      const Example(
        'Done',
        SizedBox(
          width: Widths.panel,
          child: ProgressBar(value: 1, semanticLabel: 'Upload'),
        ),
      ),
      const Example(
        'Unknown',
        TickerMode(
          enabled: false,
          child: SizedBox(width: Widths.panel, child: ProgressBar()),
        ),
      ),
      Example(
        'Colour',
        SizedBox(
          width: Widths.panel,
          child: ProgressBar(
            value: Sample.progress,
            color: KitInks.of(context.colors).danger,
          ),
        ),
      ),
    ]),
    summary:
        'A thin bar that shows how much of a task is done, or that work is '
        'under way.',
  ),
  CatalogEntry(
    'Spinner',
    (context, _) => Examples([
      for (final size in IconSize.values)
        Example(
          'size ${size.name}',
          TickerMode(enabled: false, child: Spinner(size: size)),
        ),
    ]),
    summary: 'A small rotating arc that shows the app is busy for a moment.',
  ),
]);

String _pillLabel(StatusKind kind) => switch (kind) {
  StatusKind.online => 'Online',
  StatusKind.offline => 'Offline',
  StatusKind.active => 'Hosting',
  StatusKind.attention => '1 request',
  StatusKind.danger => 'Failed',
  StatusKind.positive => 'Done',
  StatusKind.neutral => 'Idle',
};
