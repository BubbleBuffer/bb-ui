// Draws a Surface from its plain-data description with the kit's components.
// Every action comes back as one SurfaceIntent.

import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderFlex;
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../buttons/buttons.dart';
import '../choices/settings_controls.dart';
import '../choices/stacks_checkbox.dart';
import '../devices/detail_panel.dart';
import '../devices/metrics_panel.dart';
import '../dialogs/modal.dart';
import '../fields/field.dart';
import '../fields/settings_fields.dart';
import '../foundation/pressable.dart';
import '../foundation/tone_scope.dart';
import '../icons/icons.dart';
import '../layout/card_plan.dart';
import '../layout/layout.dart';
import '../layout/lines.dart';
import '../layout/width_rows.dart';
import '../panels/settings_panels.dart';
import '../status/feedback.dart';
import '../status/progress_bar.dart';
import '../status/status_pill.dart';
import '../tokens.dart';
import 'surface_model.dart';

/// What a control in a [SurfaceView] did: the node's `id` and its value.
class SurfaceIntent extends ValueIntent {
  const SurfaceIntent(this.id, [this.value]);

  final String id;
  final Object? value;

  @override
  List<Object?> get props => [id, value];
}

final IntentAction<SurfaceIntent> _disabledSurfaceIntent =
    IntentAction<SurfaceIntent>((_, _) {}, enabled: (_) => false);

Widget _disabledActions(Widget child) =>
    Actions(actions: {SurfaceIntent: _disabledSurfaceIntent}, child: child);

/// Draws [surface] as a column of the kit's components, with each action
/// sent as a [SurfaceIntent].
class SurfaceView extends StatelessWidget {
  const SurfaceView(this.surface, {super.key, this.buttonsSaveFields = false});

  final Surface surface;

  /// Whether a button press first saves every field with an unsaved draft, so
  /// a form's button acts on what is on screen. The field intents come before
  /// the button's. A draft its field refuses stops the press.
  final bool buttonsSaveFields;

  @override
  Widget build(BuildContext context) {
    final body = Builder(
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: _stack(context, surface.children, surface: true),
      ),
    );
    return buttonsSaveFields ? _FormScope(child: body) : body;
  }
}

// The fields below a view whose buttons save drafts.
class _FormScope extends StatefulWidget {
  const _FormScope({required this.child});

  final Widget child;

  static _FormScopeState? of(BuildContext context) =>
      context.findAncestorStateOfType<_FormScopeState>();

  @override
  State<_FormScope> createState() => _FormScopeState();
}

class _FormScopeState extends State<_FormScope> {
  final _fields = <_FieldViewState>{};

  // Saves every draft; false when a field refused its own.
  bool saveDrafts() =>
      _fields.toList().fold(true, (ok, field) => field.saveDraft() && ok);

  @override
  Widget build(BuildContext context) => widget.child;
}

// Keeps a control's key off the list it sits in, so a description that uses
// one id twice draws both instead of failing on a duplicate key.
Widget _slot(Widget control) => KeyedSubtree(child: control);

Ico? _ico(String? name) {
  if (name == null) return null;
  for (final value in Ico.values) {
    if (value.name == name) return value;
  }
  return null;
}

Widget _buildNode(
  BuildContext context,
  SurfaceNode node, {
  bool firstOfSurface = false,
}) {
  if (node is SectionNode) return _section(context, node, firstOfSurface);
  if (node is RowNode) return _row(context, node);
  if (node is CardNode) return _card(context, node);
  if (node is GridNode) return _grid(context, node);
  if (node is SplitNode) return _split(context, node);
  if (node is StatNode) return _stat(context, node);
  if (node is TileNode) return _tile(context, node);
  if (node is ListNode) return _list(context, node);
  if (node is FactsNode) return _facts(context, node);
  if (node is TextNode) return _text(context, node);
  if (node is NoticeNode) return _notice(context, node);
  if (node is EmptyNode) return _empty(context, node);
  if (node is ProgressNode) return _progress(context, node);
  if (node is ChartNode) return _chart(context, node);
  if (node is TableNode) return _table(context, node);
  if (node is ChecklistNode) return _checklist(context, node);
  if (node is ActionsNode) return _actions(context, node);
  if (node is ToggleNode) return _toggle(context, node);
  if (node is ChoiceNode) return _choice(context, node);
  if (node is FieldNode) {
    return _FieldView(key: _FieldKey(node.id), node: node);
  }
  if (node is ButtonNode) return _button(context, node);
  if (node is StatusNode) return _status(context, node);
  return _unknown(context, node);
}

// Nodes below each other. Rows and sections bring their own space; anything
// else gets a gap from what is above it. A button or a choice keeps its own
// width.
List<Widget> _stack(
  BuildContext context,
  List<SurfaceNode> nodes, {
  bool surface = false,
}) => [
  for (final (i, node) in nodes.indexed) ...[
    if (i > 0 && node is! RowNode && node is! SectionNode) const Gap(Space.md),
    if (node is ButtonNode || node is ChoiceNode)
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: _buildNode(context, node),
      )
    else
      _buildNode(context, node, firstOfSurface: surface && i == 0),
  ],
];

Widget _section(BuildContext context, SectionNode node, bool first) {
  final children = <Widget>[
    SettingsHeading(
      node.title,
      top: first ? 0 : Space.xl,
      action: node.action == null ? null : _button(context, node.action!),
    ),
    ..._stack(context, node.children),
  ];
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: children,
  );
}

Widget _row(BuildContext context, RowNode node) => SettingsRow(
  label: node.label,
  description: node.description,
  stack: node.stacked,
  trailing: node.trailing == null ? null : _buildNode(context, node.trailing!),
);

Widget _card(BuildContext context, CardNode node) => _toned(
  node.tone,
  (context) => _box(context, _cardParts(context, node), tone: node.tone),
);

List<Widget> _cardParts(BuildContext context, CardNode node) {
  final c = context.colors;
  final children = <Widget>[];
  if (node.title != null || node.detail != null) {
    children.add(
      Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (node.title != null)
              Text(
                node.title!,
                style: ts(
                  context.type.ui,
                  c.textPrimary,
                  weight: Weight.strong,
                ),
              ),
            if (node.title != null && node.detail != null) const Gap(Space.xxs),
            if (node.detail != null)
              Text(
                node.detail!,
                style: ts(
                  context.type.uiSmall,
                  c.textSecondary,
                  weight: Weight.regular,
                ),
              ),
          ],
        ),
      ),
    );
  }
  for (final child in node.children) {
    if (children.isNotEmpty) children.add(const HLine());
    children.add(
      Padding(
        padding: const EdgeInsets.all(Space.md),
        child: _buildNode(context, child),
      ),
    );
  }
  return children;
}

// The parts with a frame of their own.
bool _framed(SurfaceNode node) =>
    node is CardNode ||
    node is StatNode ||
    node is TileNode ||
    node is ListNode ||
    node is TableNode ||
    node is ChecklistNode;

// The nodes in rows by the room there is. A part with a frame is as high as its
// row; any other keeps its height, at the top.
Widget _grid(BuildContext context, GridNode node) => WidthRows(
  plan: CardPlan(
    [
      for (final child in node.children)
        switch (child) {
          CardNode(wide: true) || TileNode(wide: true) => CardPlace.wide,
          StatNode() => CardPlace.number,
          _ => CardPlace.card,
        },
    ],
    least: Widths.card,
    gap: Space.md,
  ),
  gap: Space.md,
  runGap: Space.md,
  level: true,
  children: [
    for (final child in node.children)
      if (_framed(child))
        _buildNode(context, child)
      else
        Column(
          key: child is FieldNode ? _FieldKey(child.id) : null,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: _stack(context, [child], surface: true),
        ),
  ],
);

Widget _split(BuildContext context, SplitNode node) {
  final groups = [
    for (final nodes in [node.main, node.side])
      if (nodes.isNotEmpty)
        _Group(children: _stack(context, nodes, surface: true)),
  ];
  return WidthRows(
    plan: _SplitPlan(groups.length),
    gap: Space.md,
    // A section brings no space of its own when it comes first.
    runGap: node.side.firstOrNull is SectionNode ? Space.xl : Space.md,
    // Two frames beside each other end together.
    level: [
      node.main,
      node.side,
    ].every((nodes) => nodes.length == 1 && _framed(nodes.single)),
    children: groups,
  );
}

// The nodes of one side. The same widget for one node as for several, so a
// draft stays when a new description adds one.
class _Group extends Column {
  const _Group({required super.children})
    : super(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
      );

  @override
  RenderFlex createRenderObject(BuildContext context) => _RenderGroup(
    direction: direction,
    mainAxisSize: mainAxisSize,
    crossAxisAlignment: crossAxisAlignment,
    textDirection: getEffectiveTextDirection(context),
  );
}

// A column whose only child fills the least height it is given.
class _RenderGroup extends RenderFlex {
  _RenderGroup({
    super.direction,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
  });

  @override
  void performLayout() {
    super.performLayout();
    final only = firstChild;
    if (only == null || only != lastChild) return;
    if (only.size.height >= constraints.minHeight) return;
    only.layout(constraints, parentUsesSize: true);
  }
}

// The main group has three fifths of the room, once the other one's two fifths
// are wide enough for a card.
class _SplitPlan extends RowPlan {
  const _SplitPlan(this.count);
  final int count;

  static const _main = 3, _side = 2;

  @override
  List<List<int>> rows(double room) {
    final all = [for (var i = 0; i < count; i++) i];
    return (room - Space.md) * _side / (_main + _side) >= Widths.card
        ? [all]
        : [
            for (final i in all) [i],
          ];
  }

  @override
  int share(int child) => child == 0 ? _main : _side;

  @override
  bool operator ==(Object other) => other is _SplitPlan && other.count == count;

  @override
  int get hashCode => count;
}

Tone _toneOf(SurfaceTone tone) => switch (tone) {
  SurfaceTone.neutral => Tone.neutral,
  SurfaceTone.apricot => Tone.apricot,
  SurfaceTone.sun => Tone.sun,
  SurfaceTone.moss => Tone.moss,
  SurfaceTone.sky => Tone.sky,
  SurfaceTone.lilac => Tone.lilac,
  SurfaceTone.paw => Tone.paw,
};

// What stands on a tone reads there.
Widget _toned(SurfaceTone tone, WidgetBuilder builder) => ToneScope(
  tone: _toneOf(tone),
  child: Builder(builder: builder),
);

Widget _stat(BuildContext context, StatNode node) => MergeSemantics(
  child: _toned(node.tone, (context) {
    final c = context.colors;
    final ty = context.type;
    final value = Text(
      node.value,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: tsDisplay(ty.h1, c.textPrimary, weight: Weight.displayStrong),
    );
    return _box(context, tone: node.tone, [
      Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: Space.xxs,
          children: [
            Text(
              node.label,
              style: ts(ty.uiSmall, c.textSecondary, weight: Weight.strong),
            ),
            if (node.status == null)
              value
            else
              // Beside the value only where that stays on one line.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: Space.md,
                runSpacing: Space.sm,
                children: [value, _status(context, node.status!)],
              ),
            if (node.detail != null)
              Text(
                node.detail!,
                style: ts(ty.uiSmall, c.textSecondary, weight: Weight.regular),
              ),
          ],
        ),
      ),
    ]);
  }),
);

Widget _tile(BuildContext context, TileNode node) {
  final outer = context.colors;
  final t = outer.tone(_toneOf(node.tone));
  final selected = node.tone == SurfaceTone.neutral
      ? outer.bgSelectedBlock
      : t.pressed;
  final content = _toned(
    node.tone,
    (context) => _listItemContent(
      context,
      ListItem(
        id: node.id,
        title: node.title,
        detail: node.detail,
        icon: node.icon,
        status: node.status,
      ),
      strong: true,
    ),
  );
  if (!node.tappable) {
    return _slot(
      KeyedSubtree(
        key: ValueKey(node.id),
        child: _box(
          context,
          tone: node.tone,
          color: node.selected ? selected : null,
          [Padding(padding: const EdgeInsets.all(Space.md), child: content)],
        ),
      ),
    );
  }
  final button = Pressable(
    key: ValueKey(node.id),
    intent: SurfaceIntent(node.id),
    control: Pressable,
    controlKey: ValueKey(node.id),
    label: node.title,
    selected: node.selected,
    held: node.selected,
    selectedColor: selected,
    background: t.fill,
    hoverBackground: t.hover,
    pressedBackground: t.pressed,
    touchTarget: false,
    borderRadius: context.shape.field,
    border: Border.all(color: outer.edge, width: Stroke.regular),
    depth: Blocks.depth,
    padding: const EdgeInsets.all(Space.md),
    builder: (context, state) =>
        Opacity(opacity: state.enabled ? 1 : Alpha.muted, child: content),
  );
  return _slot(button);
}

Widget _list(BuildContext context, ListNode node) {
  final children = <Widget>[];
  if (node.items.isEmpty) {
    if (node.empty != null) children.add(_buildNode(context, node.empty!));
  } else {
    var first = true;
    for (final item in node.items) {
      if (!first) children.add(const HLine());
      children.add(_listItem(context, item));
      first = false;
    }
  }
  return _box(context, children);
}

Widget _box(
  BuildContext context,
  List<Widget> children, {
  SurfaceTone tone = SurfaceTone.neutral,
  Color? color,
}) {
  final c = context.colors;
  return Container(
    clipBehavior: Clip.antiAlias,
    decoration: BlockDecoration(
      color:
          color ??
          (tone == SurfaceTone.neutral ? null : c.tone(_toneOf(tone)).fill),
      border: Border.all(color: c.border),
      borderRadius: context.shape.field,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    ),
  );
}

Widget _listItem(BuildContext context, ListItem item) {
  if (!item.tappable) {
    return KeyedSubtree(
      key: ValueKey(item.id),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: item.selected ? context.colors.bgSelectedBlock : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(Space.md),
          child: _listItemContent(context, item),
        ),
      ),
    );
  }
  return Pressable(
    key: ValueKey(item.id),
    intent: SurfaceIntent(item.id),
    control: Pressable,
    controlKey: ValueKey(item.id),
    label: item.title,
    selected: item.selected,
    selectedColor: context.colors.bgSelectedBlock,
    touchTarget: false,
    radius: Radii.md,
    padding: const EdgeInsets.all(Space.md),
    builder: (context, state) => Opacity(
      opacity: state.enabled ? 1 : Alpha.muted,
      child: _listItemContent(context, item),
    ),
  );
}

Widget _listItemContent(
  BuildContext context,
  ListItem item, {
  bool strong = false,
}) {
  final c = context.colors;
  final ty = context.type;
  final icon = _ico(item.icon);
  final title = Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        item.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: ts(
          ty.item,
          c.textPrimary,
          weight: strong ? Weight.strong : Weight.regular,
        ),
      ),
      if (item.detail != null)
        Text(
          item.detail!,
          style: ts(ty.uiSmall, c.textSecondary, weight: Weight.regular),
        ),
      if (item.meta != null)
        Text(
          item.meta!,
          style: ts(ty.uiSmall, c.textSecondary, weight: Weight.regular),
        ),
    ],
  );
  final main = Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (icon != null) ...[
        Padding(
          padding: const EdgeInsets.only(top: Space.xxs),
          child: Icon20(
            icon,
            size: context.metrics.icon,
            color: c.iconSecondary,
          ),
        ),
        Gap(context.metrics.iconGap),
      ],
      Expanded(child: title),
    ],
  );
  final hasStatus = item.status != null;
  final hasActions = item.actions.isNotEmpty;
  if (!hasStatus && !hasActions) return main;
  final trailing = Wrap(
    alignment: WrapAlignment.end,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: Space.xxs,
    runSpacing: Space.xxs,
    children: [
      if (hasStatus) _status(context, item.status!),
      for (final action in item.actions) _button(context, action, quiet: true),
    ],
  );
  return InlineOrStacked(
    main: main,
    trailing: trailing,
    gap: Space.md,
    runGap: Space.sm,
  );
}

// The label column of a facts block: as wide as its longest label and a gap,
// between one and two normal label columns.
double _labelWidth(BuildContext context, FactsNode node, TextStyle style) {
  var width = Sizes.labelColumn;
  for (final item in node.items) {
    final painter = TextPainter(
      text: TextSpan(
        text: item.label,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    width = math.max(width, painter.width.ceilToDouble() + Space.md);
    painter.dispose();
  }
  return math.min(width, Sizes.labelColumn * 2);
}

Widget _facts(BuildContext context, FactsNode node) {
  final c = context.colors;
  final style = ts(context.type.ui, c.textTertiary, weight: Weight.regular);
  final labelWidth = _labelWidth(context, node, style);
  final rows = <Widget>[];
  for (final item in node.items) {
    if (!item.copy) {
      rows.add(KeyValueRow(item.label, item.value, labelWidth: labelWidth));
      continue;
    }
    rows.add(
      Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xxs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: labelWidth,
              child: Text(item.label, style: style),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: CopyableText(item.value, inline: true),
              ),
            ),
          ],
        ),
      ),
    );
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: rows,
  );
}

Widget _text(BuildContext context, TextNode node) {
  final c = context.colors;
  final color = switch (node.tone) {
    TextTone.normal => c.textPrimary,
    TextTone.muted => c.textSecondary,
    TextTone.danger => c.palette.dangerInk,
  };
  final text = Text(
    node.text,
    style: ts(context.type.ui, color, weight: Weight.regular, mono: node.mono),
  );
  if (node.tone != TextTone.danger) return text;
  return Semantics(liveRegion: true, child: text);
}

Widget _notice(BuildContext context, NoticeNode node) {
  final kind = switch (node.tone) {
    SurfaceNoticeTone.info => NoticeKind.info,
    SurfaceNoticeTone.warning => NoticeKind.attention,
    SurfaceNoticeTone.danger => NoticeKind.danger,
  };
  return NoticeBanner(
    kind: kind,
    title: node.title,
    message: node.message ?? '',
    actions: [if (node.action != null) _button(context, node.action!)],
  );
}

Widget _empty(BuildContext context, EmptyNode node) => EmptyState(
  icon: _ico(node.icon),
  title: node.title,
  message: node.message,
  action: node.action == null ? null : _button(context, node.action!),
);

Widget _progress(BuildContext context, ProgressNode node) {
  final children = <Widget>[];
  if (node.label != null) {
    children
      ..add(
        Text(
          node.label!,
          style: ts(
            context.type.uiSmall,
            context.colors.textSecondary,
            weight: Weight.strong,
          ),
        ),
      )
      ..add(const Gap(Space.xs));
  }
  children.add(ProgressBar(value: node.value, semanticLabel: node.label));
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: children,
  );
}

Widget _chart(BuildContext context, ChartNode node) {
  final c = context.colors;
  final children = <Widget>[];
  if (node.label != null || node.value != null) {
    children.add(
      Row(
        children: [
          Expanded(
            child: Text(
              node.label ?? '',
              style: ts(
                context.type.uiSmall,
                c.textSecondary,
                weight: Weight.strong,
              ),
            ),
          ),
          if (node.value != null)
            Text(
              node.value!,
              style: ts(context.type.uiSmall, c.textPrimary, mono: true),
            ),
        ],
      ),
    );
  }
  if (node.values.isNotEmpty) {
    if (children.isNotEmpty) children.add(const Gap(Space.xs));
    children.add(Sparkline(node.values, bars: node.style == ChartStyle.bars));
  }
  return Semantics(
    label: node.label,
    value: node.value,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    ),
  );
}

Widget _table(BuildContext context, TableNode node) {
  final c = context.colors;
  final ty = context.type;
  final divider = BoxDecoration(
    border: Border(
      bottom: BorderSide(color: c.borderSubtle, width: Stroke.hair),
    ),
  );
  return _box(context, [
    Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.top,
      columnWidths: {
        for (var i = 0; i < node.columns.length; i++)
          i: node.columns[i].align == TableAlign.end
              ? const IntrinsicColumnWidth()
              : const FlexColumnWidth(),
      },
      children: [
        TableRow(
          decoration: node.rows.isEmpty ? null : divider,
          children: [
            for (final column in node.columns)
              Padding(
                padding: const EdgeInsets.all(Space.md),
                child: Text(
                  column.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: column.align == TableAlign.end
                      ? TextAlign.end
                      : TextAlign.start,
                  style: ts(ty.uiSmall, c.textSecondary, weight: Weight.strong),
                ),
              ),
          ],
        ),
        for (final (index, row) in node.rows.indexed)
          TableRow(
            decoration: index == node.rows.length - 1 ? null : divider,
            children: [
              for (final (col, cell) in row.indexed)
                Padding(
                  padding: const EdgeInsets.all(Space.md),
                  child: Text(
                    cell,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: node.columns[col].align == TableAlign.end
                        ? TextAlign.end
                        : TextAlign.start,
                    style: ts(
                      ty.uiSmall,
                      c.textPrimary,
                      mono: node.columns[col].mono,
                    ),
                  ),
                ),
            ],
          ),
      ],
    ),
  ]);
}

Widget _checklist(BuildContext context, ChecklistNode node) {
  final children = <Widget>[];
  for (final (index, item) in node.items.indexed) {
    if (index > 0) children.add(const HLine());
    children.add(_checklistItem(context, item));
  }
  return _box(context, children);
}

Widget _checklistItem(BuildContext context, ChecklistItem item) {
  final c = context.colors;
  final ty = context.type;
  return Pressable(
    key: ValueKey(item.id),
    intent: SurfaceIntent(item.id, !item.checked),
    control: Pressable,
    controlKey: ValueKey(item.id),
    label: item.label,
    enabled: item.enabled,
    touchTarget: false,
    radius: Radii.md,
    padding: const EdgeInsets.all(Space.md),
    builder: (context, state) => Opacity(
      opacity: state.enabled ? 1 : Alpha.muted,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StacksCheckbox(checked: item.checked),
          const Gap(Space.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.label,
                  style: ts(
                    ty.ui,
                    item.checked ? c.textSecondary : c.textPrimary,
                    weight: Weight.regular,
                  ),
                ),
                if (item.detail != null)
                  Text(
                    item.detail!,
                    style: ts(
                      ty.uiSmall,
                      c.textSecondary,
                      weight: Weight.regular,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _actions(BuildContext context, ActionsNode node) => Wrap(
  spacing: Space.sm,
  runSpacing: Space.sm,
  children: [for (final child in node.children) _button(context, child)],
);

Widget _toggle(BuildContext context, ToggleNode node) {
  final toggle = Toggle(
    key: ValueKey(node.id),
    value: node.value,
    label: node.label,
    semanticLabel: node.name,
    pending: node.pending,
    intent: (value) => SurfaceIntent(node.id, value),
  );
  return _slot(node.enabled ? toggle : _disabledActions(toggle));
}

Widget _choice(BuildContext context, ChoiceNode node) {
  if (node.style == ChoiceStyle.segmented) {
    final segmented = Segmented<Object?>(
      value: node.value,
      options: [
        for (final option in node.options)
          SegmentOption<Object?>(
            value: option.value,
            label: option.label,
            key: ValueKey('${node.id}-${option.value}'),
          ),
      ],
      intent: (value) => SurfaceIntent(node.id, value),
    );
    return _slot(node.enabled ? segmented : _disabledActions(segmented));
  }
  final select = SelectButton<Object?>(
    key: ValueKey(node.id),
    value: node.value,
    options: [for (final option in node.options) option.value],
    labelOf: (value) {
      for (final option in node.options) {
        if (option.value == value) return option.label;
      }
      return '';
    },
    intent: (value) => SurfaceIntent(node.id, value),
  );
  return _slot(node.enabled ? select : _disabledActions(select));
}

Widget _button(BuildContext context, ButtonNode node, {bool quiet = false}) {
  final intent = SurfaceIntent(node.id, node.value);
  final outer = node.enabled ? intentHandler(context, intent) : null;
  final button = _buttonPreset(node, intent, quiet: quiet);
  if (!node.enabled) return _disabledActions(button);
  final confirm = node.confirm;
  final form = _FormScope.of(context);
  if (outer == null || (confirm == null && form == null)) return _slot(button);
  void press() {
    if (form?.saveDrafts() ?? true) outer();
  }

  if (confirm == null) {
    return Actions(
      actions: {SurfaceIntent: IntentAction<SurfaceIntent>((_, _) => press())},
      child: _slot(button),
    );
  }
  return Actions(
    actions: {
      SurfaceIntent: IntentAction<SurfaceIntent>((_, _) async {
        final ok = await showConfirm(
          context,
          title: confirm.title,
          message: confirm.message,
          confirmLabel: confirm.confirmLabel,
          danger: confirm.danger,
        );
        if (ok && context.mounted) press();
      }),
    },
    child: button,
  );
}

Widget _buttonPreset(ButtonNode node, Intent intent, {required bool quiet}) {
  final icon = _ico(node.icon);
  if (quiet) {
    return Button.quiet(
      key: ValueKey(node.id),
      label: node.label,
      intent: intent,
      icon: icon,
      busy: node.busy,
    );
  }
  return switch (node.kind) {
    ButtonKind.primary => Button.primary(
      key: ValueKey(node.id),
      label: node.label,
      intent: intent,
      icon: icon,
      busy: node.busy,
    ),
    ButtonKind.secondary => Button.secondary(
      key: ValueKey(node.id),
      label: node.label,
      intent: intent,
      icon: icon,
      busy: node.busy,
    ),
    ButtonKind.quiet => Button.quiet(
      key: ValueKey(node.id),
      label: node.label,
      intent: intent,
      icon: icon,
      busy: node.busy,
    ),
    ButtonKind.danger => Button.danger(
      key: ValueKey(node.id),
      label: node.label,
      intent: intent,
      icon: icon,
      busy: node.busy,
    ),
  };
}

Widget _status(BuildContext context, StatusNode node) {
  final kind = switch (node.tone) {
    StatusTone.neutral => StatusKind.neutral,
    StatusTone.good => StatusKind.positive,
    StatusTone.warning => StatusKind.attention,
    StatusTone.danger => StatusKind.danger,
  };
  return StatusPill(node.text, kind: kind);
}

Widget _unknown(BuildContext context, SurfaceNode node) {
  final fallback = node is UnknownNode ? node.fallback : null;
  return Text(
    fallback ?? 'This part needs a newer version of the app.',
    style: ts(
      context.type.uiSmall,
      context.colors.textTertiary,
      weight: Weight.regular,
    ),
  );
}

class _FieldKey extends LocalKey {
  const _FieldKey(this.id);

  final String id;

  @override
  bool operator ==(Object other) => other is _FieldKey && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class _FieldView extends StatefulWidget {
  const _FieldView({required this.node, super.key});

  final FieldNode node;

  @override
  State<_FieldView> createState() => _FieldViewState();
}

class _FieldViewState extends State<_FieldView> {
  late final TextEditingController _controller;
  late String _stored;
  String? _lastDescriptionError;
  String? _requiredError;
  bool _hideError = false;
  _FormScopeState? _form;

  @override
  void initState() {
    super.initState();
    _form = _FormScope.of(context)?.._fields.add(this);
    _controller = TextEditingController(text: widget.node.value);
    _stored = widget.node.value;
    _lastDescriptionError = widget.node.error;
  }

  @override
  void didUpdateWidget(_FieldView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final node = widget.node;
    if (node.value != _stored) {
      final dirty = _controller.text.trim() != _stored;
      if (!dirty) _setText(node.value);
      _stored = node.value;
    }
    if (node.error != _lastDescriptionError) {
      _lastDescriptionError = node.error;
      _hideError = false;
      _requiredError = null;
    }
  }

  @override
  void dispose() {
    _form?._fields.remove(this);
    _controller.dispose();
    super.dispose();
  }

  void _setText(String text) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  bool get _dirty => _controller.text.trim() != widget.node.value;

  String? get _shownError =>
      _hideError ? null : (_requiredError ?? widget.node.error);

  void _changed(String value) {
    setState(() {
      _requiredError = null;
      _hideError = false;
    });
  }

  // Saves an unsaved draft; false when the field refuses it.
  bool saveDraft() {
    if (!_dirty || !widget.node.enabled) return true;
    _save();
    return _requiredError == null;
  }

  void _save() {
    final node = widget.node;
    if (!node.enabled) return;
    final text = _controller.text.trim();
    final required = node.required;
    if (required != null && text.isEmpty) {
      setState(() {
        _requiredError = required;
        _hideError = false;
      });
      return;
    }
    final handler = intentHandler(context, SurfaceIntent(node.id, text));
    if (handler == null) return;
    if (_requiredError != null) {
      setState(() => _requiredError = null);
    }
    handler();
  }

  void _cancel() {
    if (!widget.node.enabled) return;
    setState(() {
      _requiredError = null;
      _hideError = true;
    });
    _setText(widget.node.value);
  }

  @override
  Widget build(BuildContext context) {
    final node = widget.node;
    final c = context.colors;
    final error = _shownError;
    final dirty = _dirty;
    final canSave =
        node.enabled &&
        intentHandler(
              context,
              SurfaceIntent(node.id, _controller.text.trim()),
            ) !=
            null;
    Widget field = Field(
      controller: _controller,
      fieldKey: ValueKey(node.id),
      label: node.label,
      placeholder: node.placeholder ?? '',
      mono: node.mono,
      readOnly: !node.enabled,
      onChanged: _changed,
      onSubmitted: (_) => _save(),
    );
    if (!node.enabled) field = _disabledActions(field);
    final children = <Widget>[
      field,
      if (error != null) ...[
        const Gap(Space.sm),
        Semantics(
          liveRegion: true,
          child: Text(
            error,
            key: ValueKey('${node.id}-error'),
            style: ts(context.type.ui, c.palette.dangerInk),
          ),
        ),
      ],
      if (dirty) ...[
        const Gap(Space.lg),
        Row(
          children: [
            Button.primary(
              key: ValueKey('${node.id}-save'),
              label: node.save,
              intent: Run(canSave ? _save : null),
            ),
            const Gap(Space.sm),
            Button.secondary(
              key: ValueKey('${node.id}-cancel'),
              label: 'Cancel',
              intent: Run(node.enabled ? _cancel : null),
            ),
          ],
        ),
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }
}
