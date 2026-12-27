// One screen of one version, drawn with the kit: the shell around it and the
// content as SurfaceViews.

import 'dart:ui' as ui;

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/surface.dart';
import 'package:flutter/widgets.dart';

import '../board/board.dart';
import '../mockup_tokens.dart';
import 'app_parts.dart';
import 'missing_box.dart';

/// Marks what a comment can be about that has no id: [path] is its place in
/// the screen.
class PartMark extends StatelessWidget {
  const PartMark(this.path, {super.key, required this.child});

  /// Everything around the content.
  static const shell = '/shell';

  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Draws [screen]. Every action is a [SurfaceIntent] with the control's or the
/// item's id.
class ScreenView extends StatelessWidget {
  const ScreenView({
    super.key,
    required this.screen,
    required this.values,
    required this.picture,
    this.live = true,
    this.scrolls = true,
  });

  final Screen screen;

  /// What the person has set, by id, in place of the board's values.
  final Map<String, Object?> values;

  /// The picture of that name, or null when it cannot be shown.
  final ui.Image? Function(String? name) picture;

  /// False draws a still: nothing answers.
  final bool live;

  /// Whether content that is too tall scrolls.
  final bool scrolls;

  @override
  Widget build(BuildContext context) {
    final shell = screen.shell;
    final compact = context.windowSizeClass.isCompact;
    final content = _content(context);
    return ColoredBox(
      color: context.colors.bgPrimary,
      child: switch (shell.type) {
        ShellType.plain => _framed(context, content),
        ShellType.tabs => _framed(
          context,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PartMark(
                PartMark.shell,
                child: IgnorePointer(ignoring: !live, child: _tabs(shell)),
              ),
              const HLine(),
              Expanded(child: content),
            ],
          ),
        ),
        ShellType.sidebar when compact => _framed(context, content),
        ShellType.sidebar => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PartMark(
              PartMark.shell,
              child: IgnorePointer(ignoring: !live, child: _Sidebar(shell)),
            ),
            const VLine(),
            Expanded(child: _framed(context, content)),
          ],
        ),
      },
    );
  }

  Widget _framed(BuildContext context, Widget body) {
    final shell = screen.shell;
    final actions = [
      for (final action in shell.actions)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: Space.xs),
          child: IntrinsicWidth(
            child: SurfaceView(Surface(children: [action])),
          ),
        ),
    ];
    final menu =
        shell.type == ShellType.sidebar &&
        context.windowSizeClass.isCompact &&
        shell.items.isNotEmpty;
    if (shell.back) {
      return PartMark(
        PartMark.shell,
        child: IgnorePointer(
          ignoring: !live,
          child: ScreenScaffold(
            title: shell.title,
            actions: actions,
            body: body,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (shell.title.isNotEmpty || actions.isNotEmpty || menu)
          PartMark(
            PartMark.shell,
            child: IgnorePointer(
              ignoring: !live,
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: Layout.topbarHeight,
                ),
                child: Row(
                  children: [
                    if (menu) ...[
                      const Gap(Space.xxs),
                      Builder(
                        builder: (context) => Button.icon(
                          Ico.sidebar,
                          size: ControlSize.xl,
                          semanticLabel: 'Menu',
                          intent: Run.open(() => _openMenu(context)),
                        ),
                      ),
                    ] else
                      const Gap(Space.lg),
                    Expanded(
                      child: Text(
                        shell.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ts(
                          context.type.ui,
                          context.colors.textPrimary,
                          weight: Weight.strong,
                        ),
                      ),
                    ),
                    // As in ScreenScaffold: as much room above as at the side.
                    for (final action in actions)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: Space.sm),
                        child: action,
                      ),
                    const Gap(Space.sm),
                  ],
                ),
              ),
            ),
          ),
        Expanded(child: body),
      ],
    );
  }

  // The sidebar's items on a screen too narrow for it.
  Future<void> _openMenu(BuildContext context) async {
    final picked = await showSheet<String>(
      context,
      (sheet) => SheetSurface(
        children: [
          if (screen.shell.name case final name?) SheetHeader(name),
          for (final item in screen.shell.items)
            SheetItem(
              key: ValueKey(item.id),
              label: item.label,
              icon: item.icon,
              selected: item.id == screen.shell.selected,
              intent: Run(() => Navigator.of(sheet).pop(item.id)),
            ),
        ],
      ),
    );
    if (picked != null && context.mounted) {
      Actions.maybeInvoke(context, SurfaceIntent(picked));
    }
  }

  Widget _tabs(Shell shell) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Space.sm),
    child: TabStrip<String>(
      value: shell.selected ?? '',
      intent: SurfaceIntent.new,
      tabs: [
        for (final item in shell.items)
          TabOption(
            key: ValueKey(item.id),
            value: item.id,
            label: item.label,
            icon: item.icon,
            count: item.count,
          ),
      ],
    ),
  );

  Widget _content(BuildContext context) => switch (screen.pieces) {
    // Alone on its screen a part has all of it.
    [PartPiece(height: null) && final part] => IgnorePointer(
      ignoring: !live,
      child: PartMark(part.path, child: _part(context, part)),
    ),
    _ => _scrolled(context),
  };

  Widget _scrolled(BuildContext context) => SingleChildScrollView(
    physics: scrolls ? null : const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.all(Space.lg),
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: screen.pieces.any((piece) => piece is ColumnsPiece)
              ? BoardSizes.columns
              : Widths.content,
        ),
        child: IgnorePointer(
          ignoring: !live,
          child: SizeChangedLayoutNotifier(
            child: _group(context, screen.pieces),
          ),
        ),
      ),
    ),
  );

  Widget _group(BuildContext context, List<Piece> pieces) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, piece) in pieces.indexed) ...[
        if (i > 0) Gap(_above(piece)),
        PartMark(piece.path, child: _piece(context, piece)),
      ],
    ],
  );

  // The space a SurfaceView puts above a part that is not its first.
  double _above(Piece piece) => switch (piece) {
    KitPiece(json: {'type': 'section'}) => Space.xl,
    KitPiece(json: {'type': 'row'}) => 0,
    // The first part of a section, right under its heading.
    _ when piece.path.endsWith('/children/0') => 0,
    _ => Space.md,
  };

  Widget _piece(BuildContext context, Piece piece) => switch (piece) {
    KitPiece(:final json) => SurfaceView(
      Surface.fromJson({
        'v': 1,
        'children': [withValues(json, values)],
      }),
    ),
    BoxPiece() => MissingBox(
      piece.label,
      height: piece.height,
      picture: picture(piece.picture),
      round: piece.round,
    ),
    PartPiece() => SizedBox(height: piece.height, child: _part(context, piece)),
    CardPiece() => _card(context, piece),
    ColumnsPiece(:final groups) when context.windowSizeClass.isCompact =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.xl,
        children: [for (final group in groups) _group(context, group)],
      ),
    ColumnsPiece(:final groups) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.xl,
      children: [
        for (final group in groups) Expanded(child: _group(context, group)),
      ],
    ),
  };

  Widget _part(BuildContext context, PartPiece part) =>
      AppParts.maybeOf(context)?.builders[part.name]
          ?.call(context, part.data) ??
      MissingBox('This build has no part "${part.name}"');

  // Like a SurfaceView's card, which cannot hold a box.
  Widget _card(BuildContext context, CardPiece card) {
    final c = context.colors;
    final parts = [
      if (card.title != null || card.detail != null)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Space.xxs,
          children: [
            if (card.title case final title?)
              Text(
                title,
                style: ts(
                  context.type.ui,
                  c.textPrimary,
                  weight: Weight.strong,
                ),
              ),
            if (card.detail case final detail?)
              Text(detail, style: ts(context.type.uiSmall, c.textSecondary)),
          ],
        ),
      for (final piece in card.pieces)
        PartMark(piece.path, child: _piece(context, piece)),
    ];
    return DecoratedBox(
      decoration: BlockDecoration(
        border: Border.all(color: c.border),
        borderRadius: context.shape.field,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, part) in parts.indexed) ...[
            if (i > 0) const HLine(),
            Padding(padding: const EdgeInsets.all(Space.md), child: part),
          ],
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar(this.shell);
  final Shell shell;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: Layout.sidebarWidth,
      color: c.bgSecondary,
      padding: const EdgeInsets.all(Space.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.hair,
        children: [
          if (shell.name case final name?)
            Padding(
              padding: const EdgeInsets.all(Space.sm),
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tsDisplay(context.type.h3, c.textPrimary),
              ),
            ),
          for (final item in shell.items)
            ListRow(
              key: ValueKey(item.id),
              label: item.label,
              icon: item.icon,
              selected: item.id == shell.selected,
              intent: SurfaceIntent(item.id),
              trailing: item.count == null
                  ? null
                  : Text(
                      '${item.count}',
                      style: ts(context.type.uiSmall, c.textSecondary),
                    ),
            ),
        ],
      ),
    );
  }
}
