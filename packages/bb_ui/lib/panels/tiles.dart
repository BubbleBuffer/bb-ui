// Tiles: blocks with a picture that open what they show.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../foundation/pressable.dart';
import '../foundation/tone_scope.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../menus/menu.dart';
import '../status/status_pill.dart';
import '../tokens.dart';

/// A block with a [picture], a [title], a [status] and a menu. A press opens
/// what it stands for.
///
/// It fills the place a `TileGrid` gives it; anywhere else it is
/// [Heights.tile] tall and as wide as its parent. The picture takes the height
/// the text leaves.
///
/// [menu] builds the rows (`MenuItem`s) behind the button in the corner, which
/// a long press and a right click open too.
class Tile extends StatefulWidget {
  const Tile({
    super.key,
    required this.title,
    required this.intent,
    this.picture,
    this.icon = Ico.image,
    this.status,
    this.statusKind = StatusKind.neutral,
    this.menu,
    this.menuLabel,
    this.tone = Tone.neutral,
    this.semanticLabel,
  });

  final String title;

  /// What a press does. With no enabled Action for it the tile is disabled.
  final Intent intent;

  /// Fills the picture area and is cut to its shape. A screen reader does not
  /// hear it: say what matters in [semanticLabel].
  final Widget? picture;

  /// In the picture area while there is no [picture].
  final Ico icon;

  /// A short word below the title.
  final String? status;
  final StatusKind statusKind;

  /// The rows of the tile's menu; null has no menu.
  final List<Widget> Function(BuildContext context)? menu;

  /// What the menu's button is called; null is the title and "menu".
  final String? menuLabel;

  /// The colour behind the text.
  final Tone tone;

  /// Read instead of the title and the status.
  final String? semanticLabel;

  @override
  State<Tile> createState() => _TileState();
}

class _TileState extends State<Tile> {
  /// The menu's button, which the menu opens beside.
  final _corner = GlobalKey();

  Future<void> _openMenu() async {
    final button = _corner.currentContext;
    if (button == null) return;
    await showPopover<void>(
      button,
      globalRectOf(button),
      (context) => MenuList(children: widget.menu!(context)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Tile(:title, :status, :menu, :tone) = widget;
    final t = context.colors.tone(tone);
    return SizedBox(
      height: Heights.tile,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Pressable(
            intent: widget.intent,
            control: Tile,
            controlKey: widget.key,
            label: title,
            semanticLabel:
                widget.semanticLabel ??
                (status == null ? title : '$title, $status'),
            touchTarget: false,
            borderRadius: context.shape.panel,
            background: t.fill,
            hoverBackground: t.hover,
            pressedBackground: t.pressed,
            border: Border.all(color: context.colors.edge, width: Stroke.bold),
            depth: Blocks.cardDepth,
            onLongPress: menu == null ? null : _openMenu,
            onSecondaryTap: menu == null ? null : _openMenu,
            builder: (context, state) => ToneScope(
              tone: tone,
              child: BlockClip(
                borderRadius: context.shape.panel,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _Picture(
                        picture: widget.picture,
                        icon: widget.icon,
                        tone: tone,
                        size: IconSize.xxl,
                      ),
                    ),
                    Padding(
                      padding: EdgeInsetsDirectional.fromSTEB(
                        Space.md,
                        Space.sm,
                        menu == null ? Space.md : Layout.minTapTarget,
                        Space.md,
                      ),
                      child: _TileText(
                        title: title,
                        status: status,
                        kind: widget.statusKind,
                        enabled: state.enabled || state.busy,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (menu != null)
            PositionedDirectional(
              end: Space.xs + Stroke.bold,
              bottom: Space.sm + Blocks.cardDepth,
              child: ToneScope(
                tone: tone,
                child: KeyedSubtree(
                  key: _corner,
                  child: Button.icon(
                    Ico.more,
                    semanticLabel: widget.menuLabel ?? '$title menu',
                    intent: Run.open(_openMenu),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TileText extends StatelessWidget {
  const _TileText({
    required this.title,
    required this.status,
    required this.kind,
    required this.enabled,
  });
  final String title;
  final String? status;
  final StatusKind kind;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.xs,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ts(
            context.type.title,
            enabled ? c.textPrimary : c.textDisabled,
            weight: Weight.strong,
          ),
        ),
        if (status != null) StatusPill(status!, kind: kind),
      ],
    );
  }
}

/// The picture area of a tile, with a line below it.
class _Picture extends StatelessWidget {
  const _Picture({
    required this.picture,
    required this.icon,
    required this.tone,
    required this.size,
  });
  final Widget? picture;
  final Ico icon;
  final Tone tone;
  final IconSize size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: c.edge, width: Stroke.bold),
        ),
      ),
      child: ClipRect(
        child: ColoredBox(
          color: tone == Tone.neutral ? c.bgTertiary : c.bgPressed,
          child:
              picture ??
              Center(
                child: Icon20(icon, size: size, color: c.iconSecondary),
              ),
        ),
      ),
    );
  }
}

/// A small tile for one of many parts: a [picture] or an [icon] over a
/// [label]. It is [Sizes.partTile] wide and tall enough for its label.
///
/// [selected] pushes it in, colours it and puts a check on it.
class PartTile extends StatelessWidget {
  const PartTile({
    super.key,
    required this.label,
    required this.intent,
    this.picture,
    this.icon = Ico.image,
    this.selected = false,
    this.selectable = false,
    this.tone = Tone.neutral,
  });
  final String label;

  /// What a press does. With no enabled Action for it the tile is disabled.
  final Intent intent;

  /// Fills the picture area; a screen reader hears only the [label].
  final Widget? picture;

  /// In the picture area while there is no [picture].
  final Ico icon;
  final bool selected;

  /// Whether it is one of several to choose from, so a screen reader also
  /// hears that it is not [selected].
  final bool selectable;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = c.tone(tone);
    final chosen = tone == Tone.neutral ? c.bgSelectedBlock : t.pressed;
    return SizedBox(
      width: Sizes.partTile,
      child: Pressable(
        intent: intent,
        control: PartTile,
        controlKey: key,
        label: label,
        semanticLabel: label,
        selected: selected,
        selectable: selectable,
        touchTarget: false,
        borderRadius: context.shape.ctl,
        background: t.fill,
        hoverBackground: t.hover,
        pressedBackground: t.pressed,
        selectedColor: chosen,
        border: Border.all(color: c.edge, width: Stroke.bold),
        depth: Blocks.depth,
        held: selected,
        builder: (context, state) => ToneScope(
          tone: tone,
          child: Stack(
            children: [
              BlockClip(
                borderRadius: context.shape.ctl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: Sizes.partPicture,
                      child: _Picture(
                        picture: picture,
                        icon: icon,
                        tone: tone,
                        size: IconSize.xl,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Space.xs,
                        vertical: Space.xs,
                      ),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: ts(
                          context.type.uiSmall,
                          state.enabled || state.busy
                              ? c.textPrimary
                              : c.textDisabled,
                          weight: Weight.strong,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                PositionedDirectional(
                  top: Space.xxs,
                  end: Space.xxs,
                  child: DecoratedBox(
                    decoration: BlockDecoration(
                      color: c.accent,
                      borderRadius: Radii.pill,
                      border: Border.all(color: c.edge, width: Stroke.regular),
                    ),
                    child: SizedBox.square(
                      dimension: Sizes.pill,
                      child: Center(
                        child: Icon20(
                          Ico.check,
                          size: IconSize.xs,
                          color: c.onAccent,
                          mono: true,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The dashed place where a new tile goes. It fills its place in a `TileGrid`;
/// [AddTile.part] is as wide as a [PartTile] and fits among them.
class AddTile extends StatelessWidget {
  const AddTile({
    super.key,
    required this.label,
    required this.intent,
    this.icon = Ico.plus,
  }) : _part = false;

  const AddTile.part({
    super.key,
    required this.label,
    required this.intent,
    this.icon = Ico.plus,
  }) : _part = true;
  final String label;

  /// What a press does. With no enabled Action for it the tile is disabled.
  final Intent intent;
  final Ico icon;
  final bool _part;

  @override
  Widget build(BuildContext context) {
    final corners = _part ? context.shape.ctl : context.shape.panel;
    final tile = Pressable(
      intent: intent,
      control: AddTile,
      controlKey: key,
      label: label,
      semanticLabel: label,
      icon: icon,
      touchTarget: false,
      borderRadius: corners,
      builder: (context, state) {
        final c = context.colors;
        final on = state.enabled || state.busy;
        final ink = !on
            ? c.textDisabled
            : state.hovered
            ? c.textPrimary
            : c.textSecondary;
        return CustomPaint(
          foregroundPainter: _DashedBlock(
            on ? c.edge : c.borderStrong,
            corners,
          ),
          child: Padding(
            padding: const EdgeInsets.all(Space.xs),
            child: Column(
              mainAxisSize: _part ? MainAxisSize.min : MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_part)
                  SizedBox(
                    height: Sizes.partPicture,
                    child: Center(
                      child: Icon20(icon, size: IconSize.xl, color: ink),
                    ),
                  )
                else ...[
                  Icon20(icon, size: IconSize.xxl, color: ink),
                  const Gap(Space.sm),
                ],
                Text(
                  label,
                  maxLines: _part ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: ts(
                    _part ? context.type.uiSmall : context.type.ui,
                    ink,
                    weight: Weight.strong,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    return _part
        ? SizedBox(width: Sizes.partTile, child: tile)
        : SizedBox(height: Heights.tile, width: double.infinity, child: tile);
  }
}

/// A block's outline in dashes.
class _DashedBlock extends CustomPainter {
  const _DashedBlock(this.color, this.corners);
  final Color color;
  final BorderRadius corners;

  static const _dash = Space.sm, _gap = Space.xs;

  @override
  void paint(Canvas canvas, Size size) {
    final box = corners.toRRect((Offset.zero & size).deflate(Stroke.bold / 2));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = Stroke.bold;
    for (final line in blockPath(box).computeMetrics()) {
      for (var at = 0.0; at < line.length; at += _dash + _gap) {
        canvas.drawPath(
          line.extractPath(at, math.min(at + _dash, line.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBlock old) =>
      old.color != color || old.corners != corners;
}
