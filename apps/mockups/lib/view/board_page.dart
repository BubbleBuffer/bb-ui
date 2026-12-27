// The page: a bar with the switches, then the board or the open version, and
// the list of comments beside it.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../board/board.dart';
import '../board/board_controller.dart';
import '../mockup_tokens.dart';
import 'comment_editor.dart';
import 'screen_frame.dart';

class BoardPage extends StatelessWidget {
  const BoardPage(this.controller, {super.key});

  final BoardController controller;

  @override
  Widget build(BuildContext context) {
    final board = controller.board;
    final version = controller.version;
    final screen = controller.screen;
    if (controller.shot) return _shot(context, board, version, screen);
    final list = controller.listOpen && controller.comments.isNotEmpty;
    return ColoredBox(
      color: context.colors.desk,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(Space.md),
            child: _bar(context, board, version, screen),
          ),
          const HLine(),
          for (final (key, title, problem) in [
            ('board', 'The board cannot be loaded', controller.boardProblem),
            ('comments', 'Comments', controller.commentsProblem),
          ])
            if (problem != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.md,
                  Space.md,
                  Space.md,
                  0,
                ),
                child: NoticeBanner(
                  key: ValueKey('problem-$key'),
                  kind: NoticeKind.danger,
                  title: title,
                  message: problem,
                ),
              ),
          Expanded(
            child: board == null
                ? Center(
                    child: controller.boardProblem == null
                        ? const Spinner()
                        : null,
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: version == null || screen == null
                            ? SingleChildScrollView(
                                child: BoardGrid(controller, board),
                              )
                            : _open(version, screen),
                      ),
                      if (list) ...[
                        const VLine(),
                        SizedBox(
                          width: Widths.panel,
                          child: _CommentList(controller),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  // A picture of the board, or of one screen at real size.
  Widget _shot(
    BuildContext context,
    Board? board,
    Version? version,
    String? screen,
  ) {
    if (board == null) {
      final problem = controller.boardProblem;
      return Center(
        child: problem == null
            ? null
            : _Ready(controller, child: Text(problem)),
      );
    }
    return ColoredBox(
      color: context.colors.desk,
      child: SingleChildScrollView(
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: _Ready(
            controller,
            child: version == null || screen == null
                ? BoardGrid(controller, board)
                : ScreenFrame(
                    controller: controller,
                    version: version,
                    screenId: screen,
                    scale: 1,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _bar(
    BuildContext context,
    Board? board,
    Version? version,
    String? screen,
  ) => Wrap(
    spacing: Space.md,
    runSpacing: Space.sm,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      if (board != null && version != null) ...[
        Button.quiet(
          key: const ValueKey('close'),
          label: 'Board',
          icon: Ico.chevronLeft,
          intent: Run(controller.close),
        ),
        Segmented<String>(
          key: const ValueKey('versions'),
          value: version.id,
          options: [
            for (final v in board.versions)
              SegmentOption(value: v.id, label: v.name),
          ],
          intent: (id) => Run(() => controller.open(id, screen!)),
        ),
        SelectButton<ScreenRow>(
          key: const ValueKey('screens'),
          value: board.screens.where((s) => s.id == screen).firstOrNull,
          options: board.screens,
          labelOf: (s) => s.title,
          intent: (s) => Run(() => controller.open(version.id, s.id)),
        ),
      ] else
        Text(
          board?.title ?? '',
          style: tsDisplay(context.type.h3, context.colors.textPrimary),
        ),
      Segmented<Device>(
        value: controller.device,
        options: const [
          SegmentOption(
            key: ValueKey('phone'),
            value: Device.phone,
            icon: Ico.smartphone,
            tooltip: 'Phone',
          ),
          SegmentOption(
            key: ValueKey('desktop'),
            value: Device.desktop,
            icon: Ico.monitor,
            tooltip: 'Desktop',
          ),
        ],
        intent: (device) => Run(() => controller.device = device),
      ),
      Segmented<bool>(
        value: controller.dark,
        options: const [
          SegmentOption(
            key: ValueKey('light'),
            value: false,
            icon: Ico.sun,
            tooltip: 'Light',
          ),
          SegmentOption(
            key: ValueKey('dark'),
            value: true,
            icon: Ico.moon,
            tooltip: 'Dark',
          ),
        ],
        intent: (dark) => Run(() => controller.dark = dark),
      ),
      Toggle(
        key: const ValueKey('comment'),
        value: controller.commenting,
        label: 'Comment',
        intent: (on) => Run(
          controller.canComment ? () => controller.commenting = on : null,
        ),
      ),
      Button.quiet(
        key: const ValueKey('comments'),
        label: 'Comments (${controller.comments.length})',
        icon: Ico.comment,
        selected: controller.listOpen && controller.comments.isNotEmpty,
        intent: Run(
          controller.comments.isEmpty
              ? null
              : () => controller.listOpen = !controller.listOpen,
        ),
      ),
    ],
  );

  Widget _open(Version version, String screen) => Padding(
    padding: const EdgeInsets.all(Space.lg),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final size = controller.device.size;
        final scale = [
          1.0,
          constraints.maxWidth / size.width,
          constraints.maxHeight / size.height,
        ].reduce((a, b) => a < b ? a : b);
        return Align(
          alignment: Alignment.topCenter,
          child: ScreenFrame(
            key: ValueKey(version.id),
            controller: controller,
            version: version,
            screenId: screen,
            scale: scale,
            live: true,
          ),
        );
      },
    ),
  );
}

/// Versions beside each other, a row for each screen.
class BoardGrid extends StatelessWidget {
  const BoardGrid(this.controller, this.board, {super.key});

  final BoardController controller;
  final Board board;

  @override
  Widget build(BuildContext context) {
    final missing = board.missing;
    final quiet = ts(context.type.ui, context.colors.textSecondary);
    return Padding(
      padding: const EdgeInsets.all(Space.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: Space.xl,
        children: [
          if (controller.shot) SectionHeader(board.title),
          if (board.mistakes.isNotEmpty)
            NoticeBanner(
              key: const ValueKey('mistakes'),
              kind: NoticeKind.attention,
              title: board.mistakes.length == 1
                  ? '1 mistake in the board'
                  : '${board.mistakes.length} mistakes in the board',
              message: board.mistakes.join('\n'),
            ),
          if (board.versions.isNotEmpty)
            LayoutBuilder(
              builder: (context, constraints) =>
                  _rows(context, constraints.maxWidth, quiet),
            ),
          if (missing.isNotEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.xs,
              children: [
                const SectionHeader('Not in the kit yet', large: false),
                for (final box in missing)
                  Text('${box.label} (${box.places.join('; ')})', style: quiet),
              ],
            ),
        ],
      ),
    );
  }

  Widget _rows(BuildContext context, double width, TextStyle quiet) {
    final device = controller.device;
    final count = board.versions.length;
    final fair = (width - Space.xl * (count - 1)) / count;
    final column = fair.clamp(
      device.narrowest,
      device.size.width * device.largest,
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.xl,
        children: [
          for (final row in board.screens)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.sm,
              children: [
                SectionHeader(row.title, large: false),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: Space.xl,
                  children: [
                    for (final version in board.versions)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: Space.sm,
                        children: [
                          SizedBox(
                            width: column,
                            child: Text(
                              version.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: quiet,
                            ),
                          ),
                          ScreenFrame(
                            key: ValueKey('${version.id}/${row.id}'),
                            controller: controller,
                            version: version,
                            screenId: row.id,
                            scale: column / device.size.width,
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _CommentList extends StatelessWidget {
  const _CommentList(this.controller);
  final BoardController controller;

  @override
  Widget build(BuildContext context) => ListView.separated(
    padding: const EdgeInsets.all(Space.md),
    itemCount: controller.comments.length,
    separatorBuilder: (_, _) => const Padding(
      padding: EdgeInsets.symmetric(vertical: Space.md),
      child: HLine(),
    ),
    itemBuilder: (context, i) {
      final comment = controller.comments[i];
      return CommentCard(
        controller,
        comment,
        key: ValueKey(comment.number),
        onShow: () => controller.open(comment.version, comment.screen),
      );
    },
  );
}

// Says how large its child is, once it stands.
class _Ready extends StatefulWidget {
  const _Ready(this.controller, {required this.child});
  final BoardController controller;
  final Widget child;

  @override
  State<_Ready> createState() => _ReadyState();
}

class _ReadyState extends State<_Ready> {
  @override
  Widget build(BuildContext context) {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.source.ready(context.size!);
    });
    return widget.child;
  }
}
